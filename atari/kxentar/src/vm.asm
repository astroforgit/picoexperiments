; KX bytecode VM - runs the compiled game scripts (tools/kxc.py; the Python
; model is tools/kxvm.py).
;
; Eval stack: 32-bit entries in four byte planes ES0..ES3, X = top entry
; (0 = empty).  The instruction pointer is ipp+1 (high byte, ipp = 0) : Y
; (low byte), so code is fetched with LDA (ipp),Y.  Script code sits in a
; cartridge bank (sbank) and every code reference in it is an absolute
; address in the cartridge window.
;
; Memory: G (game data) at G_BASE, script data from SHEAP up, call frames
; from FSTACK up.  A frame: arguments below FP (4 bytes each), locals from
; FP; lb = FP - $40 because local operands are biased by $40.

ES0     = $0400
ES1     = $0500
ES2     = $0600
ES3     = $0700
RSTK    = $0200             ; return records, 8 bytes each (32 deep)
CTXS    = $0300             ; script contexts, 16 bytes each (8 deep)

; return record
R_IPH   = 0
R_IPL   = 1
R_BANK  = 2
R_FPL   = 3
R_FPH   = 4
R_FSPL  = 5
R_FSPH  = 6
R_ARGC  = 7                 ; bit 7: end of script

; script context
C_IDX   = 0
C_SB    = 1                 ; this script's data (= heap mark)
C_XDEP  = 3                 ; eval stack depth at the start
C_RSP   = 4
C_FP    = 5
C_FSP   = 7
C_RIPH  = 9                 ; caller: ip, bank, data
C_RIPL  = 10
C_RBANK = 11
C_RSB   = 12

; ------------------------------------------------------------ fetch
.macro FETCH
        lda (ipp),y
        iny
        bne *+4
        inc ipp+1
.endm

; ------------------------------------------------------------ entry
; Start the game: G from the cartridge, script OPEN (138).
vm_init
        ldx #0
        stx rsp
        stx ctxsp
        lda #<FSTACK
        sta fsp
        sta fp
        lda #>FSTACK
        sta fsp+1
        sta fp+1
        lda #<SHEAP
        sta shp
        sta sb
        lda #>SHEAP
        sta shp+1
        sta sb+1
        lda #0
        sta ipp
        ; G image
        lda #<G_BASE
        sta p1
        lda #>G_BASE
        sta p1+1
        ldx #<A_GINIT
        lda #>A_GINIT
        jsr cart_copy_list
        ldx #0
        lda #0
        sta sbank
        sta rip
        sta rip+1
        sta rbank
        lda #<SHEAP
        sta rsb
        lda #>SHEAP
        sta rsb+1
        lda #0
        sta t0                  ; arg
        sta t1
        lda #FIRST_SCRIPT
        jsr script_start
        jmp next

vm_halt jmp vm_halt

; ------------------------------------------------------------ dispatch
next    lda (ipp),y
        iny
        bne next_1
        inc ipp+1
next_1  asl
        sta next_j+1
next_j  jmp (optab)

; ------------------------------------------------------------ addresses
; ea = 16-bit operand
eag     FETCH
        sta ea
        FETCH
        sta ea+1
        rts
; ea = sb + 16-bit operand
eas     FETCH
        clc
        adc sb
        sta ea
        FETCH
        adc sb+1
        sta ea+1
        rts
; ea = lb + 8-bit operand
eal     FETCH
        clc
        adc lb
        sta ea
        lda lb+1
        adc #0
        sta ea+1
        rts

; ------------------------------------------------------------ loads (push)
ld_c    sty ysv
        ldy #0
        inx
        lda (ea),y
        sta ES0,x
        ldy ysv
sext8   and #$80
        beq ld_z1
        lda #$ff
ld_z1   sta ES1,x
        sta ES2,x
        sta ES3,x
        jmp next
ld_uc   sty ysv
        ldy #0
        inx
        lda (ea),y
        sta ES0,x
        ldy ysv
        lda #0
        beq ld_z1
ld_s    sty ysv
        ldy #0
        inx
        lda (ea),y
        sta ES0,x
        iny
        lda (ea),y
        sta ES1,x
        ldy ysv
sext16  and #$80
        beq ld_z2
        lda #$ff
ld_z2   sta ES2,x
        sta ES3,x
        jmp next
ld_us   sty ysv
        ldy #0
        inx
        lda (ea),y
        sta ES0,x
        iny
        lda (ea),y
        sta ES1,x
        ldy ysv
        lda #0
        beq ld_z2
ld_l    sty ysv
        ldy #0
        inx
        lda (ea),y
        sta ES0,x
        iny
        lda (ea),y
        sta ES1,x
        iny
        lda (ea),y
        sta ES2,x
        iny
        lda (ea),y
        sta ES3,x
        ldy ysv
        jmp next

; ------------------------------------------------------------ stores (keep)
st_b    sty ysv
        ldy #0
        lda ES0,x
        sta (ea),y
        ldy ysv
        jmp next
st_w    sty ysv
        ldy #0
        lda ES0,x
        sta (ea),y
        iny
        lda ES1,x
        sta (ea),y
        ldy ysv
        jmp next
