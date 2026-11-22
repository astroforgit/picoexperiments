 opt h-
 org $2F88
 jsr $E380
 jsr $F48C ; score
 ; Lives only: bombs, shields and clocks are shown in the top panel.
 lda $4E78
 sec
 sbc #1
 and #15
 asl
 asl
 asl
 tax
 lda #<($6684+21*32+14)
 sta $80
 lda #>($6684+21*32+14)
 sta $81
 jsr $EA34
 jsr $638D ; weapon icon, number and upgrades
 jmp $3B0F ; boss / sector dots
 :($2FD8-*) dta 0
 ; Pause boss movement, but keep collision checks alive for stationary bullets.
 lda $2D94
 beq BossMoves
 lda $FD04
 bne Collide
 lda $2D20
 cmp #4
 bne Done
Collide
 ldx #7
Loop
 lda $1BE0,x
 beq Next
 jsr $1809
Next
 dex
 bpl Loop
Done
 rts
BossMoves
 jmp $DAC0
 ert * > $3000
