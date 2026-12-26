; Lairs: every floor may have its own walls, floors and stairs with 15 colours of
; its own.  All sets wait packed in VRAM (tools/make_data.py places them); the one
; of the new floor is unpacked into the lit and dark sheets.  Lit pixels use the
; palette entries 17..31, dark ones the same pixel values as entries 161..175.
load_lair
        ldy pl_depth
        ldx lair_of,y
        cpx lair_now
        beq ll_same
        stx lair_now
        jsr memo_flush
        ; the 90 colour bytes: red, green, blue of 15 lit and 15 dark colours
        lda #$0d
        jsr set_bank
        ldx lair_now
        lda lair_pal_lo,x
        sta ptr
        lda lair_pal_hi,x
        sta ptr+1
        ldy #89
ll_pal  lda (ptr),y
        sta lair_pal,y
        dey
        bpl ll_pal
        lda lair_lo,x
        sta ptr
        lda lair_hi,x
        sta ptr+1
        lda lair_bank,x
        sta ll_bank
        lda #0
        sta ll_t
ll_tile lda ll_bank
        jsr set_bank
        ldy #31
ll_get  lda (ptr),y
        sta inv_text,y
        dey
        bpl ll_get
        lda #$14                ; lit sheet: colours + 16
        ldx #16
        jsr ll_put
        lda #$18                ; dark sheet: colours + 160
        ldx #160
        jsr ll_put
        lda ptr
        clc
        adc #32
        sta ptr
        bcc ll_next
        inc ptr+1
        lda ptr+1
        cmp #$a0
        bne ll_next
        lda #$90
        sta ptr+1
        inc ll_bank
ll_next inc ll_t
        lda ll_t
        cmp #LAIR_TILES
        bne ll_tile
        jmp fl_bank
ll_same rts

; unpack the tile in inv_text to sheet bank A, adding X to its colours
ll_put  stx ll_ofs
        jsr set_bank
        ldx ll_t
        lda lair_tile,x
        and #15
        asl
        asl
        asl
        sta ptr2
        lda lair_tile,x
        lsr
        lsr
        and #$3c
        ora #>MEMW
        sta ptr2+1
        ldx #0
ll_row  ldy #0
ll_px   lda inv_text,x
        and #15
        jsr ll_dot
        lda inv_text,x
        lsr
        lsr
        lsr
        lsr
        jsr ll_dot
        inx
        cpy #8
        bne ll_px
        lda ptr2
        eor #$80
        sta ptr2
        bmi ll_same_pg
        inc ptr2+1
ll_same_pg
        cpx #32
        bne ll_row
        rts
ll_dot  beq ll_blk
        clc
        adc ll_ofs
ll_blk  sta (ptr2),y
        iny
        rts
ll_t    dta 0
ll_ofs  dta 0
ll_bank dta 0
lair_now dta $ff
