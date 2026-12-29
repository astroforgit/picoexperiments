; Hero drawing, in the feature bank.
prepareroom
 lda #0
 tax
blankhero
 sta pmbase+$300,x
 sta pmbase+$400,x
 sta pmbase+$500,x
 inx
 bne blankhero
 lda #255
blankedge
 sta pmbase+$600,x
 sta pmbase+$700,x
 inx
 bne blankedge
 lda #20
 sta heroline
 lda #>pmbase
 sta $d407
 lda #$14
 sta $2c0
 lda #$18
 sta $2c1
 lda #0
 sta $2c2
 sta $2c3
 sta $2c7
 sta $d008
 sta $d009
 sta $d00c
 ; Players 2 and 3 cover the borders beside the room.
 lda #3
 sta $d00a
 sta $d00b
 lda #$31
 sta $26f
 rts
; Zero flag set: the hero blinks off.
herovisible
 lda inv
 beq herolit
 and #7
 rts
herolit
 lda #1
 rts
heroframe
 lda tick
 and moving
 ora aim
 tay
 rts
heropm
 lda #3
 sta $d01d
 lda #16
 sta $d002
 lda #208
 sta $d003
 ldx heroline
 ldy #18
 lda #0
wipehero
 sta pmbase+$300,x
 sta pmbase+$400,x
 sta pmbase+$500,x
 inx
 dey
 bne wipehero
 jsr herovisible
 bne herohere
 sta $d000
 sta $d001
 ldx #3
nomissile
 sta $d004,x
 dex
 bpl nomissile
 rts
herohere
 lda px
 clc
 adc #44
 sta $d000
 sta $d001
 adc #1
 jsr placemissiles
 jsr heroframe
 lda herolo,y
 sta src
 lda herohi,y
 sta src+1
 lda py
 clc
 adc #12
 sta heroline
 tax
 ldy #0
figure
 lda (src),y
 sta pmbase+$400,x
 tya
 clc
 adc #18
 tay
 lda (src),y
 sta pmbase+$500,x
 tya
 adc #18
 tay
 lda (src),y
 sta pmbase+$300,x
 inx
 tya
 sec
 sbc #35
 tay
 cpy #18
 bne figure
 rts
; Four missiles side by side, missile 3 on the left, make one eight pixel figure.
placemissiles
 sta $d007
 adc #2
 sta $d006
 adc #2
 sta $d005
 adc #2
 sta $d004
 rts
; Double line missiles at pmbase+$180 share the frame with the boss players.
bosshero
 lda #3
 sta $d01d
 lda #$11
 sta $26f
 lda #$18
 sta $2c7
 ldx heroline
 ldy #8
 lda #0
wipeboss
 sta pmbase+$180,x
 inx
 dey
 bne wipeboss
 jsr herovisible
 beq bossblink
 lda px
 clc
 adc #44
 jsr placemissiles
 jsr heroframe
 tya
 asl
 asl
 asl
 tay
 lda py
 lsr
 clc
 adc #6
 sta heroline
 tax
 lda #8
 sta cellcount
bossfigure
 lda herobits,y
 sta pmbase+$180,x
 iny
 inx
 dec cellcount
 bne bossfigure
bossblink rts
