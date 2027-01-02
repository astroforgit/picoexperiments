; ------------------------------------------------------------------
; Background tiles: two NES tile sheets to a bank, with their own copy of
; the code.  $A000 sheet 0, $A800 sheet 1 (line by line); $B000/$B200 their
; character sets; $B400/$B500 how much of a tile is not black (0-3)
; ------------------------------------------------------------------
        opt h-
        icl '../gen/ram-labels.asm'
        org $A000
        ins '../gen/bg-data.bin'
        ert * <> $B600
        jmp tiles_0
        jmp tiles_1
        jmp band_0
        jmp band_1
        jmp chars_0
        jmp chars_1

; the tiles of one row: bits in t0, ntp = the row in the shadow nametable,
; lp = address of its first line; colk, r_mask: nametable column -> screen
        .macro tiles TAB
        .rept 7
        lda lp+2*#
        clc
        adc #40
        sta lp+2+2*#
        lda lp+1+2*#
        adc #0
        sta lp+3+2*#
        .endr
        ldx #3
tb_:1   lda t0,x
        bne tc_:1
tn_:1   dex
        bpl tb_:1
        rts
tc_:1   sta bits
        stx kb
        txa
        asl
        asl
        asl
        sta colm
tl_:1   lsr bits
        bcc ts_:1
        ldy colm
        lda (ntp),y
        tax
        tya
        clc
        adc colk
        and r_mask
        cmp #32
        bcs ts_:1
        tay
        iny
        .rept 8
        lda $A000+:1*$800+#*256,x
        sta (lp+2*#),y
        .endr
ts_:1   inc colm
        lda bits
        bne tl_:1
        ldx kb
        jmp tn_:1
        .endm
tiles_0 tiles 0
tiles_1 tiles 1

; the palette that covers most of a band of two rows. ntp = upper row,
; lp = the band's 8 attribute bytes, zt = 0 or 4: their half;
; band_p = palette so far, in and out
        .macro band TAB
        lda #0
        sta t0
        sta t0+1
        sta t0+2
        sta t0+3
        lda ntp
        clc
        adc #32
        sta lp+2
        lda ntp+1
        adc #0
        sta lp+3
        ldy #31
ba_:1   lda (ntp),y
        tax
        lda $B400+:1*$100,x
        sta bits
        lda (lp+2),y
        tax
        lda $B400+:1*$100,x
        clc
        adc bits
        dey
        sta bits
        lda (ntp),y
        tax
        lda $B400+:1*$100,x
        adc bits
        sta bits
        lda (lp+2),y
        tax
        lda $B400+:1*$100,x
        adc bits
        beq bz_:1
        sta bits
        tya
        sta colm
        lsr
        lsr
        tay
        lda (lp),y
        ldx zt
        beq bl_:1
        lsr
        lsr
        lsr
        lsr
bl_:1   ldy colm
        pha
        tya
        and #2
        beq bm_:1
        pla
        lsr
        lsr
        pha
bm_:1   pla
        and #3
        tax
        lda t0,x
        clc
        adc bits
        bcc bn_:1
        lda #255
bn_:1   sta t0,x
bz_:1   dey
        bpl ba_:1
        jmp band_pick
        .endm
band_0  band 0
band_1  band 1
band_pick
        ldx band_p              ; a new one must clearly win
        lda t0,x
        lsr
        lsr
        clc
        adc t0,x
        bcc bp_0
        lda #255
bp_0    sta bits
        ldx #3
bp_1    lda t0,x
        cmp bits
        bcc bp_2
        beq bp_2
        sta bits
        stx band_p
bp_2    dex
        bpl bp_1
        rts

        .macro letterset TAB
        ldx #0
ca_:1   lda $B000+:1*$200,x
        sta CHARS,x
        lda $B100+:1*$200,x
        sta CHARS+$100,x
        inx
        bne ca_:1
        rts
        .endm
chars_0 letterset 0
chars_1 letterset 1
        .print 'bg code end ', *
        ert * > $BFE0
