; Native title UI. Replaces retired title music; gameplay code starts at E7A4.
 opt h-
 org $E460
 jmp Enter
 jmp Victory
 jmp Tick
 jmp Draw
 jmp Glyph
 jmp MarkOptions
 jmp TextDone
 jmp Back
 jmp Setup ; A = page (scores.asm: 4 = name entry after a high score)
 jmp Record ; draw text records from ($80)
 jmp Opcode ; display-list builder: playfield line opcodes (space.asm stars)
Sound=$C0E0
Selected=$C0E1
Page=$C0E2
Held=$C0E3
Active=$C0E4
Command=$C0E5
Frame=$C0E6
Victory
 lda #2
 bne Setup
Enter
 lda #0
Setup
 sta Page
 sei
 lda #0
 sta $D40E
 sta $D400
 sta $022F
 sta $D01D
 sta $D404
 sta $D405
 sta Selected
 sta Command
 ldx #8
Silence
 sta $D200,x
 sta $02C0,x
 dex
 bpl Silence
 lda #$FE
 sta $D301
 ldx #5
Vectors
 lda $C303,x
 sta $FFFA,x
 dex
 bpl Vectors
 lda #$5F
 sta $0222
 lda #$C3
 sta $0223
 lda #$C8
 sta $D409
 lda #2
 sta $D401 ; inverse characters are solid highlights
 lda #$0E
 sta $02C5
 lda #$00
 sta $02C6
 lda #$03
 sta $D20F
 lda #1
 sta Active
 sta Held ; require release before selecting, including after game over
 jsr Draw
 lda #$10
 sta $0230
 lda #$C0
 sta $0231
 lda #$21 ; narrow, 32-byte bitmap DMA; no PM DMA
 sta $022F
 lda #$40
 sta $D40E
 cli
Loop
 lda $14
Wait
 cmp $14
 beq Wait
 sta Frame
 jsr Tick
 jmp Loop
Tick
 lda Page
 cmp #4
 bne Menu
 jmp $5209 ; scores.asm NameTick
Menu
 jsr ReadInput
 cmp #0
 bne HaveInput
 sta Held
 rts
HaveInput
 cmp Held
 bne NewInput
 rts
NewInput
 sta Held
 lda Page
 beq Main
 lda Command
 cmp #4
 beq Back
 lda Page
 cmp #2
 bcs Back ; credits and high scores
 jmp $3AA8
Back
 lda #0
 sta Page
 sta Selected
 jmp Draw
Main
 lda Command
 cmp #3
 beq Choose
 cmp #4
 beq Done
 jsr HighlightMain ; XOR removes the previous selection only
 lda Command
 cmp #1
 bne Down
 dec Selected
 bpl Refresh
 lda #3
 bne Store
Down
 inc Selected
 lda Selected
 cmp #4
 bcc Refresh
 lda #0
Store
 sta Selected
Refresh
 jmp HighlightMain
Choose
 lda Selected
 beq Start
 sta Page
 lda #0
 sta Selected
 jmp Draw
Released
 sta Held
Done
 rts
Start
 ; Tick was called by Loop. Discard exactly that return, not the loader's.
 pla
 pla
 lda #0
 sta Active
 sta $D40E
 sta $D400
 sta $022F
 sta $02C5
 lda #$40
 sta $D40E
 jmp $C158 ; native fresh-game setup, no old fade/title/display list
ReadInput
 lda $C0E7 ; one-shot diagnostic input, zero during normal play
 beq HardwareInput
 pha
 lda #0
 sta $C0E7
 pla
 jmp Input
HardwareInput
 lda #0
 sta Command
 lda $D20F
 and #4
 bne Joystick
 lda $D209
 and #$3F
 cmp #$2E ; W
 beq Up
 cmp #$0E ; minus / Atari up arrow
 beq Up
 cmp #$3E ; S
 beq DownKey
 cmp #$0F ; equals / Atari down arrow
 beq DownKey
 cmp #$0C ; Return
 beq Fire
 cmp #$1C ; Escape
 beq Escape
Joystick
 lda $D010
 beq Fire
 lda $D300
 and #1
 beq Up
 lda $D300
 and #2
 beq DownKey
 lda Command
 rts
Up
 lda #1
 bne Input
DownKey
 lda #2
 bne Input
Fire
 lda #3
 bne Input
Escape
 lda #4
Input
 sta Command
 rts
