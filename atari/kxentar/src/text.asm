; Text: message banks (streams, see tools/media.py), the graphics driver's
; text output (cursor, colours, attributes), printf / sprintf.

SYS_BANK = 135                  ; system messages (KXTXE 135)

; ------------------------------------------------------------ stream seek
; position the stream at mb_bank:mb_addr + t2:t3
sr_seek sec
        lda mb_addr
        sbc #$00
        sta t4
        lda mb_addr+1
        sbc #$80
        sta t5
        lda #0
        sta t6
        clc
        lda t4
        adc t2
        sta t4
        lda t5
        adc t3
        sta t5
        bcc *+4
        inc t6
        lda mb_bank
        sta srbank
ss_l    lda t6                  ; while L >= $3F00
        bne ss_sub
        lda t5
        cmp #$3f
        bcc ss_x
ss_sub  sec
        lda t5
        sbc #$3f
        sta t5
        bcs *+4
        dec t6
        inc srbank
        jmp ss_l
ss_x    lda t4
        sta srp
        lda t5
        clc
        adc #$80
        sta srp+1
        lda srbank
        sta cbank
        sta CARTSEL
        rts

; select message bank A (index into TXT_DIR) -> mb_bank / mb_addr; C = 1
; if it does not exist
msg_bank
        sta t0
        lda #0
        sta t1
        asl t0
        rol t1
        asl t0
        rol t1
        clc
        lda t0
        adc #<($8000+TXT_DIR)
        sta p0
        lda t1
        adc #>($8000+TXT_DIR)
        sta p0+1
        lda #DIR_BANK
        sta cbank
        sta CARTSEL
        ldy #3
        lda (p0),y
        bne *+4
        sec
        rts
        ldy #0
        lda (p0),y
        sta mb_bank
        iny
        lda (p0),y
        sta mb_addr
        iny
        lda (p0),y
        sta mb_addr+1
        clc
        rts

; copy message t0:t1 of the selected bank to (p1), NUL-terminated; C = 1
; if there is no such message (p1 gets an empty string)
msg_copy
        lda t0
        sta mid
        lda t1
        sta mid+1
        lda #0
        sta t2
        sta t3
        jsr sr_seek
        jsr sr_get
        sta mcnt
        jsr sr_get
        sta mcnt+1
        lda #0
        sta mk
        sta mk+1
mc_l    lda mk
        cmp mcnt
        bne mc_1
        lda mk+1
        cmp mcnt+1
        bne mc_1
        ldy #0                  ; not found
        tya
        sta (p1),y
        sec
        rts
mc_1    jsr sr_get
        cmp mid
        bne mc_2
        jsr sr_get
        cmp mid+1
        beq mc_hit
        bne mc_3
mc_2    jsr sr_get
mc_3    inc mk
        bne mc_l
        inc mk+1
        bne mc_l
mc_hit  ; offset table entry: 2 + 2 count + 2 k
        lda mcnt
        clc
        adc mk
        sta t2
        lda mcnt+1
        adc mk+1
        sta t3
        asl t2
        rol t3
        lda t2                  ; + 2 (the low byte may be $FE)
        clc
        adc #2
        sta t2
        bcc *+4
        inc t3
        jsr sr_seek
        jsr sr_get
        sta t2
        jsr sr_get
        sta t3
        jsr sr_seek
        lda #1                  ; lines (each NUL-terminated), then a NUL
        sta mc_pv
        ldy #0
mc_c    jsr sr_get
        sta (p1),y
        bne mc_n
        lda mc_pv
        beq mc_x
        lda #0
mc_n    sta mc_pv
        iny
        bne mc_c
        inc p1+1
        bne mc_c
mc_x    clc
        rts
mc_pv   dta 0

mb_bank dta 0
mb_addr dta a(0)
mid     dta a(0)
mcnt    dta a(0)
mk      dta a(0)

; system message t0:t1 -> TEXTBUF
sys_msg lda t0
        pha
        lda t1
        pha
        lda #SYS_BANK
        jsr msg_bank
        pla
        sta t1
        pla
        sta t0
        lda #<TEXTBUF
        sta p1
        lda #>TEXTBUF
        sta p1+1
        jmp msg_copy

; ------------------------------------------------------------ driver text
; character A at the driver cursor (dcx, dcy: original coordinates), in the
; 8x8 font, colours dfg / dbg (attribute $20: dimmed)
dputc   cmp #$0a
        bne dp_1
        lda dleft
        sta dcx
        lda dleft+1
        sta dcx+1
        clc
        lda dcy
        adc #16
        sta dcy
        bcc dp_nl
        inc dcy+1