st_l    sty ysv
        ldy #0
        lda ES0,x
        sta (ea),y
        iny
        lda ES1,x
        sta (ea),y
        iny
        lda ES2,x
        sta (ea),y
        iny
        lda ES3,x
        sta (ea),y
        ldy ysv
        jmp next

; push ea (zero extended)
push_ea inx
        lda ea
        sta ES0,x
        lda ea+1
        sta ES1,x
        lda #0
        sta ES2,x
        sta ES3,x
        jmp next

; ea = top (popped)
pop_ea  lda ES2,x               ; a far pointer: 4 bytes from VRAM (mem.asm)
        ora ES3,x
        bne pe_far
        lda ES0,x
        sta ea
        lda ES1,x
        sta ea+1
        dex
        rts
pe_far  jsr far_ld
        dex
        rts

; indirect stores: value on top, address under it; leave the value
sti_pre lda ES0-1,x
        sta ea
        lda ES1-1,x
        sta ea+1
        lda ES0,x
        sta ES0-1,x
        lda ES1,x
        sta ES1-1,x
        lda ES2,x
        sta ES2-1,x
        lda ES3,x
        sta ES3-1,x
        dex
        rts

; ------------------------------------------------------------ constants
op_p8   FETCH
        inx
        sta ES0,x
        lda #0
        jmp ld_z1
op_p8s  FETCH
        inx
        sta ES0,x
        jmp sext8
op_p16  FETCH
        inx
        sta ES0,x
        FETCH
        sta ES1,x
        lda #0
        jmp ld_z2
op_p16s FETCH
        inx
        sta ES0,x
        FETCH
        sta ES1,x
        jmp sext16
op_p32  FETCH
        inx
        sta ES0,x
        FETCH
        sta ES1,x
        FETCH
        sta ES2,x
        FETCH
        sta ES3,x
        jmp next

op_dup  inx
        lda ES0-1,x
        sta ES0,x
        lda ES1-1,x
        sta ES1,x
        lda ES2-1,x
        sta ES2,x
        lda ES3-1,x
        sta ES3,x
        jmp next
op_drop dex
        jmp next
op_swap lda ES0,x
        pha
        lda ES0-1,x
        sta ES0,x
        pla
        sta ES0-1,x
        lda ES1,x
        pha
        lda ES1-1,x
        sta ES1,x
        pla
        sta ES1-1,x
        lda ES2,x
        pha
        lda ES2-1,x
        sta ES2,x
        pla
        sta ES2-1,x
        lda ES3,x
        pha
        lda ES3-1,x
        sta ES3,x
        pla
        sta ES3-1,x
        jmp next

; ------------------------------------------------------------ arithmetic
op_add  clc
        lda ES0-1,x
        adc ES0,x
        sta ES0-1,x
        lda ES1-1,x
        adc ES1,x
        sta ES1-1,x
        lda ES2-1,x
        adc ES2,x
        sta ES2-1,x
        lda ES3-1,x
        adc ES3,x
        sta ES3-1,x
        dex
        jmp next
op_sub  sec
        lda ES0-1,x
        sbc ES0,x
        sta ES0-1,x
        lda ES1-1,x
        sbc ES1,x
        sta ES1-1,x
        lda ES2-1,x
        sbc ES2,x
        sta ES2-1,x
        lda ES3-1,x
        sbc ES3,x
        sta ES3-1,x
        dex
        jmp next
op_and  lda ES0-1,x
        and ES0,x
        sta ES0-1,x
        lda ES1-1,x
        and ES1,x
        sta ES1-1,x
        lda ES2-1,x
        and ES2,x
        sta ES2-1,x
        lda ES3-1,x
        and ES3,x
        sta ES3-1,x
        dex
        jmp next
op_or   lda ES0-1,x
        ora ES0,x
        sta ES0-1,x
        lda ES1-1,x
        ora ES1,x
        sta ES1-1,x
        lda ES2-1,x
        ora ES2,x
        sta ES2-1,x
        lda ES3-1,x
        ora ES3,x
        sta ES3-1,x
        dex
        jmp next
op_xor  lda ES0-1,x
        eor ES0,x
        sta ES0-1,x
        lda ES1-1,x
        eor ES1,x
        sta ES1-1,x
        lda ES2-1,x
        eor ES2,x
        sta ES2-1,x
        lda ES3-1,x
        eor ES3,x
        sta ES3-1,x
        dex
        jmp next

op_neg  sec
        lda #0
        sbc ES0,x
        sta ES0,x
        lda #0
        sbc ES1,x
        sta ES1,x
        lda #0
        sbc ES2,x
        sta ES2,x
        lda #0
        sbc ES3,x
        sta ES3,x
        jmp next
op_not  lda ES0,x
        eor #$ff
        sta ES0,x
        lda ES1,x
        eor #$ff
        sta ES1,x
        lda ES2,x
        eor #$ff
        sta ES2,x
        lda ES3,x
        eor #$ff
        sta ES3,x
        jmp next
op_lnot lda ES0,x
        ora ES1,x
        ora ES2,x
        ora ES3,x
        beq set1
        bne set0

; top := 0 / 1
set0    lda #0
        beq set_v
set1    lda #1
set_v   sta ES0,x
        lda #0
        sta ES1,x
        sta ES2,x
        sta ES3,x
        jmp next