Draw
 lda #0
 sta $022F
 sta $D400
 jsr Render
 lda #$21
 sta $022F
 rts
Render
 lda #$62
 sta $80
 lda #$C3
 sta $81
 lda #0
 sta $82
 lda #$80
 sta $83
Decode
 jsr ReadByte
 ldx #1
 cmp #$CF
 beq ZeroRun
 cmp #$BF
 bne Emit
 jsr ReadByte
 pha
 jsr ReadByte
 tax
 pla
 jmp Emit
ZeroRun
 jsr ReadByte
 tax
 lda #0
Emit
 ldy #0
 sta ($82),y
 inc $82
 bne Emitted
 inc $83
Emitted
 dex
 bne Emit
 ldx $83
 cpx #$98
 bcc Decode
 lda Page
 beq Text
 lda #$8A
 sta $83
 lda #0
 sta $82
 tay
Clear
 sta ($82),y
 iny
 bne Clear
 inc $83
 ldx $83
 cpx #$96
 bcc Clear
Text
 lda Page
 cmp #3
 bcc Pages
 jmp $5206 ; scores.asm: high-score table or name entry
Pages
 ldx Page
 lda $C0F1,x
 sta $80
 lda $C0F4,x
 sta $81
Record
 jsr ReadByte
 cmp #$FF
 beq TextDone
 sta $82
 jsr ReadByte
 sta $83
 jsr ReadByte
 sta Count
Letters
 jsr ReadByte
 jsr Glyph
 inc $82
 dec Count
 bne Letters
 jmp Record
TextDone
 lda Page
 beq HighlightMain
 cmp #2
 bcs HighlightBack
 jsr $39A8
 lda #23
 sta $82
 lda #$8C
 sta $83
 lda #15
 jsr Glyph
 inc $82
 lda Sound
 beq Off
 lda #14
 jsr Glyph
 inc $82
 lda #0 ; erase the final F when switching OFF back to ON
 jsr Glyph
 jmp MarkOptions
Off
 lda #6
 jsr Glyph
 inc $82
 lda #6
 jsr Glyph
MarkOptions
 lda Selected
 cmp #2
 beq HighlightBack
 clc
 adc #$8C
 bne Wide
HighlightBack
 lda #$95
Wide
 ldx #26
 ldy #3
 bne Highlight
HighlightMain
 lda Selected
 asl
 clc
 adc #$8D
 ldx #11
 ldy #0 ; columns 0-10, clear of the ship
Highlight
 sta $83
 sty $82
 stx Count
 ldx #8
InvertRow
 ldy #0
Invert
 lda ($82),y
 eor #$FF
 sta ($82),y
 iny
 cpy Count
 bne Invert
 lda $82
 clc
 adc #32
 sta $82
 bcc SamePage
 inc $83
SamePage
 dex
 bne InvertRow
 rts
ReadByte
 ldy #0
 lda ($80),y
 inc $80
 bne ReadDone
 inc $81
ReadDone
 rts
Glyph
 ; Eight rows, 32 bytes apart; restore the caller's text position.
 ldx #$D8
 asl
 asl
 asl
 bcc FontPage
 inx
FontPage
 sta $84
 stx $85
 lda $82
 pha
 lda $83
 pha
 ldx #8
GlyphRow
 ldy #0
 lda ($84),y
 sta ($82),y
 inc $84
 bne FontNext
 inc $85
FontNext
 lda $82
 clc
 adc #32
 sta $82
 bcc PixelNext
 inc $83
PixelNext
 dex
 bne GlyphRow
 pla
 sta $83
 pla
 sta $82
 rts
Opcode
 ; Called by the gameplay display-list builder ($E9FB) for line X (128..1 =
 ; rows 0..127, scanlines 42..169). Returns its mode F + LMS + HSCROL opcode
 ; with the interrupt bit two lines above a star row (scanline 172-X; stars
 ; start on odd scanlines 45..163, see build.py scenery), and Y = 0.
 txa
 eor #$FF
 sec
 sbc #83
 tay
 cmp #164
 bcs Plain ; the star tables end there; difficulty code follows
 and #1
 beq Plain
 lda $3800,y
 ora $3900,y
 ora $3A00,y
 beq Plain
 lda #$DF
 dta $2C ; BIT abs: skip the next LDA
Plain
 lda #$5F
 ldy #0
 rts
Count=$C0E8
End
 ert End>$E7A4
