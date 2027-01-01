; Lairs: every floor may have its own walls, floors and stairs with 15 colours of
; its own.  All sets wait packed in VRAM (tools/make_data.py places them); the one
; of the new floor is unpacked into the lit and dark sheets.  Lit pixels use the
; palette entries 17..31, dark ones the same pixel values as entries 161..175.
; Each set also has two wall decorations and four tall props.
load_lair
        ldy pl_depth
        ldx lair_alt,y
        lda cart_on
        beq ll_alt
        ldx lair_of,y
ll_alt  cpx lair_now
        bne ll_new
        rts
ll_new  stx lair_now
        jsr memo_flush
        ; the 90 colour bytes: red, green, blue of 15 lit and 15 dark colours
        ldx lair_now
        lda #$0d
        cpx #8
        bcc ll_vram
        jsr ll_rom
        lda #$40
ll_vram jsr set_bank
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
ll_tile ldx ll_t
        lda lair_page,x
        bmi ll_put2             ; the same picture for another tile
        cpx #LAIR_MAIN          ; decorations and props have a place of their own
        bne ll_get0
        ldx lair_now
        lda lair2_lo,x
        sta ptr
        lda lair2_hi,x
        sta ptr+1
        lda lair2_bank,x
        sta ll_bank
ll_get0 lda ll_bank
        jsr set_bank
        ldy #31
ll_get  lda (ptr),y
        sta inv_text,y
        dey
        bpl ll_get
        lda ptr
        clc
        adc #32
        sta ptr
        bcc ll_put2
        inc ptr+1
        lda ptr+1
        cmp #$a0
        bne ll_put2
        lda #$90
        sta ptr+1
        inc ll_bank
ll_put2 ldy #0                  ; lit: colours + 16
        ldx #16
        jsr ll_put
        ldy #1                  ; dark: colours + 160
        ldx #160
        jsr ll_put
        inc ll_t
        lda ll_t
        cmp #LAIR_SPOTS
        bne ll_tile
        jmp fl_bank

; the sets 8 to 11 wait in the cartridge: 2K to VRAM $40000, where the map comes later
ll_rom  lda #$40
        jsr set_bank
        lda lair_now
        and #3
        asl
        asl
        asl
        ora #$a0
        sta ptr+1
        lda #>MEMW
        sta ptr2+1
        ldy #0
        sty ptr
        sty ptr2
        ldx #8
        lda #LAIR_ROM
        sta hwb
        sta $d500+LAIR_ROM
ll_rc   lda (ptr),y
        sta (ptr2),y
        iny
        bne ll_rc
        inc ptr+1
        inc ptr2+1
        dex
        bne ll_rc
        lda #$80
        sta hwb
        sta $d580
        rts

; unpack the tile in inv_text to the lit (Y=0) or dark (Y=1) sheet, adding X to
; its colours
ll_put  stx ll_ofs
        ldx ll_t
        lda lair_page,x
        lsr                     ; C = second sprite page
        bcc ll_p1
        iny
        iny
ll_p1   lda lair_tile,x         ; row * 1024: 4 rows per bank
        lsr
        lsr
        lsr
        lsr
        pha
        lsr
        lsr
        clc
        adc ll_sheet,y
        jsr set_bank
        pla
        and #3
        asl
        asl
        ora #>MEMW
        sta ptr2+1
        ldx ll_t
        lda lair_tile,x
        and #15
        asl
        asl
        asl
        sta ptr2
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
ll_sheet dta $14,$18,$38,$3a