dp_nl   rts
dp_1    cmp #$0d
        bne dp_2
        rts
dp_2    pha
        lda dcx
        sta gx
        lda dcx+1
        sta gx+1
        lda dcy+1
        lsr
        lda dcy
        ror
        sta gy
        lda dfg
        sta tfg
        lda dattr
        and #$20
        sta gdim
        lda dbg
        sta tbg
        pla
        jsr glyph
        lda #0
        sta gdim
        clc
        lda dcx
        adc #8
        sta dcx
        bcc dp_x
        inc dcx+1
dp_x    rts

dfg     dta 7
dbg     dta 0
d3      dta 8
dattr   dta a(0)
dcx     dta a(0)
dcy     dta a(0)
dleft   dta a(0)
dsp     dta 0
dstk    :32 dta 0

; ------------------------------------------------------------ printf
; Format (p2) with argument words from ha + 2 * fa_i; each character goes
; to the routine at pf_out (dputc or pf_buf).  %s %d %u %x %c, l, widths.
pf_run  ldy #0
pfr_l   lda (p2),y
        beq pfr_x
        iny
        cmp #'%'
        beq pfr_f
        jsr pf_emit
        jmp pfr_l
pfr_x   rts
pfr_f   lda #0
        sta pf_w
        sta pf_long
        sta pf_zero
        sta pf_left
        sta pf_plus
        sta pf_sg
        sta pf_cma
pff_fl  lda (p2),y              ; flags - + 0 ,
        cmp #','
        bne pff_m
        sta pf_cma
        iny
        bne pff_fl
pff_m
        cmp #'-'
        bne pff_p
        sta pf_left
        iny
        bne pff_fl
pff_p   cmp #'+'
        bne pff_0
        sta pf_plus
        iny
        bne pff_fl
pff_0   cmp #'0'
        bne pff_st
        sta pf_zero
        iny
        bne pff_fl
pff_st  cmp #'*'                ; width from an argument
        bne pff_w
        iny
        jsr pf_arg
        lda a0
        sta pf_w
        jmp pff_l
pff_w   lda (p2),y
        cmp #'0'
        bcc pff_l
        cmp #'9'+1
        bcs pff_l
        and #15
        pha
        lda pf_w                ; w = w * 10 + digit
        asl
        sta pf_t
        asl
        asl
        clc
        adc pf_t
        sta pf_w
        pla
        clc
        adc pf_w
        sta pf_w
        iny
        bne pff_w
pff_l   lda (p2),y
        cmp #'l'
        bne pff_c
        sta pf_long
        iny
        lda (p2),y
pff_c   iny
        cmp #'s'
        beq pf_s
        cmp #'c'
        beq pf_c
        cmp #'d'
        beq pf_d
        cmp #'i'
        beq pf_d
        cmp #'u'
        beq pf_uj
        cmp #'x'
        beq pf_xj
        cmp #'X'
        beq pf_xj
        jsr pf_emit             ; '%%' and the unknown: as is
        jmp pfr_l
pf_uj   jmp pf_u
pf_xj   jmp pf_x

pf_c    jsr pf_arg
        lda a0
        jsr pf_emit
        jmp pfr_l
pf_s    jsr pf_arg
        sty pf_sy
        ldy #0                  ; length -> padding
        lda (a0),y
        beq *+5
        iny
        bne *-5
        tya
        jsr pf_cnt
        lda pf_left
        bne pfs_0
        lda #' '
        jsr pf_rep
pfs_0   ldy #0
pfs_l   lda (a0),y
        beq pfs_x
        jsr pf_emit
        iny
        bne pfs_l
pfs_x   lda pf_left
        beq pfs_y
        lda #' '
        jsr pf_rep
pfs_y   ldy pf_sy
        jmp pfr_l
pf_d    jsr pf_num
        lda pf_long
        bne pfd_1
        lda a1                  ; 16-bit: sign extend
        and #$80
        beq *+4
        lda #$ff
        sta a2
        sta a3
pfd_1   lda a3
        bpl pfd_2
        jsr nega
        lda #'-'
        sta pf_sg
        bne pf_dec
pfd_2   lda pf_plus
        beq pf_dec
        lda #'+'
        sta pf_sg
        bne pf_dec
pf_u    jsr pf_num
pf_dec  sty pf_sy
        jsr utoa
        jmp pf_pad
