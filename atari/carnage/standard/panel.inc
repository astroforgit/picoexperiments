; ANTIC 2 status panel. Cache the two rows separately so a hit or
; countdown never needs to redraw the whole panel.
status
 jsr meters
 lda hp
 cmp laststatus
 bne refresh
 lda lives
 cmp laststatus+1
 bne refresh
 lda bombs
 cmp laststatus+2
 bne refresh
 lda left
 cmp laststatus+3
 bne refresh
 lda power
 cmp laststatus+4
 bne refresh
 lda gun
 cmp laststatus+5
 bne refresh
 lda ammo
 cmp laststatus+6
 bne refresh
 rts
refresh
 lda hp
 sta laststatus
 lda lives
 sta laststatus+1
 lda bombs
 sta laststatus+2
 lda left
 sta laststatus+3
 lda power
 sta laststatus+4
 lda gun
 sta laststatus+5
 lda ammo
 sta laststatus+6
 ldx #39
hcopy
 lda statusmsg,x
 sta hud,x
 dex
 bpl hcopy
 lda lives
 clc
 adc #16
 sta hud+5
 lda bombs
 clc
 adc #16
 sta hud+8
 lda entry+3
 clc
 adc #16
 sta hud
 lda entry+4
 clc
 adc #32
 sta hud+1
 lda left
 beq isopen
 ldx #16
hundreds
 cmp #100
 bcc lowdigits
 sbc #100
 inx
 bne hundreds
lowdigits
 stx hud+12
 ldx #13
 jsr digits
 jmp weapon
isopen
 ldx #3
openloop
 lda exitmsg,x
 sta hud+11,x
 dex
 bpl openloop
weapon
 ldx gun
 ldy gunoffset,x
 ldx #0
gunletter
 lda gunmsg,y
 sta hud+17,x
 iny
 inx
 cpx #6
 bne gunletter
 lda ammo
 beq nospecial
 ldx #24
 jsr digits
nospecial
 ldx power
 lda powermsg,x
 sta hud+28
 lda powerleft
 sta hud+29
 lda hund
 ldx #34
 jsr digits
 lda score
 ldx #36
 jsr digits
 lda hp
 ldx #43
 jmp drawbar
digits
 ldy #16
tens
 cmp #10
 bcc units
 sbc #10
 iny
 bne tens
units
 clc
 adc #16
 sta hud+1,x
 tya
 sta hud,x
 rts
statusmsg dta d'1A  L3 B3  F000  CANNON --     SC 000000'
exitmsg dta d'EXIT'
gunoffset dta 0,6,12
gunmsg dta d'CANNONPLASMAFLAME '
 .ifdef XE_MODE
powermsg dta d' TDRK'
 .else
powermsg dta d' TDR'
 .endif
metertext dta d'HP             WAVE                     '
bosslabel dta d'BOSS'
openlabel dta d'>>> EXIT OPEN  '
guardlabel dta d'SHIELD  '
itemnames dta d'HEALTH  TRIPLE  DAMAGE  RAPID   PLASMA  FLAME   BOMB    SHIELD  '

 .ifdef XE_MODE
 dta d'KILLER  MEGABOMB1 UP    BONUS   '
 .endif
; Ceil(ticks/32), in screen codes. Zero leaves a blank.
countdownchar
 beq blanktime
 sec
 sbc #1
 lsr
 lsr
 lsr
 lsr
 lsr
 clc
 adc #17
blanktime rts
meters
 lda timer
 jsr countdownchar
 sta powerleft
 sta hud+29
 lda inv
 jsr countdownchar
 sta guardtime
 ldy bossidx
 bmi noboss
 lda life,y
 jmp levelready
noboss
 lda left
levelready
 sta barlevel
 lda laststatus
 cmp #255
 beq newmeters
 lda guardtime
 cmp laststatus+7
 bne newmeters
 lda barlevel
 cmp laststatus+8
 bne newmeters
 lda notice
 cmp laststatus+9
 bne newmeters
 lda bossidx
 cmp laststatus+10
 beq samemeters
newmeters
 lda guardtime
 sta laststatus+7
 lda barlevel
 sta laststatus+8
 lda notice
 sta laststatus+9
 lda bossidx
 sta laststatus+10
 ldx #2
labelcopy
 lda metertext,x
 sta hud+40,x
 dex
 bpl labelcopy
 lda #0
 sta hud+53
 ldx #14
metercopy
 lda metertext,x
 sta hud+40,x
 inx
 cpx #40
 bne metercopy
 lda guardtime
 beq center
 sta hud+79
 ldx #5
guardcopy
 lda guardlabel,x
 sta hud+72,x
 dex
 bpl guardcopy
center
 lda left
 bne fighting
 .ifdef XE_MODE
 lda wcollapse
 beq labelopen
 ldx #14
downlabel
 lda downtext,x
 sta hud+55,x
 dex
 bpl downlabel
 rts
labelopen
 .endif
 ldx #14
opencopy
 lda openlabel,x
 sta hud+55,x
 dex
 bpl opencopy
samemeters rts
fighting
 lda bossidx
 bmi wavebar
 ldx #3
bosscopy
 lda bosslabel,x
 sta hud+55,x
 dex
 bpl bosscopy
 lda bossmax
 jmp scale
wavebar
 lda notice
 beq ordinary
 sec
 sbc #1
 asl
 asl
 asl
 tay
 ldx #0
itemcopy
 lda itemnames,y
 sta hud+55,x
 iny
 inx
 cpx #8
 bne itemcopy
 rts
ordinary
 lda wavetotal
scale
 sta barmax
 ; The meter fills ceil(10*current/max) cells. Count carries from
 ; a fractional accumulator, including overflow for maxima above 127.
 ldx #10
 ldy #0
 sec
 sbc #1
fraction
 clc
 adc barlevel
 bcs advancebar
 cmp barmax
 bcc samebar
advancebar
 sec
 sbc barmax
 iny
samebar
 dex
 bne fraction
 tya
 ldx #60
drawbar
 sta tmp
 ldy #0
barcell
 cpy tmp
 lda #14
 bcs emptycell
 lda #128
emptycell
 sta hud,x
 inx
 iny
 cpy #10
 bne barcell
 rts

; Independent POKEY voice for a rising pickup chirp and room fanfare.
cues
 lda noticetime
 beq playcue
 dec noticetime
 bne playcue
 lda #0
 sta notice
playcue
 ldx chime
 bne playingcue
 .ifndef XE_MODE
 stx $d205
 .endif
 rts
playingcue
 dex
 stx chime
 txa
 lsr
 lsr
 tay
 lda melody,y
 beq quietcue
 sta $d204
 txa
 and #3
 ora #$a4
quietcue
 sta $d205
 rts
melody dta 35,47,63,0,47,53,63,71
