skipbody = $84d6
hangar
 lda info+9
 beq regularfield
 ldx info+12
 lda aitype,x
 cmp #2
 bne regularfield
 lda halfx,x
 cmp #20
 bcc regularfield
 ; The open interior covers every position of the moving body.
 lda #$a0
 sta dst+1
 lda #162
 sta dst
 ldx #80
clearfloor
 ldy #35
 lda #0
swath
 sta (dst),y
 dey
 bpl swath
 clc
 lda dst
 adc #40
 sta dst
 bcc floorok
 inc dst+1
floorok
 dex
 bne clearfloor
regularfield rts

; All switches are made outside the banked window. Drawing a compiled
; sprite or reading a room can change PORTB, so reselect at each entry.
bankplus
 .ifdef XE_MODE
 lda #$e7
 sta $d301
 .else
 sta $d500+featurebank
 .endif
 rts
 .ifndef XE_MODE
; The room picture shares the cartridge window with the feature code.
readfloor
 ldx roomrom
 sta $d500,x
 lda (src),y
 sta $d500+featurebank
 rts
 .endif
difficulty = $84d7
safety = $84d8
firerate = $84d9
shock = $84da
reserve = $84db
songpos = $84de
songbeat = $84df
soundoff = $84e0
continues = $84e1
startat = $84e2
dropseq = $84e3
orbit = $84e4
drx = $84e5
dry = $84e6
bubble = $84e7
droneaim = $84e8
record = $84e9

; Two ANTIC interrupts per playfield. Only change PF2, leaving
; shots, the player and the hardware target colours alone.
accent
 pha
 lda $d40b
 cmp #60
 bcs lowerband
 lda $2c6
 eor #$12
 jmp accwrite
lowerband
 lda $2c6
 eor #$20
accwrite
 sta $d40a
 sta $d018
 pla
 rti

; The small pursuit units fit inside the minimum wall margin. Their
; even/odd update needs only a parity check and no clipping branches.
swarmmove
 txa
 eor tick
 and #1
 bne swarmcontact
 lda ex,x
 cmp px
 beq swarmy
 bcc swarmright
 dec ex,x
 jmp swarmy
swarmright
 inc ex,x
swarmy
 lda ey,x
 cmp py
 beq swarmcontact
 bcc swarmdown
 dec ey,x
 jmp swarmcontact
swarmdown
 inc ey,x
swarmcontact
 lda ex,x
 sec
 sbc px
 jsr absval
 cmp rx,x
 jcs nextmob
 lda ey,x
 sec
 sbc py
 jsr absval
 cmp ry,x
 jcs nextmob
 jsr hurt
 jmp nextmob