; multiply: low 32 bits of l * r
op_mul  sty ysv
        jsr ab_load
        lda #0
        sta w0
        sta w1
        sta w2
        sta w3
        ldy #32
mul_l   lsr b3
        ror b2
        ror b1
        ror b0
        bcc mul_n
        clc
        lda w0
        adc a0
        sta w0
        lda w1
        adc a1
        sta w1
        lda w2
        adc a2
        sta w2
        lda w3
        adc a3
        sta w3
mul_n   asl a0
        rol a1
        rol a2
        rol a3
        lda b0
        ora b1
        ora b2
        ora b3
        beq mul_x
        dey
        bne mul_l
mul_x   ldy ysv
        jmp put_w

; a = l (under top), b = r (top); pops one entry
ab_load lda ES0-1,x
        sta a0
        lda ES1-1,x
        sta a1
        lda ES2-1,x
        sta a2
        lda ES3-1,x
        sta a3
        lda ES0,x
        sta b0
        lda ES1,x
        sta b1
        lda ES2,x
        sta b2
        lda ES3,x
        sta b3
        dex
        rts

; top := w
put_w   lda w0
        sta ES0,x
        lda w1
        sta ES1,x
        lda w2
        sta ES2,x
        lda w3
        sta ES3,x
        jmp next
put_a   lda a0
        sta ES0,x
        lda a1
        sta ES1,x
        lda a2
        sta ES2,x
        lda a3
        sta ES3,x
        jmp next

; unsigned a / b -> a quotient, w remainder (b = 0: both 0)
udiv    lda b0
        ora b1
        ora b2
        ora b3
        bne udiv_1
        sta a0
        sta a1
        sta a2
        sta a3
        sta w0
        sta w1
        sta w2
        sta w3
        rts
udiv_1  lda #0
        sta w0
        sta w1
        sta w2
        sta w3
        sty ysv
        ldy #32
udiv_l  asl a0
        rol a1
        rol a2
        rol a3
        rol w0
        rol w1
        rol w2
        rol w3
        sec
        lda w0
        sbc b0
        sta t4
        lda w1
        sbc b1
        sta t5
        lda w2
        sbc b2
        sta t6
        lda w3
        sbc b3
        bcc udiv_n
        sta w3
        lda t6
        sta w2
        lda t5
        sta w1
        lda t4
        sta w0
        inc a0
udiv_n  dey
        bne udiv_l
        ldy ysv
        rts

op_divu jsr ab_load
        jsr udiv
        jmp put_a
op_modu jsr ab_load
        jsr udiv
        jmp put_w
op_divs jsr ab_load
        jsr sabs
        jsr udiv
        lda sgn
        eor sgn+1
        bpl op_ds1
        jsr nega
op_ds1  jmp put_a
op_mods jsr ab_load
        jsr sabs
        jsr udiv
        lda sgn
        bpl op_ms1
        jsr negw
op_ms1  jmp put_w

; make a and b positive, sgn = sign of a, sgn+1 = sign of b
sabs    lda a3
        sta sgn
        bpl sabs_1
        jsr nega
sabs_1  lda b3
        sta sgn+1
        bpl sabs_2
        sec
        lda #0
        sbc b0
        sta b0
        lda #0
        sbc b1
        sta b1
        lda #0
        sbc b2
        sta b2
        lda #0
        sbc b3
        sta b3
sabs_2  rts
nega    sec
        lda #0
        sbc a0
        sta a0
        lda #0
        sbc a1
        sta a1
        lda #0
        sbc a2
        sta a2
        lda #0
        sbc a3
        sta a3
        rts
negw    sec
        lda #0
        sbc w0
        sta w0
        lda #0
        sbc w1
        sta w1
        lda #0
        sbc w2
        sta w2
        lda #0
        sbc w3
        sta w3
        rts

; shifts: count = low byte of top (>= 32: all shifted out)
shcount lda ES0,x
        dex
        cmp #32
        rts
op_shl  jsr shcount
        bcc shl_1
        lda #0
        sta ES0,x
        sta ES1,x
        sta ES2,x
        sta ES3,x
        jmp next
shl_1   sty ysv
        tay
        beq sh_x
shl_l   asl ES0,x
        rol ES1,x
        rol ES2,x
        rol ES3,x
        dey
        bne shl_l
sh_x    ldy ysv
        jmp next
op_shru jsr shcount
        bcc shru_1
        lda #0
        sta ES0,x
        sta ES1,x
        sta ES2,x
        sta ES3,x
        jmp next
shru_1  sty ysv
        tay
        beq sh_x
shru_l  lsr ES3,x
        ror ES2,x
        ror ES1,x
        ror ES0,x
        dey
        bne shru_l
        beq sh_x
op_shrs jsr shcount
        bcc shrs_1
        lda #31
shrs_1  sty ysv
        tay
        beq sh_x
shrs_l  lda ES3,x
        cmp #$80
        ror ES3,x
        ror ES2,x
        ror ES1,x
        ror ES0,x
        dey
        bne shrs_l
        beq sh_x

; ------------------------------------------------------------ comparisons
op_eq   jsr eqtest
        beq cmp_t
        bne cmp_f
