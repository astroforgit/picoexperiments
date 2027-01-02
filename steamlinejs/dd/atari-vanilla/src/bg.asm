; ------------------------------------------------------------------
; Background tiles: two NES tile sheets to a bank, with their own copy of
; the code.  $A000 sheet 0, $A800 sheet 1 (line by line); $B000/$B200 their
; character sets; $B400/$B500 how much of a tile is light (* 16) and
; middle (0-3 each), $B600/$B700 dark
; ------------------------------------------------------------------
        opt h-
        icl '../gen/ram-labels.asm'
        org $A000
        ins '../gen/bg-data.bin'
        ert * <> $B800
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

; the palettes of a band of two rows: each of the three colours comes from
; the palette that shows most of it. ntp = upper row, lp = the band's 8
; attribute bytes, zt = 0 or 4: their half; band_p = palettes so far, in and
; out: light + 4 * middle + 16 * dark
        .macro weigh TAB
        tax
        lda $B400+:1*$100,x
        clc
        adc bits
        sta bits
        lda $B600+:1*$100,x
        adc kb
        sta kb
        .endm
        .macro band TAB
        ldx #11
        lda #0
bc_:1   sta votes,x
        dex
        bpl bc_:1
        lda ntp
        clc
        adc #32
        sta lp+2
        lda ntp+1
        adc #0
        sta lp+3
        ldy #31
ba_:1   lda #0                  ; four tiles with the same palette
        sta bits
        sta kb
        lda (ntp),y
        weigh :1
        lda (lp+2),y
        weigh :1
        dey
        lda (ntp),y
        weigh :1
        lda (lp+2),y
        weigh :1
        lda bits
        ora kb
        beq bz_:1
        sty colm
        tya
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
bl_:1   tax
        ldy colm
        tya
        and #2
        beq bm_:1
        txa
        lsr
        lsr
        tax
bm_:1   txa
        and #3
        tax
        lda bits
        lsr
        lsr
        lsr
        lsr
        clc
        adc votes,x             ; 16 * 12 at most
        sta votes,x
        lda bits
        and #15
        adc votes+4,x
        sta votes+4,x
        lda kb
        adc votes+8,x
        sta votes+8,x
bz_:1   dey
        jpl ba_:1
        jmp band_pick
        .endm
band_0  band 0
band_1  band 1
band_pick
        ldx #3                  ; a quarter of all of a palette counts for every
bq_1    lda votes,x             ; colour: where the picture hardly uses one, the
        lsr                     ; figures still do
        lsr
        sta bits
        lda votes+4,x
        lsr
        lsr
        clc
        adc bits
        sta bits
        lda votes+8,x
        lsr
        lsr
        adc bits
        sta bits
        .rept 3
        lda votes+4*#,x
        clc
        adc bits
        bcc *+4
        lda #255
        sta votes+4*#,x
        .endr
        dex
        bpl bq_1
        lda band_p
        asl
        asl
        sta kb                  ; dark first: bits 7-6
        ldx #11
bp_1    lda #0
        asl kb
        rol
        asl kb
        rol
        sta t0                  ; the one so far: a new one must clearly win
        stx colm
        sec
        lda colm
        sbc #3
        clc
        adc t0
        tay
        lda votes,y
        lsr
        lsr
        clc
        adc votes,y
        bcc *+4
        lda #255
        sta bits
        ldy #3
bp_2    lda votes,x
        cmp bits
        bcc bp_3
        beq bp_3
        sta bits
        sty t0
bp_3    dex
        dey
        bpl bp_2
        lda band_p
        asl
        asl
        ora t0
        sta band_p
        cpx #0
        bpl bp_1
        and #$3F
        sta band_p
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
