; Infected Saturn standalone illustrated briefing.
INTRO_ONLY=1
CARTRIDGE_HULLS=1
vb=$80
ptr=$82
list=$84

 org $2000
 icl 'vbxe-loader.asm'
intro_main
 jsr detect
 bne upload_done
 lda #0
 sta $22f
 sta $d400
 sta $d01a
 sta $d208
 ldy #$5e
 lda #$98
 sta (vb),y
 ldy #$45
 lda #1
 sta (vb),y
 lda #0
 sta brief_card
 jsr show_page
intro_release
 lda $d010
 beq intro_release
intro_fire
 lda $d010
 bne intro_fire
 inc brief_card
 lda brief_card
 cmp #brief_story_count
 bcc intro_draw
 lda #0
 sta brief_card
intro_draw
 jsr show_page
 jmp intro_release

show_page
 ldy #$40
 lda #0
 sta (vb),y
 ldx brief_card
 lda caption_lo,x
 sta ptr
 lda caption_hi,x
 sta ptr+1
 lda caption_bank,x
 sta source_bank
 lda #$fe
 sta dest_bank
 mwa #$9000 list
 lda #26
 sta rows_left
caption_row
 ldy #$5f
 lda source_bank
 sta (vb),y
 ldy #31
caption_read
 lda (ptr),y
 sta packed_row,y
 dey
 bpl caption_read
 adw ptr #32
 ldy #$5f
 lda dest_bank
 sta (vb),y
 ldx #0
 ldy #0
caption_byte
 lda packed_row,x
 sta bits
 lda #8
 sta count
caption_pixel
 asl bits
 lda #255
 sbc #0
 eor #1
 sta (list),y
 iny
 dec count
 bne caption_pixel
 inx
 cpx #32
 bne caption_byte
 inc list+1
 lda list+1
 cmp #$a0
 bne caption_next
 lda #$90
 sta list+1
 inc dest_bank
caption_next
 dec rows_left
 bne caption_row
 ldx brief_card
 ldy #$41
 lda xdl0,x
 sta (vb),y
 iny
 lda xdl1,x
 sta (vb),y
 iny
 lda xdl2,x
 sta (vb),y
 lda page_palette,x
 tax
 lda pal_lo,x
 sta ptr
 lda pal_hi,x
 sta ptr+1
 ldy #$44
 lda #0
 sta (vb),y
 ldx #0
intro_color
 ldy #0
 lda (ptr),y
 ldy #$46
 sta (vb),y
 ldy #1
 lda (ptr),y
 ldy #$47
 sta (vb),y
 ldy #2
 lda (ptr),y
 ldy #$48
 sta (vb),y
 adw ptr #3
 inx
 bne intro_color
 ldy #$40
 lda #1
 sta (vb),y
 rts
source_bank dta 0
dest_bank dta 0
rows_left dta 0
bits dta 0
count dta 0
packed_row :32 dta 0
brief_card dta 0
 icl 'gen/intro-pages.asm'
 ert *> $9000
 ini disable_basic
 icl 'gen/intro-load.asm'
 run intro_main