op_ne   jsr eqtest
        bne cmp_t
        beq cmp_f
eqtest  dex
        lda ES0,x
        cmp ES0+1,x
        bne eqt_x
        lda ES1,x
        cmp ES1+1,x
        bne eqt_x
        lda ES2,x
        cmp ES2+1,x
        bne eqt_x
        lda ES3,x
        cmp ES3+1,x
eqt_x   rts
cmp_t   jmp set1
cmp_f   jmp set0

; l - r: C = l >= r unsigned; N (after sfix) = l < r signed
sublr   dex
        lda ES0,x
        cmp ES0+1,x
        lda ES1,x
        sbc ES1+1,x
        lda ES2,x
        sbc ES2+1,x
        lda ES3,x
        sbc ES3+1,x
        rts
subrl   lda ES0+1,x
        cmp ES0,x
        lda ES1+1,x
        sbc ES1,x
        lda ES2+1,x
        sbc ES2,x
        lda ES3+1,x
        sbc ES3,x
        rts
op_ltu  jsr sublr
        bcc cmp_t
        bcs cmp_f
op_geu  jsr sublr
        bcs cmp_t
        bcc cmp_f
op_gtu  dex
        jsr subrl
        bcc cmp_t
        bcs cmp_f
op_leu  dex
        jsr subrl
        bcs cmp_t
        bcc cmp_f
op_lts  jsr sublr
        bvc *+4
        eor #$80
        bmi cmp_t
        bpl cmp_f
op_ges  jsr sublr
        bvc *+4
        eor #$80
        bpl cmp_t2
        bmi cmp_f2
op_gts  dex
        jsr subrl
        bvc *+4
        eor #$80
        bmi cmp_t2
        bpl cmp_f2
op_les  dex
        jsr subrl
        bvc *+4
        eor #$80
        bpl cmp_t2
        bmi cmp_f2

cmp_t2  jmp set1
cmp_f2  jmp set0

op_land lda ES0,x
        ora ES1,x
        ora ES2,x
        ora ES3,x
        dex
        cmp #0
        beq cmp_f2
        lda ES0,x
        ora ES1,x
        ora ES2,x
        ora ES3,x
        beq cmp_f2
        bne cmp_t2
op_lor  lda ES0,x
        ora ES1,x
        ora ES2,x
        ora ES3,x
        dex
        ora ES0,x
        ora ES1,x
        ora ES2,x
        ora ES3,x
        beq cmp_f2
        bne cmp_t2

; ------------------------------------------------------------ casts
op_castc lda ES0,x
        jmp sext8
op_castuc lda #0
        jmp ld_z1
op_casts lda ES1,x
        jmp sext16
op_castus lda #0
        jmp ld_z2

; ------------------------------------------------------------ ++ / --
; INCI t d16: pop address; add d to the value of type t there (t bit 7:
; push the old value, else the new one)
op_inci FETCH
        sta t0                  ; type | post
        FETCH
        sta t1                  ; d
        FETCH
        sta t2
        jsr pop_ea
        sty ysv
        ldy #0
        lda (ea),y
        sta w0
        iny
        lda (ea),y
        sta w1
        iny
        lda (ea),y
        sta w2
        iny
        lda (ea),y
        sta w3
        ; old value normalised to its type
        lda t0
        and #$7f
        jsr normw
        ; new = old + d
        lda t2
        and #$80
        beq *+4
        lda #$ff
        sta t3                  ; sign of d
        clc
        lda w0
        adc t1
        sta a0
        lda w1
        adc t2
        sta a1
        lda w2
        adc t3
        sta a2
        lda w3
        adc t3
        sta a3
        ; store by size
        ldy #0
        lda a0
        sta (ea),y
        lda t0
        and #$7f
        cmp #2
        bcc inci_s
        iny
        lda a1
        sta (ea),y
        lda t0
        and #$7f
        cmp #4
        bcc inci_s
        iny
        lda a2
        sta (ea),y
        iny
        lda a3
        sta (ea),y
inci_s  ldy ysv
        inx
        lda t0
        bmi inci_old
        and #$7f
        pha
        lda a0
        sta w0
        lda a1
        sta w1
        lda a2
        sta w2
        lda a3
        sta w3
        pla
        jsr normw
inci_old jmp put_w

; normalise w to type A (0 c, 1 uc, 2 s, 3 us, 4 l)
normw   cmp #4
        bcs nw_x
        cmp #2
        bcs nw_16
        lsr
        bcs nw_u8
        lda w0
        and #$80
        beq nw_8
        lda #$ff
nw_8    sta w1
        sta w2
        sta w3
nw_x    rts
nw_u8   lda #0
        beq nw_8
nw_16   lsr
        bcs nw_u16
        lda w1
        and #$80
        beq nw_16b
        lda #$ff
nw_16b  sta w2
        sta w3
        rts
nw_u16  lda #0
        beq nw_16b

; ------------------------------------------------------------ jumps
op_jmp  lda (ipp),y
        pha
        iny
        bne *+4
        inc ipp+1
        lda (ipp),y
        sta ipp+1
        pla
        tay
        jmp next
op_jz   lda ES0,x
        ora ES1,x
        ora ES2,x
        ora ES3,x
        dex
        cmp #0
        beq op_jmp
