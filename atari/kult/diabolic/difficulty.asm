; Helpers occupy unused rows outside the star tables' visible range 40..167.
 opt h+
Difficulty=$C0E9
Selected=$C0E1
Command=$C0E5
LifeDropped=$4E6A
FirePhase=$4E6B
BulletPhase=$4E6C
BossPhase=$4E6D
 org $28A8
 jmp WaveHP
WaveHP
 sta $FC09
 lda #0
 sta LifeDropped
 lda Difficulty
 cmp #2
 beq HPDone
 dey
 dey
 lda ($80),y
 and #$E0
 iny
 iny
 cmp #$80
 beq BossHP
 cmp #0
 beq ShipHP
 cmp #$E0
 bne HPDone
ShipHP
 lda Difficulty
 beq OneHP
 lda $FC09
 cmp #4
 bne OneHP
 lda #2
 bne StoreHP
OneHP
 lda #1
 bne StoreHP
BossHP
 lda Difficulty
 bne HPDone
 lda $FC09
 lsr
 bne StoreHP
 lda #1
StoreHP
 sta $FC09
HPDone
 rts
 ert * > $2900
 org $29A8
 jmp Drop
 jmp Life
Drop
 lda $4A00,y
 beq DropDone
 pha
 lda Difficulty
 cmp #2
 beq OriginalDrop
 lda LifeDropped
 bne OriginalDrop
 tya
 lsr
 lsr
 lsr
 and #7
 cmp #3
 beq GiveLife
 cmp #5 ; extra Easy lives replace common drops, preserving rare bombs
 bne OriginalDrop
 lda Difficulty
 bne OriginalDrop
GiveLife
 inc LifeDropped
 pla
 lda #8
 rts
OriginalDrop
 pla
DropDone
 rts
Life
 lda $4E78
 cmp #9
 bcs LifeDone
 clc
 adc #1
 sta $4E78
LifeDone
 jmp $F9CC
 ert * > $2A00
 org $2AA8
 jmp Pace
 jmp BossPace
 jmp MainMax
Pace
 lda $2D94
 bne PaceDone
 ldx #2
PaceLoop
 inc FirePhase,x
 lda FirePhase,x
 cmp Periods,x
 bcc NextPace
 lda #0
 sta FirePhase,x
NextPace
 dex
 bpl PaceLoop
PaceDone
 rts
BossPace
 lda Difficulty
 bne FullPace
 lda BossPhase
 bne FullPace
 sec
 rts
FullPace
 clc
 rts
MainMax
 lda Difficulty
 bne FullHealth
 lda #50
 rts
FullHealth
 lda #100
 rts
Periods dta 4,5,7
 ert * > $2B00
 org $38A8
 jmp FilterMeteors
 jmp MainStore
 jmp Warning
 jmp MeteorReady
MeteorReady
 lda $2D40,x
 cmp #255
 beq ReadyDone
 lda $2D21
 cmp #192
ReadyDone
 rts
FilterMeteors
 lda Difficulty
 bne FilterDone
 lda $2D20
 cmp #4
 beq FilterDone
 cmp #7
 beq FilterDone
 ldx #6
FilterLoop
 lda #128
 sta $74E0,x
 lda #255
 sta $2D40,x
 txa
 sec
 sbc #4
 tax
 bpl FilterLoop
FilterDone
 rts
MainStore
 jsr $2AAE
 sta $FD0A
 rts
Warning
 pha
 lda Difficulty
 bne OldWarning
 pla
 clc
 adc #13 ; 50 -> 63 frames (nearest whole frame above +25%)
 rts
OldWarning
 pla
 rts
 ert * > $3900
 org $39A8
 jmp Label
Label
 lda #22
 sta $82
 lda #$8D
 sta $83
 lda Difficulty
 asl
 sta $C0EA
 asl
 clc
 adc $C0EA
 sta $C0EA
 clc
 adc #6
 sta $C0EB
Letter
 ldx $C0EA
 lda Names,x
 jsr $E46C
 inc $82
 inc $C0EA
 lda $C0EA
 cmp $C0EB
 bne Letter
 rts
; Native title font indices: A=1..Z=26, space=0.
Names dta 5,1,19,25,0,0,14,15,18,13,1,12,8,1,18,4,0,0
 ert * > $3A00
 org $3AA8
Options
 lda Command
 cmp #3
 beq ChooseOption
 jsr $E46F
 lda Command
 cmp #1
 bne Down
 dec Selected
 bpl Mark
 lda #2
 bne Store
Down
 inc Selected
 lda Selected
 cmp #3
 bcc Mark
 lda #0
Store
 sta Selected
Mark
 jmp $E46F
ChooseOption
 lda Selected
 cmp #2
 beq Back
 jsr $E46F
 lda Selected
 bne ChangeDifficulty
 lda $C0E0
 eor #1
 sta $C0E0
 bpl Updated
ChangeDifficulty
 ldx Difficulty
 lda NextDifficulty,x
 sta Difficulty
Updated
 jmp $E472
Back
 jmp $E475
NextDifficulty dta 1,2,0
 ert * > $3B00
