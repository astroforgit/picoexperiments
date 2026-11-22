; Shared, right-edge-clipped 64x64 tile renderer for both boss types.
 opt h-
 org $0480
 jmp DrawBoss
 jmp CopyTile
 jmp VisibleActor
 jmp EraseRows
 jmp SelectBoss
DrawBoss
 jsr $1780
 jcs Done
 lda $FD04
 bne MainHealth
 lda $2D20
 cmp #4
 jne Done
 lda $2D22
 jmp HaveHealth
MainHealth
 lda $FD0A
HaveHealth
 jeq Done
 lda $2DC0
 cmp #4
 jeq Done
 cmp #5
 jeq Done
 cmp #7
 jeq Done
 lda $2D23
 cmp #128
 jcs Done
 ldx #9
SaveState
 lda $FCFA,x
 pha
 dex
 bpl SaveState
 lda $7439
 asl
 tay
 lda $2D23
 lsr
 lsr
 sta $2DCD
 lda #32
 sec
 sbc $2DCD
 cmp #8
 bcc WidthReady
 lda #8
WidthReady
 sta $2DCE,y
 lda $2D23
 clc
 adc $7446
 sta $FCFA
 lda $2D24
 sec
 sbc #16
 sta $FCFB
 lda $2DC8
 asl
 asl
 asl
 asl
 sta $FD00
 ; Four 64-byte maps share the same tile store. The sector chooses the art.
 jsr SelectBoss
 clc
 adc $FD00
 sta $FD00
 lda #8
 sta $FD01
Paint
 jsr $FD0B
 ldx $7439
 lda #1
 sta $2DD2,x
 lda $2D23
 sta $2DD4,x
 lda $2D24
 sta $2DD6,x
 lda $2DC8
 sta $2DD8,x
 stx $C26D
 jsr SelectBoss
 ldx $C26D
 sta $2DDA,x
 ldx #0
RestoreState
 pla
 sta $FCFA,x
 inx
 cpx #10
 bcc RestoreState
Done
 rts
SelectBoss
 jmp $0A93

; $FD84 has resolved the source tile into $82/83 and destination into $84/85.
; Rows are 64 bytes apart; only columns 0..31 belong to the visible sky.
CopyTile
 lda $2D23
 lsr
 lsr
 sta $2DCD
 lda $FD08
 asl
 clc
 adc $2DCD
 cmp #32
 bcs CopyDone
 cmp #31
 beq OneByte
 lda #2
 bne HaveBytes
OneByte
 lda #1
HaveBytes
 cmp #1
 beq NarrowTile
 lda #$9D
 bne TileWidth
NarrowTile
 lda #$BD
TileWidth
 sta $FDB1+9+12
 sta $FDB1+9+36
 sta $FDB1+9+60
 sta $FDB1+9+84
 lda $85
 sta $FDB1+11+0
 sta $FDB1+11+12
 sta $FDB1+11+24
 sta $FDB1+11+36
 sta $FDB1+11+48
 sta $FDB1+11+60
 sta $FDB1+11+72
 sta $FDB1+11+84
 lda #4
 sta $C270
 ldx $84
 ldy #0
 jmp $F4AD
CopyDone
 rts

; The eight sub-boss actors are collision targets, not visible sprites.
; Do not draw/back up blank tiles on top of the separately rendered boss.
; Keep the ordinary path for its death/rewards and all other encounters.
VisibleActor
 lda $FD04
 bne OrdinaryActor
 lda $2D20
 beq FormationActor
 cmp #4
 beq CheckSubBossActor
 ; Hide every meteor lane reservation until its scheduled entry.
 lda $2D40,y
 bmi HiddenActor
 jmp OrdinaryActor
FormationActor
 ; Loader runs after motion: these are still the previous wave's positions.
 lda $2D21
 bne OrdinaryActor
 lda $74E0,y
 cmp #16
 bne OrdinaryActor
 beq HiddenActor
CheckSubBossActor
 lda $2D22
 beq OrdinaryActor
 lda $F398
 bne OrdinaryActor
HiddenActor
 lda #$80
 rts
OrdinaryActor
 lda $74E0,y
 rts

; Full-width 64x64 erasure is the common case; partial exits use the
; original width-aware loop. FD09 already holds the number of scanlines.
EraseRows
 ldy $FD08
 cpy #7
 bne PartialErase
EraseFullRow
 lda #0
 sta ($F8),y
 dey
 sta ($F8),y
 dey
 sta ($F8),y
 dey
 sta ($F8),y
 dey
 sta ($F8),y
 dey
 sta ($F8),y
 dey
 sta ($F8),y
 dey
 sta ($F8),y
 clc
 lda $F8
 adc #64
 sta $F8
 bcc EraseAddressReady
 inc $F9
EraseAddressReady
 ldy #7
 dec $FD09
 bne EraseFullRow
 rts
PartialErase
 jmp $FCAE
 ert * > $0680