skip2   iny
        bne *+4
        inc ipp+1
        iny
        bne *+4
        inc ipp+1
        jmp next
op_jnz  lda ES0,x
        ora ES1,x
        ora ES2,x
        ora ES3,x
        dex
        cmp #0
        bne op_jmp
        beq skip2

op_acc  lda ES0,x
        sta acc
        lda ES1,x
        sta acc+1
        lda ES2,x
        sta acc+2
        lda ES3,x
        sta acc+3
        dex
        jmp next
op_accw lda ES0,x
        sta acc
        lda ES1,x
        sta acc+1
        lda #0
        sta acc+2
        sta acc+3
        dex
        jmp next
op_acc0 lda #0
        sta acc
        sta acc+1
        sta acc+2
        sta acc+3
        jmp next
jmp_j   jmp op_jmp

op_jaccz lda acc
        ora acc+1
        ora acc+2
        ora acc+3
        beq jmp_j
        bne skip2
op_jaccnz lda acc
        ora acc+1
        ora acc+2
        ora acc+3
        bne jmp_j
        beq skip2

; SWITCH n w  values[n] targets[n] default   (on ACC: low byte or word)
op_switch
        FETCH
        sta t0                  ; n
        FETCH
        sta t1                  ; 1: byte values
        sty ysv
        ; p0 = address of the values
        tya
        sta p0
        lda ipp+1
        sta p0+1
        ldy #0
        sty t2                  ; index
sw_l    lda t2
        cmp t0
        beq sw_dflt
        asl
        tay
        lda (p0),y
        cmp acc
        bne sw_n
        lda t1
        cmp #1
        beq sw_hit
        iny
        lda (p0),y
        cmp acc+1
        beq sw_hit
sw_n    inc t2
        bne sw_l
sw_hit  lda t2                  ; target t2: at values + 2n + 2 * t2
        clc
        adc t0
        jmp sw_go
sw_dflt lda t0
        asl
sw_go   asl
        bcc *+4
        inc p0+1
        tay
        lda (p0),y
        sta t3
        iny
        bne *+4
        inc p0+1
        lda (p0),y
        sta ipp+1
        ldy t3
        jmp next

; ------------------------------------------------------------ calls
; push a return record (ip = ipp+1:Y, flags A)
rpush   sta t7
        sty ysv
        txa
        pha
        ldx rsp
        lda ipp+1
        sta RSTK+R_IPH,x
        lda ysv
        sta RSTK+R_IPL,x
        lda sbank
        sta RSTK+R_BANK,x
        lda fp
        sta RSTK+R_FPL,x
        lda fp+1
        sta RSTK+R_FPH,x
        lda fsp
        sta RSTK+R_FSPL,x
        lda fsp+1
        sta RSTK+R_FSPH,x
        lda t7
        sta RSTK+R_ARGC,x
        txa
        clc
        adc #8
        sta rsp
        pla
        tax
        ldy ysv
        rts

; CALL a16 argc
op_call FETCH
        sta t0
        FETCH
        sta t1
        FETCH
        jsr rpush
        lda t1
        sta ipp+1
        ldy t0
        jmp next

; ENTER P L
op_enter
        FETCH
        sta t0                  ; P
        FETCH
        clc
        adc #3
        and #$fc
        sta t1                  ; L rounded
        sty ysv
        stx t3
        ldx rsp
        lda RSTK-8+R_ARGC,x
        and #$7f
        sta t2                  ; argc
        asl
        asl
        sta t4                  ; 4 * argc
        cmp t0
        bcs *+4
        lda t0                  ; max(P, 4 argc)
        ; fp = fsp + max
        clc
        adc fsp
        sta fp
        lda fsp+1
        adc #0
        sta fp+1
        ; p0 = fp - 4 argc (first argument)
        sec
        lda fp
        sbc t4
        sta p0
        lda fp+1
        sbc #0
        sta p0+1
        ; copy entries X-argc+1 .. X
        lda t3
        sec
        sbc t2
        sta t5                  ; new X
        tax
        ldy #0
en_l    cpy t4
        beq en_x
        inx
        lda ES0,x
        sta (p0),y
        iny
        lda ES1,x
        sta (p0),y
        iny
        lda ES2,x
        sta (p0),y
        iny
        lda ES3,x
        sta (p0),y
        iny
        bne en_l
en_x    ldx t5
        ; lb = fp - $40, fsp = fp + L
        sec
        lda fp
        sbc #$40
        sta lb
        lda fp+1
        sbc #0
        sta lb+1
        clc
        lda fp
        adc t1
        sta fsp
        lda fp+1
        adc #0
        sta fsp+1
        cmp #>$fc00             ; (the frames reach the KZ decoder: stop)
        bcs en_ov
        ldy ysv
        jmp next
en_ov   jmp no_vbxe

; RET: return ACC
op_ret  stx t3
        lda rsp
        sec
        sbc #8
        sta rsp
        tax
        lda RSTK+R_FPL,x
        sta fp
        sec
        sbc #$40
        sta lb
        lda RSTK+R_FPH,x
        sta fp+1
        sbc #0
        sta lb+1
        lda RSTK+R_FSPL,x
        sta fsp
        lda RSTK+R_FSPH,x
        sta fsp+1
        lda RSTK+R_ARGC,x
        bmi ret_end
        lda RSTK+R_BANK,x
        jsr set_sbank
        lda RSTK+R_IPH,x
        sta ipp+1
        ldy RSTK+R_IPL,x
        ldx t3