pf_x    jsr pf_num
        sty pf_sy
        jsr utox
pf_pad  ; sign pf_sg, digits in pf_dig (pf_n of them) in width pf_w
        lda pf_n
        ldx pf_sg
        beq *+5
        clc
        adc #1
        jsr pf_cnt
        lda pf_left
        ora pf_zero
        bne pfp_s
        lda #' '                ; right aligned: spaces, sign, digits
        jsr pf_rep
pfp_s   lda pf_sg
        beq pfp_z
        jsr pf_emit
pfp_z   lda pf_left
        bne pfp_d
        lda pf_zero
        beq pfp_d
        lda #'0'
        jsr pf_rep
pfp_d   ldx #0
pfp_e   cpx pf_n
        beq pfp_l
        lda pf_dig,x
        jsr pf_emit
        inx
        bne pfp_e
pfp_l   lda pf_left             ; left aligned: pad after
        beq pfp_x
        lda #' '
        jsr pf_rep
pfp_x   ldy pf_sy
        jmp pfr_l
; pf_pd = pf_w - A (0 if negative)
pf_cnt  sta pf_t
        lda pf_w
        sec
        sbc pf_t
        bcs *+4
        lda #0
        sta pf_pd
        rts
; A, pf_pd times
pf_rep  ldx pf_pd
        beq pfr_0
        sta pf_t
pfr_1   lda pf_t
        jsr pf_emit
        dex
        bne pfr_1
pfr_0   rts

; next argument word -> a0:a1 (a2:a3 = 0)
pf_arg  ldx fa_i
        lda ha,x
        sta a0
        lda ha+1,x
        sta a1
        inx
        inx
        stx fa_i
        lda #0
        sta a2
        sta a3
        rts
; number argument: 1 word, or 2 with 'l'
pf_num  jsr pf_arg
        lda pf_long
        beq pfn_x
        ldx fa_i
        lda ha,x
        sta a2
        lda ha+1,x
        sta a3
        inx
        inx
        stx fa_i
pfn_x   rts

; a0..a3 -> decimal digits in pf_dig, count pf_n
utoa    lda #0
        sta pf_n
        lda #10
        sta b0
        lda #0
        sta b1
        sta b2
        sta b3
ua_l    jsr udiv                ; a = a / 10, w = remainder
        lda w0
        ora #'0'
        ldx pf_n
        sta pf_tmp,x
        inc pf_n
        lda a0
        ora a1
        ora a2
        ora a3
        bne ua_l
rev_dig ldx pf_n                ; reverse into pf_dig (',': groups of 3)
        ldy #0
rd_l    dex
        bmi rd_x
        lda pf_tmp,x
        sta pf_dig,y
        iny
        lda pf_cma
        beq rd_l
        txa                     ; a comma when x > 0 and x % 3 = 0
        beq rd_x
rd_m    sec
        sbc #3
        beq rd_c
        bcs rd_m
        bcc rd_l
rd_c    lda #','
        sta pf_dig,y
        iny
        bne rd_l
rd_x    sty pf_n
        rts
utox    lda #0
        sta pf_n
ux_l    lda a0
        and #15
        tax
        lda hexd,x
        ldx pf_n
        sta pf_tmp,x
        inc pf_n
        ldx #4
ux_s    lsr a3
        ror a2
        ror a1
        ror a0
        dex
        bne ux_s
        lda a0
        ora a1
        ora a2
        ora a3
        bne ux_l
        beq rev_dig
hexd    dta c'0123456789ABCDEF'

pf_emit sta pf_a                ; (keeps X, Y)
        txa
        pha
        tya
        pha
        lda pf_a
        jsr pfe_j
        pla
        tay
        pla
        tax
        rts
pfe_j   jmp (pf_out)
pf_out  dta a(dputc)
pf_a    dta 0

; sprintf output: store at (p3)
pf_buf  sty pf_by
        ldy #0
        sta (p3),y
        inc p3
        bne *+4
        inc p3+1
        ldy pf_by
        rts

pf_w    dta 0
pf_long dta 0
pf_zero dta 0
pf_left dta 0
pf_plus dta 0
pf_sg   dta 0
pf_cma  dta 0
pf_pd   dta 0
pf_t    dta 0
pf_sy   dta 0
pf_by   dta 0
pf_n    dta 0
fa_i    dta 0
pf_dig  :16 dta 0
pf_tmp  :12 dta 0
