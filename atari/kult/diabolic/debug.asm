; Test-only wave jump. No keyboard shortcut: tests and the emulator verifier
; store a request in $2D7E (1 boss, 2 top, 3 bottom, 4 right, 5 top/bottom,
; 6 mixed, 7 diagonals, 8 lasers, 9 timed roaming boss pair); it is cleared here.
 opt h-
 org $3F50
DebugWave
 ldx $2D7E
 beq NoRequest
 lda #0
 sta $2D7E
 cpx #10
 bcc JumpWave
NoRequest
 jmp $FB8C
JumpWave
 lda Kinds-1,x
 sta CompareKind+1
 jsr $FB5F
 ldy #1
 lda CompareKind+1
 beq FoundBoss
FindBoss
 jsr $DF18
CompareKind
 cmp #$80
 beq FoundBoss
 iny
 iny
 iny
 iny
 cpy #193
 bcc FindBoss
 jmp $FB8C
FoundBoss
 tya
 lsr
 lsr
 sta $FB8A
 lda #0
 sta $FD04
 sta $2DC0
 dec $2DC0 ; explicit debug jump, distinct from death/respawn phase zero
 sta $4E79
 sta $F398
 sta $2D61
 ldx #7
ClearActors
 sta $74E0,x
 sta $7482,x
 dex
 bpl ClearActors
 ldx #5
ClearPlayerShots
 sta $74E8,x
 dex
 bpl ClearPlayerShots
 ldx #3
ClearEnemyShots
 sta $2D10,x
 dex
 bpl ClearEnemyShots
 lda #12
 sta $E957
 lda #56
 sta $E958
 lda #40
 sta $F0BF
 jmp $FB8C
Kinds dta $80,$20,$40,$60,$C0,$E0,$A0,$10,$30
 ert * > $4000