push_acc
        inx
        lda acc
        sta ES0,x
        lda acc+1
        sta ES1,x
        lda acc+2
        sta ES2,x
        lda acc+3
        sta ES3,x
        jmp next
ret_end ldx t3
        jmp script_end

set_sbank
        cmp sbank
        beq ssb_x
        sta sbank
        sta cbank
        sta CARTSEL
ssb_x   rts

; ------------------------------------------------------------ host calls
; HOST n16 argc: the low words of the arguments go to ha (ha+2i), the
; host routine returns hret (zero extended onto the stack).
op_host FETCH
        sta hnum
        FETCH
        sta hnum+1
        FETCH
        sta hargc
        jsr take_args
        tya                     ; VM X / Y on the 6502 stack: hosts may
        pha                     ; use every work variable
        txa
        pha
        lda #0
        sta hret
        sta hret+1
        jsr host_call
hc_ret  lda sbank               ; (label: tests)
        sta cbank
        sta CARTSEL
        pla
        tax
        pla
        tay
        inx
        lda hret
        sta ES0,x
        lda hret+1
        sta ES1,x
        lda #0
        jmp ld_z2

; argument words of the top hargc entries -> ha, pop them
take_args
        sty ysv
        lda hargc
        beq ta_x
        txa
        sec
        sbc hargc
        sta t5                  ; X after the pop
        tax
        ldy #0
ta_l    inx
        lda ES0,x
        sta ha,y
        lda ES1,x
        sta ha+1,y
        iny
        iny
        cpy #2*HA_MAX
        bcs ta_e
        tya
        lsr
        cmp hargc
        bne ta_l
ta_e    ldx t5
ta_x    ldy ysv
        rts

host_call
        lda hnum+1
        beq hc_0
        cmp #1
        beq hc_1
        cmp #$10
        bne host_none
        lda hnum
        cmp #8
        bcs host_none
        adc #$10
        tax
        lda host1_lo,x
        sta hc_j+1
        lda host1_hi,x
        sta hc_j+2
        jmp hc_j
hc_1    lda hnum
        cmp #$10
        bcs host_none
        tax
        lda host1_lo,x
        sta hc_j+1
        lda host1_hi,x
        sta hc_j+2
        jmp hc_j
hc_0    ldx hnum
        lda host0_lo,x
        sta hc_j+1
        lda host0_hi,x
        sta hc_j+2
hc_j    jmp host_none

; not implemented: return 0 (the test emulator traps here)
host_none
        rts

; ------------------------------------------------------------ intrinsics
; INTR id argc (arguments: full 32-bit entries)
op_intr FETCH
        sta t6                  ; id
        FETCH
        sta hargc
        sty ysv
        cmp #0
        beq intr_go
        ; ia = index of the first argument
        txa
        sec
        sbc hargc
        sta t5
        clc
        adc #1
        sta ia
        lda t5
        tax                     ; arguments popped
intr_go ldy ysv
        lda t6
        cmp #$01
        bne *+5
        jmp in_call
        cmp #$03
        bne *+5
        jmp in_chain
        cmp #$50
        bne *+5
        jmp in_rand
        cmp #$51
        bne *+5
        jmp in_strcpy
        cmp #$52
        bne *+5
        jmp in_strcat
        cmp #$53
        bne *+5
        jmp in_strlen
        cmp #$54
        bne *+5
        jmp in_strcmp
        cmp #$55
        bne *+5
        jmp in_strchr
        cmp #$56
        bne *+5
        jmp in_memcpy
        cmp #$57
        bne *+5
        jmp in_memset
        ; $58 and anything else: 0
in_zero inx
        lda #0
        sta ES0,x
        jmp ld_z1

; ARGW i, dst: low word of intrinsic argument i -> dst
.macro ARGW
        sty ysv
        ldy ia
        .if :1 > 0
        iny
        .endif
        .if :1 > 1
        iny
        .endif
        lda ES0,y
        sta :2
        lda ES1,y
        sta :2+1
        ldy ysv
.endm

; push p0 (zero extended)
push_p0 inx
        lda p0
        sta ES0,x
        lda p0+1
        sta ES1,x
        lda #0
        jmp ld_z2

; random(n): (rnd16 * n) >> 16
in_rand ARGW 0, p0
        jsr rnd16
        ; t0:t1 = rnd, p0 = n -> w = rnd * n (32 bit)
        lda #0
        sta w2
        sta w3
        sty ysv
        ldy #16
        lda #0
        sta w0
        sta w1
rr_l    asl w0
        rol w1
        rol w2
        rol w3
        asl t0
        rol t1
        bcc rr_n
        clc
        lda w0
        adc p0
        sta w0
        lda w1
        adc p0+1
        sta w1
        bcc rr_n
        inc w2
        bne rr_n
        inc w3
rr_n    dey
        bne rr_l
        ldy ysv
        lda w2
        sta p0
        lda w3
        sta p0+1
        jmp push_p0

