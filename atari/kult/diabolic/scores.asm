; High-score table: menu page 3, and name entry (page 4) after a qualifying game.
; Code and texts fill the retired enemy slots (workshop.RETIRED_SLOTS) left by
; the panel icons and the main-menu text; each segment is checked against its
; slot. The table and variables use the title's old display initializer
; ($C309). Both survive gameplay, so the scores last until the game is reloaded.
 opt h+
Table=$C309   ; 5 x (10 font codes, 4 BCD score bytes, most significant first)
Entry=Table+70
Cursor=Table+71
Score=Table+73 ; 4 bytes
Index=Table+77
Pos=Table+78
Left=Table+79
Lead=Table+80
Limit=Table+81
Page=$C0E2
Selected=$C0E1
Held=$C0E3
TitleEnter=$E460
TitleVictory=$E463
TitleDraw=$E469
TitleGlyph=$E46C
TitleSetup=$E478
TitleRecord=$E47B
NameRow=$8E ; text row 14

; ---- slots 5-6: entry points, qualifying check, table page
 org $5200
 jmp GameOver ; from $C160
 jmp Finished ; from $C1AC (all eight sectors)
 jmp Text     ; title Render, pages 3-4
 jmp NameTick ; title Tick, page 4
GameOver
 lda #0
 beq Check
Finished
 lda #2
Check
 pha
 ldx #3 ; $4E7F holds the two most significant digits
 ldy #0
Copy
 lda $4E7C,x
 sta Score,y
 iny
 dex
 bpl Copy
 lda #0
 sta Entry
Find
 ldx Entry
 lda Base,x
 clc
 adc #10
 tay
 ldx #0
Compare
 lda Score,x
 cmp Table,y
 bcc Lower
 bne Found
 iny
 inx
 cpx #4
 bne Compare
Lower
 inc Entry
 lda Entry
 cmp #5
 bcc Find
 pla
 beq Menu
 jmp TitleVictory
Menu
 jmp TitleEnter
Found
 ; Move the entries below down one place; the last one drops out.
 ldx Entry
 lda Base,x
 sta Limit
 ldx #55
 cpx Limit
 bcc Fill
Shift
 lda Table,x
 sta Table+14,x
 cpx Limit
 beq Fill
 dex
 jmp Shift
Fill
 ldx Limit
 ldy #10
 lda #0
Blank
 sta Table,x ; empty name
 inx
 dey
 bne Blank
Put
 lda Score,y
 sta Table,x
 inx
 iny
 cpy #4
 bne Put
 lda #0
 sta Cursor
 pla
 lda #4
 jmp TitleSetup
Text
 lda Page
 cmp #4
 bne Rows0
 jmp NameText
Rows0
 lda #0
 sta Index
Rows
 ldx Index
 lda #5
 sta $82
 txa
 clc
 adc #$8C ; rows 12-16
 sta $83
 txa
 clc
 adc #28 ; rank digit 1-5
 jsr Glyph
 inc $82
 ldx Index
 lda Base,x
 sta Pos
 jsr Name
 inc $82
 jsr Digits
 inc Index
 lda Index
 cmp #5
 bne Rows
 lda #<TableText
 sta $80
 lda #>TableText
 jmp Records
Digit
 bne Shown
 ldx Lead
 beq Glyph ; leading zero: space
Shown
 ldx #1
 stx Lead
 clc
 adc #27
Glyph
 jsr TitleGlyph
 inc $82
 rts
 ert * > $5300

; ---- slot 11: name page drawing
 org $5500
NameText
 lda #12
 sta $82
 lda #$8C
 sta $83
 ldx Entry
 lda Base,x
 clc
 adc #10
 sta Pos
 jsr Digits
 jsr DrawName
 lda #<NameText2
 sta $80
 lda #>NameText2
Records
 sta $81
 jmp TitleRecord
DrawName
 ; Ten letters on row 14, the cursor letter inverted.
 lda #11
 sta $82
 lda #NameRow
 sta $83
 ldx Entry
 lda Base,x
 sta Pos
 jsr Name
 lda Cursor
 clc
 adc #11
 sta $82
 ldx #8
