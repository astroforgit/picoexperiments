 lda entry
 sta px
 lda entry+1
 sta py
 lda entry+2
 sta aim
 lda #0
 sta wavecount
 sta left
 sta slots
 sta notice
 sta noticetime
 lda #255
 sta bossidx
 lda #0
 ldx #31
cleared
 sta life,x
 dex
 bpl cleared
 ldx room
 lda visited,x
 bne firstvisit
 lda info+9
 sta left
 ldx #0
 ldy #10
initfoe
 cpx info+9
 beq waves
 jsr place
 tya
 clc
 adc #6
 tay
 inx
 bne initfoe
waves
 lda info,y
 sta wavecount
 beq firstvisit
 iny
 ldx #0
initwave
 tya
 sta waveidx,x
 lda info+6,y
 sta waveleft,x
 clc
 adc left
 sta left
 lda info+8,y
 sta wavelo,x
 lda info+9,y
 sta wavehi,x
 tya
 clc
 adc #12
 tay
 inx
 cpx wavecount
 bne initwave
firstvisit
 lda left
 sta wavetotal
 rts
