; VBXE access: detection, MEMAC window, cartridge -> VRAM copy, XDL, palette

; Find VBXE FX at $D600 or $D700.  C=1 found (VB set, MEMAC on).
detect
        lda #0
        sta VB
        lda $d640
        cmp #$10
        beq detect_d6
        lda $d740
        cmp #$10
        beq detect_d7
        clc
        rts
detect_d6
        lda #$d6
        bne detect_set
detect_d7
        lda #$d7
detect_set
        sta VB+1
        lda #MEMC_ON
        ldy #VB_MEMC
        sta (VB),y
        lda #0
        sta vbank
        sec
        rts

; select MEMAC bank A (0..127)
vsel    ora #$80
        cmp vbank
        beq vsel_same
        sta vbank
        sty t7
        ldy #VB_BANK
        sta (VB),y
        ldy t7
vsel_same
        rts

; map va0..va2 into the window: vp -> byte, bank selected, Y = 0
vseek   lda va1
        and #$0f
        ora #>MEMW
        sta vp+1
        lda va0
        sta vp
        lda va2
        asl
        asl
        asl
        asl
        sta t7
        lda va1
        lsr
        lsr
        lsr
        lsr
        ora t7
        jsr vsel
        ldy #0
        rts

; next 4K VRAM bank after the window pointer ran off its end
vnext   lda #>MEMW
        sta vp+1
        lda vbank
        clc
        adc #1
        and #$7f
        jmp vsel

; ------------------------------------------------------------ cart -> VRAM
; Copy an asset to VRAM at va0..va2.  X/A = asset chunk list (lo/hi):
;   count, then per chunk: bank, source (word), length (word)
vload   stx p0
        sta p0+1
        jsr vseek
        ldy #0
        lda (p0),y
        sta t0                  ; chunks left
        inc p0
        bne vload_c
        inc p0+1
vload_c lda t0
        bne vload_1
        lda #0                  ; leave bank 0 selected
        sta cbank
        sta CARTSEL
        rts
vload_1 ldy #0
        lda (p0),y
        sta cbank
        sta CARTSEL
        iny
        lda (p0),y
        sta p1
        iny
        lda (p0),y
        sta p1+1
        iny
        lda (p0),y
        sta cnt0
        iny
        lda (p0),y
        sta cnt1
        clc
        lda p0
        adc #5
        sta p0
        bcc vload_2
        inc p0+1
vload_2 jsr vcopy
        dec t0
        jmp vload_c

; copy cnt bytes from (p1) (cartridge) to (vp) (window), advancing both.
; Whole pages go fast when the window pointer is page aligned.
vcopy   ldy #0
        lda vp
        bne vcopy_b
vcopy_l lda cnt1
        beq vcopy_b
vcopy_p lda (p1),y
        sta (vp),y
        iny
        bne vcopy_p
        inc p1+1
        inc vp+1
        lda vp+1
        cmp #>(MEMW+$1000)
        bne vcopy_n
        jsr vnext
        ldy #0
vcopy_n dec cnt1
        jmp vcopy_l
; byte by byte (cnt1:cnt0 bytes)
vcopy_b lda cnt0
        ora cnt1
        beq vcopy_x
        lda (p1),y
        sta (vp),y
        inc vp
        bne vcopy_b2
        inc vp+1
        lda vp+1
        cmp #>(MEMW+$1000)
        bne vcopy_b2
        jsr vnext
        ldy #0
vcopy_b2
        inc p1
        bne vcopy_b3
        inc p1+1
vcopy_b3
        lda cnt0
        bne vcopy_b4
        dec cnt1
vcopy_b4
        dec cnt0
        jmp vcopy_b
vcopy_x rts

; ------------------------------------------------------------ display
; One XDL entry: 240 HR lines from V_SCR0, palette 1.
setup_xdl
        lda #<V_XDL
        sta va0
        lda #>V_XDL
        sta va1
        lda #^V_XDL
        sta va2
        jsr vseek
        ldx #0
setup_xdl_c
        lda xdl_data,x
        sta (vp),y
        iny
        inx
        cpx #xdl_end-xdl_data
        bne setup_xdl_c
        lda #<V_XDL
        ldy #VB_XDL0
        sta (VB),y
        lda #>V_XDL
        iny
        sta (VB),y
        lda #^V_XDL
        iny
        sta (VB),y
        lda #$05                ; XDL on, colour 0 opaque
        ldy #VB_VCTL
        sta (VB),y
        rts
xdl_data
        dta $24,$00,19          ; 20 blank lines (centre 200 on 240)
        dta $62,$98,SCRH-1,<V_SCR0,>V_SCR0,^V_SCR0,<SCRW,>SCRW,$11,$ff
xdl_end

; Set overlay palette 1 colours 0..15 from 48 bytes (R,G,B) at X/A.
set_pal16
        stx p0
        sta p0+1
set_pal_p                       ; (palette at p0)
        lda #1
        ldy #VB_PSEL
        sta (VB),y
        lda #0
        ldy #VB_CSEL
        sta (VB),y
        ldx #16
        lda #0
        sta t0
set_pal_l
        ldy t0
        lda (p0),y
        ldy #VB_CR
        sta (VB),y
        inc t0
        ldy t0
        lda (p0),y
        ldy #VB_CG
        sta (VB),y
        inc t0
        ldy t0
        lda (p0),y
        ldy #VB_CB
        sta (VB),y
        inc t0
        dex
        bne set_pal_l
        rts
