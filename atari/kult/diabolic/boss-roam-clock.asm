; Reclaimed building-map page. E824 now selects the same blank map directly.
 opt h-
 org $4B00
 jmp Init
 jmp Frame
 jmp Design
 jmp Kind
Type=$4E6E
Life=$4E6F
Step=$4E71
Divider=$4E72
Point=$4E73
Moves=$4E74
Init
 lda #0
 ldx #6
Clear
 sta Type,x
 dex
 bpl Clear
 lda $2D20
 cmp #4
 bne Done
 lda $FB8B
 and #64
 beq Done
 lda $FB8B
 and #32
 beq Long
 lda #2
 sta Type
 lda #8
 sta Point
 lda #<750
 sta Life
 lda #>750
 bne High
Long
 inc Type
 lda #<1500
 sta Life
 lda #>1500
High
 sta Life+1
Done
 rts
Frame
 lda Type
 beq Done
 lda $2D20
 cmp #4
 bne Done
 lda $F398
 bne Done
 lda $2DC0
 beq Done
 cmp #3
 bcs Done
 lda Life
 ora Life+1
 beq Done
 lda Life
 bne Decrement
 dec Life+1
Decrement
 dec Life
 inc Divider
 lda $2D90
 beq Fast
 lda Divider
 cmp #9
 bcc Done
 bcs Advance
Fast
 lda Divider
 cmp #3
 bcc Done
Advance
 lda #0
 sta Divider
 inc Step
 lda Step
 cmp #25
 bcc Done
 lda #0
 sta Step
 inc Moves
 lda Point
 clc
 adc #1
 and #15
 sta Point
 rts
Design
 lda $4E75
 and #7
 tax
 lda $FD04
 bne Guardian
 lda Type
 beq Standard
 cmp #2
 bne Roamer
 txa
 ora #8
 tax
Roamer
 lda $4BF0,x
 rts
Guardian
 txa
 ora #8
 tax
Standard
 lda $C25C,x
 rts
Kind
 dey
 lda ($80),y
 bmi Laser
 and #64
 bne Roaming
 iny
 lda ($80),y
 and #$E0
 rts
Laser
 iny
 lda #$10
 rts
Roaming
 iny
 lda #$30
 rts
 ert * > $4BF0
 :($4BF0-*) dta 0
 ; sector schedules, installed by the resource packer
 :16 dta 0
