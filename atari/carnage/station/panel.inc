; Status panel of the station edition, in the feature bank: a 160x26 picture at panelram.
; Each frame looks after one group of cells and draws only the cells that changed.
; Cells 0-39 lie in the upper strip, 40-79 in the lower one. A cell is 4 pixels wide, 7 lines high.
panelram = $7000
panelturn = $0612
wavecells = $0613
panelhave = $0620
barlit = 64
weaponcell = 66
preparepanel
 ldx #0
panelcopy
 .rept 4
 lda panelart+#*$100,x
 sta panelram+#*$100,x
 .endr
 inx
 bne panelcopy
 ldx #15
paneltail
 lda panelart+$400,x
 sta panelram+$400,x
 dex
 bpl paneltail
 ldx #79
 lda #255
forget
 sta panelhave,x
 dex
 bpl forget
 lda #7
 sta panelturn
everygroup
 jsr panelgroup
 dec panelturn
 bpl everygroup
 rts
panelnext
 inc panelturn
panelgroup
 lda panelturn
 and #7
 tax
 lda grouplo,x
 sta src
 lda grouphi,x
 sta src+1
 jmp (src)
grouplo dta <counters,<health,<weaponpic,<points,<wavebars,<message,<foes,<message
grouphi dta >counters,>health,>weaponpic,>points,>wavebars,>message,>foes,>message
; A: character, X: cell. Keeps X.
cell
 cmp panelhave,x
 beq cellknown
 sta panelhave,x
 stx keepbits
 tay
 lda cello,x
 sta dst
 lda cellhi,x
 sta dst+1
 tya
 tax
 ldy #0
 lda glyph0,x
 sta (dst),y
 ldy #40
 lda glyph1,x
 sta (dst),y
 ldy #80
 lda glyph2,x
 sta (dst),y
 ldy #120
 lda glyph3,x
 sta (dst),y
 ldy #160
 lda glyph4,x
 sta (dst),y
 ldy #200
 lda glyph5,x
 sta (dst),y
 ldy #240
 lda glyph6,x
 sta (dst),y
 ldx keepbits
cellknown rts
cello
 :40 dta <(panelram+120+#)
 :40 dta <(panelram+600+#)
cellhi
 :40 dta >(panelram+120+#)
 :40 dta >(panelram+600+#)
; A, Y: address of the text, X: first cell, CELLCOUNT: length. Inverse letters become normal ones.
paneltext
 sta src
 sty src+1
 lda #0
 sta cellindex
textcell
 ldy cellindex
 lda (src),y
 and #127
 jsr cell
 inx
 inc cellindex
 dec cellcount
 bne textcell
 rts
counters
 lda hud+5
 ldx #7
 jsr cell
 lda hud+8
 ldx #47
 jsr cell
 lda hud
 ldx #71
 jsr cell
 lda hud+1
 ldx #72
 jmp cell
points
 ldx #6
 stx cellcount
 ldx #32
 lda #<[hud+34]
 ldy #>[hud+34]
 jmp paneltext
foes
 ldx #4
 stx cellcount
 ldx #74
 lda left
 beq exitword
 dec cellcount
 lda #0
 ldx #77
 jsr cell
 ldx #74
 lda #<[hud+12]
 ldy #>[hud+12]
 jmp paneltext
exitword
 lda #<exitmsg
 ldy #>exitmsg
 jmp paneltext
health
 lda hp
 ldx #10
 bne panelbar
wavebars
 lda left
 beq nowave
 lda wavecells
nowave
 ldx #50
panelbar
 sta cellindex
 lda #10
 sta cellcount
barone
 lda cellindex
 beq unlit
 dec cellindex
 lda #barlit
 bne barput
unlit
 lda #barlit+1
barput
 jsr cell
 inx
 dec cellcount
 bne barone
 rts
weaponpic
 lda gun
 asl
 adc gun
 asl
 adc #weaponcell
 sta cellindex
 ldx #21
gunpart
 lda cellindex
 jsr cell
 inc cellindex
 inx
 cpx #27
 bne gunpart
 lda #0
 jsr cell
 lda hud+24
 ldx #28
 jsr cell
 lda hud+25
 ldx #29
 jmp cell
; What matters most: boss orders, a pickup, the way out, shield, boost, or just the sector.
message
 lda #8
 sta cellcount
 ldx #61
 lda warden
 beq noorders
 clc
 lda #<orders
 adc wlabel
 pha
 lda #>orders
 adc #0
 tay
 pla
 jmp paneltext
noorders
 lda wcollapse
 beq nowreck
 lda #<wrecktext
 ldy #>wrecktext
 jmp paneltext
nowreck
 lda notice
 beq nopickup
 sec
 sbc #1
 asl
 asl
 asl
itemtext
 clc
 adc #<itemnames
 pha
 lda #>itemnames
 adc #0
 tay
 pla
 jmp paneltext
nopickup
 lda left
 bne busy
 lda #<cleartext
 ldy #>cleartext
 jmp paneltext
busy
 dec cellcount
 lda timer
 beq noboost
 lda hud+29
 ldx #68
 jsr cell
 ldx #61
 ldy power
 lda boosttext,y
 jmp itemtext
noboost
 lda guardtime
 beq plainsector
 ldx #68
 jsr cell
 ldx #61
 lda #56
 jmp itemtext
plainsector
 lda hud
 ldx #68
 jsr cell
 ldx #61
 lda #<sectortext
 ldy #>sectortext
 jmp paneltext
boosttext dta 0,8,16,24,64
wrecktext dta d'WRECKED!'
cleartext dta d'ALL DEAD'
sectortext dta d'SECTOR '
codetext dta d'CODE '
pausetext dta d'PAUSED  '
; The pause shows the room code in the place of the weapon.
panelpause
 lda #5
 sta cellcount
 ldx #21
 lda #<codetext
 ldy #>codetext
 jsr paneltext
 lda #4
 sta cellcount
 lda #<[hud+32]
 ldy #>[hud+32]
 jsr paneltext
 lda #8
 sta cellcount
 ldx #61
 lda #<pausetext
 ldy #>pausetext
 jmp paneltext
