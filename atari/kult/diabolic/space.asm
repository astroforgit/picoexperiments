; Right-to-left grayscale parallax inspired by the supplied canvas example.
    opt h-
    org $4000
    jmp Init
    jmp Step
    jmp Menu
    jmp Tile
    jmp Raster
Init
    jsr $E9D6 ; builds both playfield lists; star rows get interrupts (title.asm Opcode)
    ; The blank lines above the playfield ($601B, $61DD) stay $00: no kernel.
    lda #$30
    sta $D407
    lda #3
    sta $D01D
    lda #$10
    sta $D01B
    lda #0
    sta Clock
    sta $2D20
    sta $2D60
    sta $2D61
    sta $2D63
    sta $2D64
    sta $2D7E
    sta $D008
    sta $D009
    sta $D00A
    sta $D00B
    lda #$55
    sta $D00C                 ; double-width missiles: bright 8x4 laser bolts
    lda #0
    sta $02C8
    lda #$0C
    sta $02C7
    lda #0
    ldx #2
ClearPhase
    sta Phase,x
    dex
    bpl ClearPhase
    lda #$0A
    sta $02C4
    ldx #3
Positions
    lda StarX,x
    sta $D000,x
    dex
    bpl Positions
    jsr InitShots
    jsr Twinkle
    rts
Step
    inc Clock
    ldx #2
Layers
    lda Phase,x
    clc
    adc Velocity,x
    sta Phase,x
Rows
    lda Phase,x
    cmp #4
    bcc NextLayer
    sec
    sbc #4
    sta Phase,x
    lda PositionPage,x
    sta ReadPosition+2
    sta WritePosition+2
    sec
    sbc #4
    sta WriteGlyph+2
    sec
    sbc #12
    sta ReadGlyph+2
    ; Only the star rows (build.py scenery): each star row and the one below.
    lda #23
    sta StarIndex
NextStar
    ldy StarIndex
    lda StarRows,y
    tay
    jsr MoveRow
    iny
    jsr MoveRow
    dec StarIndex
    bpl NextStar
    jmp Rows
MoveRow
ReadPosition
    lda $3800,y
    beq SkipRow
    sec
    sbc #1
    cmp #58
    bcs StoreRow
    lda #194
StoreRow
WritePosition
    sta $3800,y
    sta ClipMask+1
ReadGlyph
    lda $2800,y
ClipMask
    and $2C00
WriteGlyph
    sta $3400,y
SkipRow
    rts
NextLayer
    dex
    bpl Layers
    jsr Twinkle
    jsr Shots
    jmp $F908
Twinkle
    lda Clock
    lsr
    lsr
    and #15
    tay
    lda NearRamp,y
    sta $02C0
    tya
    clc
    adc #5
    and #15
    tay
    lda MidRamp,y
    sta $02C1
    tya
    clc
    adc #6
    and #15
    tay
    lda FarRamp,y
    sta $02C2
    lda #$0C
    sta $02C3
    rts
Menu
    lda #0
    sta $D01D
    ldx #7
Hide
    sta $D000,x
    dex
    bpl Hide
    lda $C3F1
    rts
Tile
    ; The old terrain scroll stays intact for enemies, but draws black tiles.
    lda #0
    jmp $E905
Raster
    pha
    lda $D40B
    cmp #84 ; star rows end at scanline 164; the bottom panel starts at 170
    bcc StarRow
    pla
    jsr $2E0C
    jmp $EA73
