; Draw three equal panels in the former blank top strip.
 opt h-
 org $E380
Panel=$4E5B
Pixels=$4E5C
Column=$4E5D
CachedSelected=$4E60
CachedStock=$4E61
CachedPixels=$4E64
Draw
 lda $4E50
 cmp CachedSelected
 bne Changed
 ldx #2
Check
 jsr $CE09
 cmp CachedStock,x
 bne Changed
 lda $4E51,x
 lsr
 lsr
 cmp CachedPixels,x
 bne Changed
 dex
 bpl Check
 rts
Changed
 lda $4E50
 sta CachedSelected
 ldx #2
Loop
 stx Panel
 lda $4E51,x
 lsr
 lsr
 sta CachedPixels,x
 jsr $CE09
 sta CachedStock,x
 pha
 lda CountColumns,x
 clc
 adc #$B0 ; row 3 of the $4C50 bitmap
 sta $80
 lda #$4C
 sta $81
 pla
 asl
 asl
 asl
 tax
 jsr $EA34
 ldx Panel
 lda BarColumns,x
 sta Column
 jsr $CE09
 cmp #9
 bcc Partial
 lda #56
 bne HavePixels
Partial
 lda $4E51,x
 lsr
 lsr
HavePixels
 sta Pixels
 ldy #7
Marker
 lda #0
 cpx $4E50
 bne Mark
 lda #$FF
Mark
 pha
 tya
 clc
 adc Column
 tax
 pla
 sta $4C70,x ; rows 1-2: selected panel indicator
 sta $4C90,x
 ldx Panel
 dey
 bpl Marker
 ldy #0
Bar
 lda Pixels
 cmp #8
 bcc LastByte
 sec
 sbc #8
 sta Pixels
 lda #$FF
 bne Store
LastByte
 tax
 lda Masks,x
 pha
 lda #0
 sta Pixels
 pla
Store
 pha
 tya
 clc
 adc Column
 tax
 pla
 sta $4DD0,x
 sta $4DF0,x
 iny
 cpy #7
 bne Bar
 ldx Panel
 dex
 bmi Done
 jmp Loop
Done
 rts
CountColumns dta 8,18,29
BarColumns dta 2,12,22
Masks dta 0,$80,$C0,$E0,$F0,$F8,$FC,$FE
 ert * > $E460
