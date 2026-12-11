; ------------------------------------------------------------ memory hosts
; (RAM part; the rest is in battle.asm, overlay 0)
; Near blocks (a3) come from two arenas: $C600-$CFFF and the map scene
; buffer SEQBUF ($6000-$6FFF, saved to VRAM while it is lent).  Far
; blocks (a4) live in VRAM from V_FAR: segment = VRAM address / 16, so a
; far pointer seg:off is VRAM seg * 16 + off.  Only memcpy / memset and
; host 64 follow far pointers (the battle set-up is all that uses them).
V_FAR   = $4a000                ; far blocks (to $4EFFF)
V_SEQSV = $4f000                ; SEQBUF while it is lent (4K)
ARENA_A = $c600
ARENA_AN = $a00
ARENA_B = SEQBUF
ARENA_BN = $1000

; 64(seg, ptr, file, entry): VOL entry (file 1 MAP, 2 SEQ, 4 DAT) to
; VRAM seg * 16 + ptr (seg <> 0) or to RAM ptr -> ptr
h_64    lda ha+2
        sta hret
        lda ha+3
        sta hret+1
        ldx #2                  ; the file's directory and lengths
        lda ha+4
        cmp #2
        beq h64_f
        ldx #0
        cmp #1
        beq h64_f
        ldx #4
        cmp #4
        beq h64_f
h64_x   rts
h64_f   lda h64_t,x
        sta p0
        lda h64_t+1,x
        sta p0+1
        lda ha+6                ; length: word entry * 2
        asl
        tay
        bcc *+4
        inc p0+1
        lda #DIR_BANK
        sta cbank
        sta CARTSEL
        lda (p0),y
        sta cnt0
        iny
        lda (p0),y
        sta cnt1
        lda h64_d,x
        sta t3
        lda h64_d+1,x
        tay
        ldx t3
        lda ha+6
        jsr dir_open
        bcs h64_x
        lda ha
        ora ha+1
        bne h64_v
        lda ha+2                ; to RAM
        sta p1
        lda ha+3
        sta p1+1
        ldy #0
h64_r   lda cnt0
        ora cnt1
        beq h64_x
        jsr sr_get
        sta (p1),y
        inc p1
        bne *+4
        inc p1+1
        lda cnt0
        bne *+4
        dec cnt1
        dec cnt0
        jmp h64_r
h64_v   jsr far_va              ; to VRAM
        jsr vseek
h64_w   lda cnt0
        ora cnt1
        beq h64_x
        jsr sr_get
        ldy #0
        sta (vp),y
        inc vp
        bne h64_n
        inc vp+1
        lda vp+1
        cmp #>(MEMW+$1000)
        bne h64_n
        jsr vnext
h64_n   lda cnt0
        bne *+4
        dec cnt1
        dec cnt0
        jmp h64_w
h64_t   dta a($8000+MAP_LEN), a($8000+SEQ_LEN), a($8000+DAT_LEN)
h64_d   dta a($8000+MAP_DIR), a($8000+SEQ_DIR), a($8000+DAT_DIR)

; va = far pointer ha (segment) : ha+2 (offset)
far_va  lda ha+1                ; seg * 16
        lsr
        lsr
        lsr
        lsr
        sta va2
        lda ha+1
        asl
        asl
        asl
        asl
        sta va1
        lda ha
        lsr
        lsr
        lsr
        lsr
        ora va1
        sta va1
        lda ha
        asl
        asl
        asl
        asl
        clc
        adc ha+2
        sta va0
        lda va1
        adc ha+3
        sta va1
        bcc *+4
        inc va2
        rts

; VM memcpy / memset with a far pointer (called from vm.asm, X = stack)
vm_ffar stx fm_x
        sty fm_y
        jsr h_fmem
        ldx fm_x
        ldy fm_y
        rts
fm_x    dta 0
fm_y    dta 0
fm_op   dta 0                   ; 0 memcpy, 1 memset

; far pointer ES2/ES3 : ES0/ES1 at stack X -> 4 bytes at fl_buf, ea there
; (loads only; X, Y kept)
far_ld  sty fm_y
        lda ES3,x               ; seg * 16 + off
        lsr
        lsr
        lsr
        lsr
        sta va2
        lda ES3,x
        asl
        asl
        asl
        asl
        sta va1
        lda ES2,x
        lsr
        lsr
        lsr
        lsr
        ora va1
        sta va1
        lda ES2,x
        asl
        asl
        asl
        asl
        clc
        adc ES0,x
        sta va0
        lda va1
        adc ES1,x
        sta va1
        bcc *+4
        inc va2
        jsr vseek
        ldy #0
fl_l    lda (vp),y
        sta fl_buf,y
        iny
        cpy #4
        bne fl_l
        lda #<fl_buf
        sta ea
        lda #>fl_buf
        sta ea+1
        ldy fm_y
        rts
fl_buf  dta 0,0,0,0

; mouse: nothing to do
h_4a
h_4b    rts

; arena state (battle.asm)
ar_at   dta a(0)                ; arena A: bytes used, blocks
ar_an   dta 0
ar_bt   dta a(0)                ; arena B (SEQBUF)
ar_bn   dta 0
ar_sv   dta 0                   ; SEQBUF saved to VRAM
far_top dta a(V_FAR >> 4)       ; next far segment
far_n   dta 0                   ; far blocks
