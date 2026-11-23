; Bottom HUD: weapon icon/number/upgrades and boss dots. Static art: hud_art.py.
 opt h-
 org $6384
 jmp HudUpdate
 jmp HudInit
 jmp BombKey
 jmp WeaponPreview
 jmp BossBar
 jmp BombPressed
HudInit
 sta $4E77
 sta $2D70
 jsr $2E0F
 jsr $CE00
 lda #0
 sta $2D71
 rts
HudUpdate
 jmp $2F88

WeaponPreview
 ; Selected weapon: 24x16 lane icon, its number and its upgrade dots.
 ; Redrawn only when the weapon or its points change (runs every update).
 lda $F24D
 and #3
 tay
 lda $F24E,y
 asl
 asl
 ora $F24D
 cmp WeaponShown
 bne NewWeapon
 rts
NewWeapon
 sta WeaponShown
 lda IconLow,y
 sta Icon+1
 lda IconHigh,y
 sta Icon+2
 lda #<($6684+3*32+6)
 sta $80
 lda #>($6684+3*32+6)
 sta $81
 ldx #0
IconRow
 ldy #0
IconByte
Icon
 lda Patterns,x
 sta ($80),y
 inx
 iny
 cpy #3
 bne IconByte
 lda $80
 clc
 adc #32
 sta $80
 bcc IconNext
 inc $81
IconNext
 cpx #48
 bne IconRow
 lda $F24D
 and #3
 tay
 clc
 adc #1
 asl
 asl
 asl
 tax
 lda #<($6684+22*32+4)
 sta $80
 lda #>($6684+22*32+4)
 sta $81
 jsr $EA34
 ; Each upgrade pickup adds 2 points (2, 4, 6): one dot per step.
 lda $F24D ; $EA34 used Y
 and #3
 tax
 lda $F24E,x
 lsr
 cmp #4
 bcc DotCount
 lda #3
DotCount
 tax
 lda Dot6,x
 sta $6684+24*32+6
 sta $6684+26*32+6
 lda Mid6,x
 sta $6684+25*32+6
 lda Dot7,x
 sta $6684+24*32+7
 sta $6684+26*32+7
 lda Mid7,x
 sta $6684+25*32+7
 rts
Dot6 dta $00,$E0,$EE,$EE
Mid6 dta $44,$E4,$EE,$EE
Dot7 dta $00,$00,$00,$E0
Mid7 dta $40,$40,$40,$E0
IconLow dta <Patterns,<(Patterns+48),<(Patterns+96),<(Patterns+144)
IconHigh dta >Patterns,>(Patterns+48),>(Patterns+96),>(Patterns+144)
BossBar
 ; 2 x 16 dots. Boss on screen: solid dots for its health (BossMeter scales
 ; it to 0-32). Otherwise hollow dots for the sector's progress toward it.
 ldy #0
 lda $2D2F
 beq Progress
 lda $2D2E
 jmp HaveDots
Progress
 ldy #3
 lda $4E79
 cmp #33
 bcc HaveDots
 lda #32
HaveDots
 cmp Dots
 bne NewDots
 cpy Style
 bne NewDots
 rts ; unchanged since the last update
NewDots
 sta Dots
 sty Style
 ldx #7
Pair
 txa
 jsr Code
 lda Top,y
 sta $6684+12*32+22,x
 sta $6684+14*32+22,x
 lda Mid,y
 sta $6684+13*32+22,x
 txa
 ora #8
 jsr Code
 lda Top,y
 sta $6684+19*32+22,x
 sta $6684+21*32+22,x
 lda Mid,y
 sta $6684+20*32+22,x
 dex
 bpl Pair
 rts
Code
 ; Y = dots filled in pair A (0, 1 or 2) + style offset.
 asl
 sta Two
 lda Dots
 sec
 sbc Two
 bcs NotBelow
 lda #0
NotBelow
 cmp #3
 bcc Clamped
 lda #2
Clamped
 clc
 adc Style
 tay
 rts
Top dta $00,$E0,$EE,$00,$E0,$EE
Mid dta $44,$E4,$EE,$44,$A4,$AA
Dots dta $FF ; never a real count: the first update draws
Style dta 0
WeaponShown dta $FF
Two dta 0
BombKey
 lda $D20F
 and #8
 beq BombPressed
 lda #0
 sta $2D71
 rts
BombPressed
 lda $2D71
 bne BombDone
 inc $2D71
 lda $2D70
 beq BombDone
 dec $2D70
 lda #0
 ldx #3
ClearHostile
 sta $2D10,x
 dex
 bpl ClearHostile
 jsr $0309
 bcc BombSound
 lda $FD04
 beq BombFormation
 lda $FD0A
 sec
 sbc #16
 bcs GuardianHealth
 lda #0
GuardianHealth
 sta $FD0A
 jmp BombSound
BombFormation
 jsr $2429
 beq BombOrdinary
 cmp #4
 bne BombSound
 lda #16
 sta $2D72
BombSkull
 ldx #0
 jsr $3B09
 dec $2D72
 bne BombSkull
 jmp BombSound
BombOrdinary
 ldy #7
BombEnemy
 lda $74E0,y
 cmp #$10
 bne BombNext
 lda #4
 sta $74E0,y
BombNext
 dey
 bpl BombEnemy
BombSound
 jmp $F38E
BombDone
 rts
Patterns=$4F80 ; hud_art.HUD_PATTERNS, four 48-byte icons
 ert * > $6684
