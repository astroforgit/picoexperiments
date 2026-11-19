; Selected consumable recharge and fire-click gestures; retired title-art tail.
 opt h-
 org $CE00
 jmp Init
 jmp Frame
 jmp Fire
 jmp Stock
 jmp Activate
 jmp Select
Selected=$4E50
Progress=$4E51
Divider=$4E54
TabHeld=$4E57
ClickTime=$4E58
Pending=$4E59
Single=$4E5A
SlowDivider=$4E69
Init
 lda #0
 sta SlowDivider
 sta $4E6A
 sta $4E6B
 sta $4E6C
 sta $4E6D
 ldx #15
Clear
 sta Selected,x
 dex
 bpl Clear
 lda #$FF
 sta $4E60
 lda #1
 sta $F1FB
 rts
; Called once per PAL display frame. No zero page or Y use in interrupt context.
Frame
 txa
 pha
 lda $F398
 bne Cancel
 lda ClickTime
 beq Charge
 dec ClickTime
 bne Charge
 lda Pending
 sta Single
 lda #0
 sta Pending
Charge
 ; Recharge follows slowed gameplay; the click window keeps real-time timing.
 lda $2D90
 beq NormalCharge
 inc SlowDivider
 lda SlowDivider
 cmp #3
 bcc FrameDone
NormalCharge
 lda #0
 sta SlowDivider
 ldx Selected
 jsr Stock
 cmp #9
 bcs FrameDone
 inc Divider,x
 lda Divider,x
 cmp Rates,x
 bcc FrameDone
 lda #0
 sta Divider,x
 inc Progress,x
 lda Progress,x
 cmp #225
 bcc FrameDone
 lda #0
 sta Progress,x
 cpx #0
 bne EarnShield
 inc $2D91
 bne FrameDone
EarnShield
 cpx #1
 bne EarnBomb
 inc $4E77
 bne FrameDone
EarnBomb
 inc $2D70
FrameDone
 pla
 tax
 rts
Cancel
 lda #0
 sta ClickTime
 sta Pending
 sta Single
 lda $D010
 sta $F1FB
 jmp FrameDone
Stock
 cpx #0
 bne ShieldStock
 lda $2D91
 rts
ShieldStock
 cpx #1
 bne BombStock
 lda $4E77
 rts
BombStock
 lda $2D70
 rts
Select
 lda $F398
 bne SelectDone
 lda $D20F
 and #4
 bne ReleaseTab
 lda $D209
 and #$3F
 cmp #$2C ; Atari Tab
 bne ReleaseTab
 lda TabHeld
 bne SelectDone
 inc TabHeld
 inc Selected
 lda Selected
 cmp #3
 bcc Switched
 lda #0
 sta Selected
Switched
 lda #0
 sta ClickTime
 sta Pending
 sta Single
 rts
ReleaseTab
 lda #0
 sta TabHeld
SelectDone
 rts
Fire
 lda Single
 beq Edge
 lda #0
 sta Single
 jsr $F1FC ; original weapon cycling, exactly once for a single click
Edge
 lda $D010
 cmp $F1FB
 beq Shoot
 sta $F1FB
 cmp #0
 beq Shoot ; register clicks on release, never on held fire
 lda ClickTime
 bne Double
 lda #14 ; 280 ms PAL double-click window
 sta ClickTime
 lda #1
 sta Pending
 bne Shoot
Double
 lda #0
 sta ClickTime
 sta Pending
 sta Single
 jsr Activate
Shoot
 jmp $F242 ; uninterrupted original automatic player shooting
Activate
 lda $F398
 bne NoUse
 ldx Selected
 jsr Stock
 beq NoUse
 cpx #0
 bne UseShield
 lda $2D90
 bne NoUse
 dec $2D91
 lda #150
 sta $2D90
 lda #0
 sta $2D93
 rts
UseShield
 cpx #1
 bne UseBomb
 lda $2D61
 bne NoUse
 dec $4E77
 lda #17
 sta $2D61
 rts
UseBomb
 jmp $6393
NoUse
 rts
Rates dta 3,6,10 ; 675 / 1350 / 2250 PAL frames, about 1.5 / 3 / 5 normal waves
 ert * > $D000
