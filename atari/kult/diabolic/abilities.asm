; Selected consumable recharge, item selection and second-button use.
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
Previous=$4E58 ; $FF after Init: each source must be seen released first
Held=$4E59
Level=$4E5A
Scan=$4E5E
PotState=$4E67 ; two bytes; kept across games, captured once per load
SlowDivider=$4E69
BannerTime=$4E5F ; see banner.asm
BannerDL=$DAB5
Init
 ; Show the normal band; a running sector card (BannerTime, kept here
 ; because New Game raises the card first) reappears on the next frame.
 jsr Restore
 lda #0
 sta SlowDivider
 sta $4E6A
 sta $4E6B
 sta $4E6C
 sta $4E6D
 ldx #14 ; $4E50-$4E5E
Clear
 sta Selected,x
 dex
 bpl Clear
 lda #$FF
 sta Previous
 sta $4E60
 lda #1
 sta $F1FB
 rts
; Called once per PAL display frame. No zero page or Y use in interrupt context.
Frame
 txa
 pha
 jsr Banner
 jsr Buttons
 lda $F398
 bne Cancel
Charge
 ; Recharge follows slowed gameplay.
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
; Tab cycles; keys 1/2/3 pick Time/Shield/Bomb directly.
Select
 lda $F398
 bne SelectDone
 lda $D20F
 and #4
 bne ReleaseTab
 lda $D209
 and #$3F
 ldx #2
FindItem
 cmp ItemKeys,x
 beq Direct
 dex
 bpl FindItem
 cmp #$2C ; Atari Tab
 bne ReleaseTab
 lda TabHeld
 bne SelectDone
 inc TabHeld
 inc Selected
 lda Selected
 cmp #3
 bcc SelectDone
 lda #0
 sta Selected
 rts
Direct
 stx Selected
 rts
ReleaseTab
 lda #0
 sta TabHeld
SelectDone
 rts
; Buttons 2/3 of a two-button joystick (Joy2B+ pins 5/9, POT0/POT1), or
; joystick 2 fire. Wiring differs, so a pot press is any change from the
; level the line had after its first completed scan. Interrupt context: A/X.
Buttons
 lda #0
 sta Scan
 ldx #1
Pot
 lda $D200,x
 cmp #128
 lda #1
 rol ; 2 low, 3 high
 sta Level
 lda PotState,x
 cmp #2
 bcs Known
 inc PotState,x ; 0: first scan running; 1: this scan is the resting level
 cmp #1
 bne NextPot
 lda Level
 sta PotState,x
 bne NextPot
Known
 cmp Level
 beq NextPot
 lda Scan
 ora PotBits,x
 sta Scan
NextPot
 dex
 bpl Pot
 lda $D011
 bne Released2
 lda Scan
 ora #4
 sta Scan
Released2
 lda Scan
 sta Held
 sta $D20B ; POTGO: the next scan completes within this frame
 rts
; A fire click changes weapon on release. A second-button press uses the item.
Fire
 ldx Held
 txa
 eor Previous
 stx Previous
 and Previous
 beq Edge
 jsr Activate
Edge
 lda $D010
 cmp $F1FB
 beq Shoot
 sta $F1FB
 cmp #0
 beq Shoot ; register clicks on release, never on held fire
 jsr $F1FC ; original weapon cycling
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
; Runs below the top band (bottom-HUD interrupt), so ANTIC has already read
; this frame's band. Both gameplay display lists get the same 24-line band:
; 3 blank, two mode 6 text lines, a 1-line JMP back to the 4 blank lines.
Banner
 lda BannerTime
 beq BannerDone
 dec BannerTime
 beq Restore
 lda #$D8 ; the title font is laid out as an ANTIC character set
 sta $D409
 ldx #9
ShowBand
 lda BannerDL,x
 sta $6001,x
 sta $61C3,x
 dex
 bpl ShowBand
 lda #$D6 ; second list returns to its own blank lines
 sta $61CB
 lda #$61
 sta $61CC
BannerDone
 rts
Restore
 ldx #9
NormalBand
 lda #$0F
 cpx #4
 bcs FillBand
 lda Band,x
FillBand
 sta $6001,x
 sta $61C3,x
 dex
 bpl NormalBand
 rts
Band dta $30,$4F,$50,$4C
ItemKeys dta $1F,$1E,$1A ; 1 2 3
PotBits dta 1,2
Rates dta 3,6,10 ; 675 / 1350 / 2250 PAL frames, about 1.5 / 3 / 5 normal waves
 ert * > $D000
