 ; Cartridge-only changes to the decoded 64K runtime.
 opt h+
Pattern=$2d05
Phase=$2d06
Kind=$2d07
Timer=$2d0b
Active=$2d10
PosX=$2d14
PosY=$2d18
Delta=$2d1c
Mode=$2d20
Age=$2d21
Level=$c0e9
Sine=$7164
 ; Each star uses the same $08 glyph on two consecutive lines. Advance once
 ; and write the clipped pair together instead of walking two lookup rows.
 org $4093
 sta Read+2
 sta Put+2
 sta Put2+2
 sec
 sbc #4
 sta Glyph+2
 sta Glyph2+2
 lda #23
 sta $3818
Row
 ldy $3818
 lda $3800,y
 tay
Read
 lda $3800,y
 beq Advance
 sec
 sbc #1
 cmp #58
 bcs Visible
 lda #194
Visible
Put
 sta $3800,y
Put2
 sta $3801,y
 sec
 sbc #60
 cmp #128
 lda #0
 bcs Clipped
 lda #8
Clipped
Glyph
 sta $3400,y
Glyph2
 sta $3401,y
Advance
 dec $3818
 bpl Row
 jmp $4083
 ert * > $40de

 ; The old glyph pages are now free up to the difficulty helpers at +$a8.
 ; Keep the original entry/exit horizontal offsets and all actor state.
 org $3c48
 jmp Flight
 org $2800
Flight
 lda Age
 bne Continue
 lda #1
 sta Age
 lda #0
 sta Phase
 jsr SelectPattern
 sta Pattern
Continue
 inc Phase
 lda Pattern
 bne Formation
 jmp $e7a4
Formation
 ; Eight ships rotate in an ellipse, a moving gate, or a sine train.
 ldx #7
Actor
 lda Pattern
 cmp #2
 beq Gate
 cmp #3
 beq Train
 txa
 asl
 asl
 asl
 asl
 asl
 clc
 adc Phase
 clc
 adc Phase
 tay
 lda Sine,y
 asl
 sta $746a,x
 tya
 clc
 adc #64
 tay
 lda Sine,y
 clc
 adc #32
 jmp StoreX
Gate
 lda Phase
 asl
 tay
 lda Sine,y
 lsr
 lsr
 sta Offset
 lda Lanes,x
 cpx #4
 bcc Upper
 sec
 sbc Offset
 jmp PutY
Upper
 clc
 adc Offset
PutY
 sta $746a,x
 lda GateX,x
 jmp StoreX
Train
 lda Phase
 asl
 clc
 adc Trail,x
 tay
 lda Sine,y
 asl
 sta $746a,x
 lda TrainX,x
StoreX
 sta $7462,x
 dex
 bpl Actor
 rts
 ert * > $28a8
 org $2c60
Offset dta 0
Lanes dta 0,13,26,39,73,86,99,112
GateX dta 70,80,90,100,100,90,80,70
TrainX dta 28,40,52,64,76,88,100,112
Trail dta 0,16,32,48,64,80,96,112
 ert * > $2ca0

 ; Replace only the regular firing decision. Mixed waves retain their pace.
 org $41d7
 jmp Pace
 org $2900
Pace
 inc $2d03
 lda Mode
 bne Mixed
 lda Level
 cmp #2
 beq Hard
 lda $2d03
 cmp #17
 jmp $41ee
Hard
 lda $2d03
 cmp #12
 jmp $41ee
Mixed
 lda $2d03
 cmp #8
 jmp $41ee
 ; Search all eight live actors, in rotating order. Do not retry an unsafe
 ; muzzle here. The original gate still checks x, y and player distance.
 org $420f
 jmp Shooter
 org $2928
Shooter
 ldy #8
Find
 inc $2d04
 lda $2d04
 and #7
 sta $2d04
 stx SavedX
 tax
 lda $74e0,x
 beq Miss
 bmi Miss
 and #7
 beq Found
Miss
 ldx SavedX
 dey
 bne Find
 jmp $4274
Found
 txa
 ldx SavedX
 jmp $4222
SavedX dta 0
 ; FB8A already points to the next record by the first movement update.
 ; Four 2-bit patterns per byte, least significant pair first.
SelectPattern
 lda $fb8a
 sec
 sbc #1
 cmp #48
 bcs Fallback
 pha
 lsr
 lsr
 ldx $4e75
 cpx #8
 bcs InvalidSector
 clc
 adc Base,x
 tay
 pla
 and #3
 tax
 lda $2ca0,y
ShiftPair
 dex
 bmi Selected
 lsr
 lsr
 jmp ShiftPair
Selected
 and #3
 rts
InvalidSector
 pla
Fallback
 lda #0
 rts
Base dta 0,12,24,36,48,60,72,84
 ert * > $29a8

 ; Arm hardware missiles in the existing shared pool, never evict a live one.
 org $426a
 jmp Launch
 org $2a00
Launch
 lda #0
 sta $2d50,x
 sta Timer,x
 sta Kind,x
 lda #1
 sta Active,x
 lda Mode
 bne Ready
 lda Pattern
 sta Kind,x
 cmp #1
 beq Fan
 cmp #2
 beq Bounce
 cmp #3
 bne Ready
 ; Coast for six steps before locking onto the player's new lane once.
 lda #0
 sta Delta,x
 lda #6
 sta Timer,x
Ready
 jmp $4274
Bounce
 ; Fire into the nearer edge. The reflected shot crosses the formation.
 lda PosY,x
 cmp #62
 lda #251
 bcc SetSlope
 lda #5
SetSlope
 sta Delta,x
 jmp Ready
Fan
 ldy #3
 lda #2
 sta Wing
TryWing
 lda Active,y
 bne Occupied
 lda PosX,x
 sta PosX,y
 lda PosY,x
 sta PosY,y
 lda #0
 sta Kind,y
 sta $2d50,y
 lda #1
 sta Active,y
 lda Delta,x
 clc
 adc Wing
 sta Delta,y
 lda Wing
 bmi Ready
 lda #254
 sta Wing
Occupied
 dey
 bpl TryWing
 bmi Ready
Wing dta 0
 ert * > $2aa8

 org $42ba
 jsr Curve
 jmp $42c1
 org $2c00
Curve
 lda Mode
 bne Straight
 lda Kind,x
 cmp #2
 beq Reflect
 cmp #3
 bne Straight
 lda Timer,x
 beq Straight
 dec Timer,x
 bne Straight
 lda PosX,x
 sec
 sbc $e957
 bcc Straight
 cmp #32
 bcc Straight
 jsr $e303
 ; Clamp the one-time course correction to three rows per tick.
 cmp #$80
 bcs Negative
 cmp #4
 bcc SetDY
 lda #3
 bne SetDY
Negative
 cmp #253
 bcs SetDY
 lda #253
SetDY
 sta Delta,x
Straight
 lda PosX,x
 sec
 sbc $2d02
 rts
Reflect
 lda PosY,x
 clc
 adc Delta,x
 cmp #125
 bcc Straight
 lda #0
 sec
 sbc Delta,x
 sta Delta,x
 jmp Straight
 ert * > $2c60
