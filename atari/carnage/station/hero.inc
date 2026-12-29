; The station edition: dark blue floor in the background register, black as a playfield colour
; and an orange hero made of players 0 and 1 with black missiles as his shadow.
; Boss rooms need all four players, so there the missiles turn orange and cover a playfield sprite.
pmbase = $7800
heroline = $0610      ; first line of the last figure
floorcol = $0611
metalcol = $14
lightcol = $1c
healthcol = $c8
wavecol = $28
keepbits = $d0
inkbits = $d1
; The engine keeps values in TMP and DELAY between updates, so the panel has its own.
cellcount = $d2
cellindex = $d3
; Colours of a room: floor, enemies, light steel.
roomcolours
 ldx entry+3
 lda floortone-1,x
 sta floorcol
 lda foetone-1,x
 sta $2c4
 lda steeltone-1,x
 sta $2c5
 lda #0
 sta $2c6
 sta $2c8
 rts
menucolours
 lda #$2a
 sta $2c4
 lda #$0e
 sta $2c5
 lda #0
 sta $2c8
 rts
floortone dta $90,$a0,$02,$b0,$30,$60,$f0,$40
foetone   dta $c8,$da,$c8,$48,$ca,$c8,$c8,$ca
steeltone dta $9a,$9c,$0a,$bc,$0a,$6a,$ea,$4a
; Floor of the four stages of a boss fight. Zero: the colour of the sector.
stagetone dta 0,$50,$20,$30
; Black above the room, floor colour in the room, then the two strips of the panel.
stationdli
 pha
 lda $d40b
 cmp #60
 bcs lowerpanel
 lda floorcol
 sta $d40a
 sta $d01a
 pla
 rti
lowerpanel
 cmp #109
 lda #healthcol
 bcc upperstrip
 lda #wavecol
upperstrip
 sta $d40a
 sta $d018
 lda #0
 sta $d01a
 lda #metalcol
 sta $d016
 lda #lightcol
 sta $d017
 pla
 rti
; Runs after every swap, in the vertical blank.
herostep
 lda phase
 bne herogone
 jsr bankplus
 jsr panelnext
 lda warden
 bne herolate
 jmp heropm
herolate
 jmp bosshero
herogone rts