Invert
 ldy #0
 lda ($82),y
 eor #$FF
 sta ($82),y
 lda $82
 clc
 adc #32
 sta $82
 dex
 bne Invert
 rts
Name
 lda #10
 sta Left
NameLetter
 ldx Pos
 lda Table,x
 jsr Glyph
 inc Pos
 dec Left
 bne NameLetter
 rts
Done
 lda #3
 sta Page
 lda #0
 sta Selected
 jmp TitleDraw
 ert * > $5580

; ---- slot 21: score digits, name-entry input
 org $5A00
Digits
 ; Four BCD bytes from Table+Pos, leading zeros shown as spaces.
 lda #0
 sta Lead
 lda #4
 sta Left
DigitPair
 ldx Pos
 lda Table,x
 lsr
 lsr
 lsr
 lsr
 jsr Digit
 ldx Pos
 lda Table,x
 and #15
 jsr Digit
 inc Pos
 dec Left
 bne DigitPair
 rts
NameTick
 jsr Event
 beq Idle
 cmp #$40
 bcs Key
 lsr
 bcs GoUp
 lsr
 bcs GoDown
 lsr
 bcs GoLeft
 lsr
 bcs CursorRight
 lsr
 bcs GoDone
Idle
 rts
GoUp
 jmp Up
GoDown
 jmp Down
GoDone
 jmp Done
GoLeft
 jmp CursorLeft
Key
 and #$3F
 cmp #$0C ; Return
 beq GoDone
 cmp #$34 ; Delete
 bne Letters
 jmp Delete
Letters
 ldx #26
FindKey
 cmp Keys,x
 beq Type
 dex
 bpl FindKey
 rts
Type
 txa ; Keys[0] is Space: font code 0, then A-Z are 1-26
 jsr Letter
 sta Table,x
CursorRight
 lda Cursor
 cmp #9
 bcs Redraw
 inc Cursor
Redraw
 jmp DrawName
 ert * > $5A80

; ---- slot 25: letter editing and input events
 org $5C00
Up
 lda #1
 bne Step
Down
 lda #26 ; -1 modulo 27
Step
 jsr Letter
 clc
 adc Table,x
 cmp #27
 bcc Store
 sbc #27
 bcs Store
CursorLeft
 lda Cursor
 beq Store+3 ; redraw only
 dec Cursor
 jmp DrawName
Delete
 lda Cursor
 beq Clear
 dec Cursor
Clear
 lda #0
 jsr Letter
Store
 sta Table,x
 jmp DrawName
Letter
 ; X = table offset of the cursor letter; A preserved.
 pha
 ldx Entry
 lda Base,x
 clc
 adc Cursor
 tax
 pla
 rts
Event
 ; New input since the previous frame: $40+key code, or joystick bits
 ; 1 up, 2 down, 4 left, 8 right, $10 fire.
 lda $C0E7 ; one-shot diagnostic input: 1 up, 2 down, 3 done, 4 right
 beq Hardware
 tax
 lda #0
 sta $C0E7
 lda Diagnostic-1,x
 rts
Hardware
 lda $D20F
 and #4
 bne Stick
 lda $D209
 and #$3F
 ora #$40
 bne Got
Stick
 lda $D300
 eor #$0F
 and #$0F
 ldx $D010
 bne Got
 ora #$10
Got
 ; Act only on a press that follows "nothing pressed". The title sets Held
 ; to 1 on entry, so a button still held from the game is ignored.
 ldx Held
 sta Held
 cpx #0
 bne Nothing
 ora #0
 rts
Nothing
 lda #0
 rts
 ert * > $5C80

; ---- slot 1 tail (after the panel's weapon icons): tables
 org $5040
Diagnostic dta $01,$02,$10,$08
Base dta 0,14,28,42,56
; Space, then A-Z as Atari key codes (font codes 0-26).
Keys dta $21,$3F,$15,$12,$3A,$2A,$38,$3D,$39,$0D,$01,$05,$00,$25,$23,$08,$0A,$2F,$28,$3E,$2D,$0B,$10,$2E,$16,$2B,$17
 icl 'scores-data.inc'
 ert * > $5080