; 16-bit xorshift (seed rseed) -> t0:t1
rnd16   lda rseed+1
        lsr
        lda rseed
        ror
        eor rseed+1
        sta rseed+1
        ror
        eor rseed
        sta rseed
        eor rseed+1
        sta rseed+1
        sta t1
        lda rseed
        sta t0
        rts

in_strcpy
        ARGW 0, p1
        ARGW 1, p2
        lda p1
        sta p0
        lda p1+1
        sta p0+1
        sty ysv
        ldy #0
scp_l   lda (p2),y
        sta (p1),y
        beq scp_x
        iny
        bne scp_l
        inc p1+1
        inc p2+1
        bne scp_l
scp_x   ldy ysv
        jmp push_p0

in_strcat
        ARGW 0, p1
        ARGW 1, p2
        lda p1
        sta p0
        lda p1+1
        sta p0+1
        sty ysv
        ldy #0
sct_l   lda (p1),y
        beq sct_c
        inc p1
        bne sct_l
        inc p1+1
        bne sct_l
sct_c   ldy #0
        beq scp_l

in_strlen
        ARGW 0, p1
        sty ysv
        lda #0
        sta p0
        sta p0+1
        ldy #0
sln_l   lda (p1),y
        beq sln_x
        inc p0
        bne *+4
        inc p0+1
        iny
        bne sln_l
        inc p1+1
        bne sln_l
sln_x   ldy ysv
        jmp push_p0

in_strcmp
        ARGW 0, p1
        ARGW 1, p2
        sty ysv
        ldy #0
scm_l   lda (p1),y
        cmp (p2),y
        bne scm_d
        cmp #0
        beq scm_eq
        iny
        bne scm_l
        inc p1+1
        inc p2+1
        bne scm_l
scm_eq  ldy ysv
        inx
        lda #0
        sta ES0,x
        jmp ld_z1
scm_d   ldy ysv
        inx
        bcc scm_lt
        lda #1
        sta ES0,x
        lda #0
        jmp ld_z1
scm_lt  lda #$ff
        sta ES0,x
        jmp ld_z1

in_strchr
        ARGW 0, p1
        ARGW 1, p2
        sty ysv
        ldy #0
sch_l   lda (p1),y
        cmp p2
        beq sch_hit
        cmp #0
        beq sch_no
        inc p1
        bne sch_l
        inc p1+1
        bne sch_l
sch_no  lda #0
        sta p1
        sta p1+1
sch_hit lda p1
        sta p0
        lda p1+1
        sta p0+1
        ldy ysv
        jmp push_p0

in_memcpy
        lda #0                  ; a far pointer: battle.asm
        sty ysv
        ldy ia
        ora ES2,y
        ora ES3,y
        ora ES2+1,y
        ora ES3+1,y
        ldy ysv
        cmp #0
        beq mc_near
        lda #0
mf_go   sta fm_op
        jsr vm_ffar
        ARGW 0, p0
        jmp push_p0
mc_near ARGW 0, p1
        ARGW 1, p2
        ARGW 2, cnt0
        lda p1
        sta p0
        lda p1+1
        sta p0+1
        jsr mcopy
        jmp push_p0

in_memset
        sty ysv
        ldy ia
        lda ES2,y
        ora ES3,y
        ldy ysv
        cmp #0
        beq ms_near
        lda #1
        bne mf_go
ms_near ARGW 0, p1
        ARGW 1, t0
        ARGW 2, cnt0
        lda p1
        sta p0
        lda p1+1
        sta p0+1
        sty ysv
        ldy #0
mst_l   lda cnt0
        ora cnt0+1
        beq mst_x
        lda t0
        sta (p1),y
        inc p1
        bne *+4
        inc p1+1
        lda cnt0
        bne *+4
        dec cnt0+1
        dec cnt0
        jmp mst_l
mst_x   ldy ysv
        jmp push_p0

; copy cnt0 bytes (p2) -> (p1), forward
mcopy   sty ysv
        ldy #0
mcp_l   lda cnt0
        ora cnt0+1
        beq mcp_x
        lda (p2),y
        sta (p1),y
        inc p1
        bne *+4
        inc p1+1
        inc p2
        bne *+4
        inc p2+1
        lda cnt0
        bne *+4
        dec cnt0+1
        dec cnt0
        jmp mcp_l
mcp_x   ldy ysv
        rts

; ------------------------------------------------------------ scripts
; intr_01(0, script, arg): run a script, push its result
in_call ARGW 1, t2              ; script
        lda #0
        sta t0
        sta t1
        lda hargc
        cmp #3
        bcc inc_1
        ARGW 2, t0
inc_1   lda ipp+1
        sta rip
        sty rip+1
        lda sbank
        sta rbank
        lda sb
        sta rsb
        lda sb+1
        sta rsb+1
        lda t2
        jsr script_start
        jmp next

; intr_03(0, script, arg): replace this script by another
in_chain
        ARGW 1, t2
        lda #0
        sta t0
        sta t1
        lda hargc
        cmp #3
        bcc ich_1
        ARGW 2, t0
ich_1   jsr ctx_pop             ; back to the state at this script's start
        lda t2
        jsr script_start        ; caller of the old one returns from it
        jmp next

