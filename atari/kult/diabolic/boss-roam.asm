; Timed roaming sub-bosses. Shared body, collision, death and PM shot renderers.
 opt h-
 org $0A8A
 jmp Dispatch
 jmp $4B00 ; load
 jmp $4B03 ; PAL frame
 jmp $4B06 ; selected design
 jmp $4B09 ; debug encounter kind
Type=$4E6E
Life=$4E6F
Step=$4E71
Point=$4E73
Phase=$2DC0
HeadX=$2D23
HeadY=$2D24
Dispatch
 lda Type
 beq Normal
 lda $FD04
 bne Normal
 lda $2D20
 cmp #4
 bne Normal
 lda $F398
 bne Dead
 lda $2D22
 beq Normal
 lda Phase
 beq Normal
 cmp #8
 bcs Normal
 cmp #3
 beq Exit
 lda Life+1
 ora Life
 beq Leave
 lda #1
 sta Phase
Snapshot
 ; VBI advances the path clock. Retry if it crosses a waypoint while sampled.
 ldx Point
 ldy Step
 cpx Point
 bne Snapshot
 lda Ease,y
 sta $2DC9
 txa
 clc
 adc #1
 and #15
 tay
 jsr Coordinate
 sta HeadX
 txa
 clc
 adc #16
 tax
 tya
 clc
 adc #16
 tay
 jsr Coordinate
 sta HeadY
 lda Step
 lsr
 lsr
 and #3
 sta $2DC8
 jsr Fire
 jmp $0312
Normal
 jmp $DAC3
Dead
 ; The pilot died: rewind the route. After respawn the boss flies back in to
 ; 88,48, its first waypoint, and roams from there without a jump.
 lda #0
 sta Step
 sta $4E72 ; path divider
 lda Type ; 1 starts at point 0, 2 at point 8
 and #2
 asl
 asl
 sta Point
 bpl Normal
Leave
 lda #3
 sta Phase
Exit
 lda HeadX
 cmp #128
 bcs Finished
 clc
 adc #3
 sta HeadX
 jmp $0312
Finished
 lda #10
 sta Phase
 lda #0
 sta $2D22
 sta Type
 ldx #7
Clear
 sta $74E0,x
 dex
 bpl Clear
 ldx #3
ClearShots
 sta $2D10,x
 dex
 bpl ClearShots
 jmp $0303
Coordinate
 ; Signed interpolation for arbitrary 16-unit-aligned destinations.
 ; Preserve X/Y so the same waypoint pair can drive both axes.
 lda Points,y
 sec
 sbc Points,x
 php
 bcs Magnitude
 eor #255
 clc
 adc #1
Magnitude
 lsr
 lsr
 lsr
 lsr
 sta $2DCC
 lda #0
Multiply
 dec $2DCC
 bmi Product
 clc
 adc $2DC9
 jmp Multiply
Product
 plp
 bcs Positive
 eor #255
 clc
 adc #1
Positive
 clc
 adc Points,x
 rts

Fire
 lda Step
 cmp #10
 bcs Ready
 lda #0
 sta $2DC5
 rts
Ready
 cmp #11
 bcc NoShot
 lda $2DC5
 bne NoShot
 inc $2DC5
 lda $2D00
 beq NoShot
 lda $2D10
 bne NoShot
 lda HeadX
 jsr $E300 ; no point-blank shots; fire only toward a player to our left
 bcs NoShot
 sta $2D14
 lda HeadY
 clc
 adc #16
 sta $2D18
 ldx #0
 lda $2D02
 pha
 lda #3
 sta $2D02
 sta $2D88
 jsr $E303 ; existing aimed-shot velocity calculation
 sta $2D1C
 pla
 sta $2D02
 lda #0
 sta $2D50
 lda #1
 sta $2D10
NoShot
 rts
; Sixteen destinations cover left/centre/right and all five height bands.
; Second boss starts at point 8, taking a different sequence immediately.
Points dta 88,8,88,40,72,8,56,88,88,24,72,8,88,40,8,72
 dta 48,16,80,16,64,80,32,16,48,80,16,48,64,16,64,80
; 25 steps x 3 PAL frames: .12s out to exactly 1/4 distance,
; hold through .30s, return by .42s, pause, then dash at .72s.
; The held quarter-distance point stays visible even at slower game updates.
Ease dta 0,2,4,4,4,4,2,0,0,0,0,0,2,4,6,8,10,12,14,16,16,16,16,16,16
 ert * > $0C8A