StarRow
    ; One interrupt per star row, on the playfield line two above it. Rows are
    ; odd scanlines at least 4 apart, so the row is 2*VCOUNT+3 (VCOUNT was read
    ; on the interrupt's own line). One WSYNC sets all three layers before the
    ; row, or on its first line if this ran late; a layer with no star reads 0.
    asl ; C=0
    adc #3
    sta Position0
    txa
    pha
    tya
    pha
    ldy Position0
    lda $3800,y
    sta Position0
    ldx $3900,y
    lda $3A00,y
    sta $D40A
    sta $D002
    stx $D001
    lda Position0
    sta $D000
    pla
    tay
    pla
    tax
    pla
    rti
InitShots
    lda #0
    sta FireClock
    sta EnemyIndex
    ldx #3
ClearShots
    sta Active,x
    sta $D004,x
    dex
    bpl ClearShots
    rts
Shots
    jsr $2AA8
    ; Four independent hardware missiles; no star renderer or blitter buffers.
    lda #0
    ldy #127
ClearMissilePage
    sta $3328,y
    sta $3728,y
    dey
    bpl ClearMissilePage
    sta $D003
    sta $D00B
    lda FireMode
    bne FireEnabled
    jsr InitShots
    rts
FireEnabled
    jmp FireGate
SkipFire
    jmp MoveShots
FireGate
    lda $2D94
    bne SkipFire
    lda $FD04
    bne SkipFire
    lda $2D20
    beq RegularFire
    cmp #7
    beq RegularFire
    cmp #4
    bne SkipFire
    lda $2D22
    bne BossAlive
    lda $4E6E
    bne SkipFire
    jsr InitShots
    jmp MoveShots
BossAlive
    lda $4E6E
    bne SkipFire
    jsr InitShots
    jmp MoveShots
RegularFire
    ; Easy ordinary and mixed waves never fire; boss AI is independent.
    lda $C0E9
    beq SkipFire
FireTick
    inc FireClock
    lda FireClock
    ldy $2D20
    cpy #7
    bne StandardInterval
    cmp #8
    bcs FireNow
    jmp MoveShots
StandardInterval
    cmp FireInterval
FireCompare
    bcs FireNow
    jmp MoveShots
FireNow
    lda #0
    sta FireClock
    ldx #3
FindFree
    lda Active,x
    beq ChooseEnemy
    dex
    bpl FindFree
    jmp MoveShots
ChooseEnemy
    lda $2D20
    cmp #7
    bne StandardEnemy
    jmp MixedShooter
StandardEnemy
    inc EnemyIndex
    lda EnemyIndex
    and #7
    ldy $2D20
    cpy #4
    bne FireFromEnemy
    and #4
    eor #4
FireFromEnemy
    sta EnemyIndex
    tay
    lda $74E0,y
    beq MoveShots
    bmi MoveShots
    and #7
    bne MoveShots
    lda $7462,y
    clc
    adc $7446
    adc $7444
    cmp #120
    bcs MoveShots
    cmp #24
    bcc MoveShots
    jsr $E300
    bcs MoveShots
    sta BulletX,x
    lda $746A,y
    clc
    adc #8
    cmp #124
    bcs MoveShots
    sta BulletY,x
    lda #0
    sta BulletDY,x
    lda FireMode
    cmp #2
    bne ActivateShot
    jsr $E303
AimDown
    sta BulletDY,x
ActivateShot
    lda #0
    sta BulletStyle,x
ActivateReady
    lda #1
    sta Active,x

MoveShots
    ldx #3
MoveOne
    lda #0
    sta $D004,x
    lda Active,x
    bne MoveActive
    jmp NextShot
MoveActive
    cmp #2
    bne LiveMissile
    jmp DrawLaser
LiveMissile
    lda $2D94
    bne BulletBoundsDone
    lda $C0E9
    bne VelocityTick
    lda $4E6C
    beq BulletBoundsDone
VelocityTick
    lda $2D20
    cmp #4
    bne NormalVelocity
    lda BulletX,x
    sec
    sbc $2D88,x
    jmp MovedX
NormalVelocity
    lda $2D20
    cmp #7
    bne StandardVelocity
    lda BulletX,x
    sec
    sbc #6
    jmp MovedX
StandardVelocity
    lda BulletX,x
    sec
    sbc FireSpeed
MovedX
    cmp #128
    bcs RemoveShot
    sta BulletX,x
    lda BulletY,x
    clc
    adc BulletDY,x
    cmp #125
    bcs RemoveShot
    sta BulletY,x
    lda BulletStyle,x
    beq BulletBoundsDone
    lda BulletY,x
    cmp #121
    bcs RemoveShot
BulletBoundsDone
    lda BulletY,x
    ; Narrow collision box around the visible player, respecting invulnerability.
    sec
    sbc $E958
    cmp #16
    bcs DrawShot
    lda BulletX,x
    sec
    sbc $E957
    cmp #20
    bcs DrawShot
    lda $F0BF
    bne RemoveShot
    lda $F398
    bne RemoveShot
    lda #3
    sta $F398
RemoveShot
    lda #0
    sta Active,x
    beq NextShot
DrawShot
    lda BulletStyle,x
    beq DrawLaser
    jsr DrawPlayerBullet
    jmp NextShot
DrawLaser
    lda BulletX,x
    clc
    adc #64
    sta $D004,x
    lda BulletY,x
    clc
    adc #40
    tay
    lda $3300,y
    ora ShotBits,x
    sta $3300,y
    iny
    lda $3300,y
    ora ShotBits,x
    sta $3300,y
    iny
    lda $3300,y
    ora ShotBits,x
    sta $3300,y
    iny
    lda $3300,y
    ora ShotBits,x
    sta $3300,y
NextShot
    dex
    bmi ShotsDone
    jmp MoveOne
ShotsDone
    rts
DrawPlayerBullet
    lda BulletX,x
    clc
    adc #64
    sta $D003
    lda BulletY,x
    clc
    adc #40
    tay
    ldx #0
PlayerBulletRows
    lda $2F80,x
    sta $3700,y
    iny
    inx
    cpx #8
    bcc PlayerBulletRows
    ldx #0
    rts
MixedShooter
    lda #6
    sta $2D9A
MixedCandidate
    inc EnemyIndex
    lda EnemyIndex
    cmp #2
    bcc MixedReset
    cmp #8
    bcc MixedIndex
MixedReset
    lda #2
    sta EnemyIndex
MixedIndex
    tay
    lda $74E0,y
    cmp #16
    bne MixedNext
    lda $2D40,y
    cmp #8
    bcc MixedNext
    cmp #128
    bcs MixedNext
    tya
    jmp FireFromEnemy
MixedNext
    dec $2D9A
    bne MixedCandidate
    jmp MoveShots
BulletStyle = $2D50
ShotBits dta 3,12,48,192
FireMode = $2D00
FireInterval = $2D01
FireSpeed = $2D02
FireClock = $2D03
EnemyIndex = $2D04
Active = $2D10
BulletX = $2D14
BulletY = $2D18
BulletDY = $2D1C
Position0 = $90
StarRows = $3800 ; 24 star rows, in rows 0-23 of the near layer's position table
StarIndex = $3818
Clock = $43FF
Phase dta 0,0,0
PositionPage dta $38,$39,$3A
Velocity dta 7,3,1
StarX dta 0,0,0,0
NearRamp dta 10,10,10,12,12,12,14,14,14,12,12,12,10,10,10,10
MidRamp dta 6,6,6,6,6,8,8,8,8,8,6,6,6,6,6,6
FarRamp dta 2,2,2,2,2,4,4,4,4,4,4,2,2,2,2,2
    ert * > $43FF