; pop the current context: heap, stacks and frame as at its start; the
; caller's ip / bank / data -> rip, rbank, rsb
ctx_pop sty ysv
        lda ctxsp
        sec
        sbc #16
        sta ctxsp
        tay
        lda CTXS+C_SB,y
        sta shp
        lda CTXS+C_SB+1,y
        sta shp+1
        lda CTXS+C_XDEP,y
        tax
        lda CTXS+C_RSP,y
        sta rsp
        lda CTXS+C_FP,y
        sta fp
        lda CTXS+C_FP+1,y
        sta fp+1
        lda CTXS+C_FSP,y
        sta fsp
        lda CTXS+C_FSP+1,y
        sta fsp+1
        lda CTXS+C_RIPH,y
        sta rip
        lda CTXS+C_RIPL,y
        sta rip+1
        lda CTXS+C_RBANK,y
        sta rbank
        lda CTXS+C_RSB,y
        sta rsb
        lda CTXS+C_RSB+1,y
        sta rsb+1
        ldy ysv
        rts

; main of the current script returned ACC
script_end
        jsr ctx_pop
        lda ctxsp
        bne se_1
        jmp vm_halt
se_1    lda rsb
        sta sb
        lda rsb+1
        sta sb+1
        lda rbank
        jsr set_sbank
        lda rip
        sta ipp+1
        ldy rip+1
        jmp push_acc

; start script A with argument t0:t1; caller = rip, rbank, rsb.
; Directory entry (DIR_BANK, $8000 + 16 * n): code bank, entry (word),
; data bank, data address (word), data length (word), pointer count
script_start
        sta t2
        stx t3
        ; context
        ldx ctxsp
        sta CTXS+C_IDX,x
        lda shp
        sta CTXS+C_SB,x
        sta sb
        lda shp+1
        sta CTXS+C_SB+1,x
        sta sb+1
        lda t3
        sta CTXS+C_XDEP,x
        lda rsp
        sta CTXS+C_RSP,x
        lda fp
        sta CTXS+C_FP,x
        lda fp+1
        sta CTXS+C_FP+1,x
        lda fsp
        sta CTXS+C_FSP,x
        lda fsp+1
        sta CTXS+C_FSP+1,x
        lda rip
        sta CTXS+C_RIPH,x
        lda rip+1
        sta CTXS+C_RIPL,x
        lda rbank
        sta CTXS+C_RBANK,x
        lda rsb
        sta CTXS+C_RSB,x
        lda rsb+1
        sta CTXS+C_RSB+1,x
        txa
        clc
        adc #16
        sta ctxsp
        ; directory entry -> dent
        lda #DIR_BANK
        sta cbank
        sta CARTSEL
        lda t2
        asl
        asl
        asl
        asl
        sta p0
        lda t2
        lsr
        lsr
        lsr
        lsr
        ora #$80
        sta p0+1
        ldy #15
ss_d    lda (p0),y
        sta dent,y
        dey
        bpl ss_d
        ; data: copy and relocate the pointers
        lda dent+3
        sta cbank
        sta CARTSEL
        lda dent+4
        sta p2
        lda dent+5
        sta p2+1
        lda sb
        sta p1
        lda sb+1
        sta p1+1
        lda dent+6
        sta cnt0
        lda dent+7
        sta cnt0+1
        jsr mcopy               ; p2 now at the pointer list
        lda dent+8
        beq ss_np
        sta t4
ss_p    ldy #0
        lda (p2),y              ; offset
        clc
        adc sb
        sta p1
        iny
        lda (p2),y
        adc sb+1
        sta p1+1
        ldy #0
        clc
        lda (p1),y
        adc sb
        sta (p1),y
        iny
        lda (p1),y
        adc sb+1
        sta (p1),y
        lda p2
        clc
        adc #2
        sta p2
        bcc *+4
        inc p2+1
        dec t4
        bne ss_p
ss_np   ; heap
        clc
        lda sb
        adc dent+6
        sta shp
        lda sb+1
        adc dent+7
        sta shp+1
        ; argument
        ldx t3
        inx
        lda t0
        sta ES0,x
        lda t1
        sta ES1,x
        lda #0
        sta ES2,x
        sta ES3,x
        ; main: return record that ends the script, 1 argument
        lda dent
        sta sbank
        sta cbank
        sta CARTSEL
        lda dent+2
        sta ipp+1
        ldy dent+1
        lda #$81
        jsr rpush
        rts

; copy an asset chunk list (X/A) from the cartridge to RAM at p1
cart_copy_list
        stx p0
        sta p0+1
        ldy #0
        lda (p0),y
        sta t6                  ; chunks
        lda p0
        clc
        adc #1
        sta p0
        bcc *+4
        inc p0+1
ccl_l   ldy #0
        lda (p0),y
        sta cbank
        sta CARTSEL
        iny
        lda (p0),y
        sta p2
        iny
        lda (p0),y
        sta p2+1
        iny
        lda (p0),y
        sta cnt0
        iny
        lda (p0),y
        sta cnt0+1
        jsr mcopy
        lda p0
        clc
        adc #5
        sta p0
        bcc *+4
        inc p0+1
        dec t6
        bne ccl_l
        rts
