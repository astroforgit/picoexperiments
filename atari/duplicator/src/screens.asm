; Title, game loop, keys, status panel, colours, interrupts, sound effects

; ---- interrupts -----------------------------------------------------------
Vbi     cld
        lda dlivec
        sta VDSLST
        lda dlivec+1
        sta VDSLST+1
        lda #0
        sta $4d                 ; no attract mode
        inc fcnt
        jsr mus_frame
        ldx sfxpos
        beq vb2
        lda SfxTab,x
        cmp #$ff
        beq vb1
        sta AUDF4
        lda SfxTab+1,x
        sta AUDC4
        inx
        inx
        stx sfxpos
        jmp $e462
vb1     lda #0
        sta AUDC4
        sta sfxpos
        sta mus_sfx
vb2     jmp $e462

; Display list interrupts.  The one between two rows has little time: ANTIC takes most of the line, and a late character
; set shows the first line of a field from the row above.  So it does only that; the others follow each other by VDSLST.
dlivec  dta a(DliFloor)         ; the first one of a frame

DliRow  pha
        lda nextch
        sta WSYNC
        sta CHBASE
        clc
        adc #4
        sta nextch
        cmp #>CHARS+44
        bcc dr1
        lda #<DliPanel
        sta VDSLST
        lda #>DliPanel
        sta VDSLST+1
dr1     pla
        rti

DliFloor
        pha
        lda cfloor
        sta WSYNC
        sta HWBK
        lda #>CHARS+4
        sta nextch
        lda #<DliRow
        sta VDSLST
        lda #>DliRow
        sta VDSLST+1
        pla
        rti

DliPanel
        pha
        lda #0
        sta WSYNC
        sta HWBK
        lda pcol
        sta HWPF0
        lda pcol+1
        sta HWPF1
        lda pcol+2
        sta HWPF2
        lda #<DliText
        sta VDSLST
        lda #>DliText
        sta VDSLST+1
        pla
        rti

DliText pha
        lda #$e0
        sta WSYNC
        sta CHBASE
        lda #0
        sta HWPF2
        lda #$0a
        sta HWPF1
        pla
        rti

DliTitle                        ; four colours of their own for each of the 120 lines
        pha
        txa
        pha
        tya
        pha
        ldx #0
dt1     lda TITLE+$1300,x
        ldy TITLE+$1300+120,x
        sta WSYNC
        sta HWBK
        sty HWPF0
        lda TITLE+$1300+240,x
        sta HWPF1
        lda TITLE+$1300+360,x
        sta HWPF2
        inx
        cpx #120
        bne dt1
        lda #0
        sta WSYNC
        sta HWBK
        sta HWPF2
        lda #$0c
        sta HWPF1
        pla
        tay
        pla
        tax
        pla
        rti

; ---- the screen of the game -------------------------------------------------
MakeScreen
        ldx #0
        lda #0
ms1     sta SCREEN,x
        sta SCREEN+$100,x
        sta SCREEN+$200,x
        sta SCREEN+$270,x
        inx
        bne ms1
        ldy #0                  ; names beside the board: right half, field | field, left half
ms2     lda RowLo,y
        sec
        sbc #3
        sta gp
        lda RowHi,y
        sbc #0
        sta gp+1
        sty t1
        ldx #11
ms3     ldy MarginPos,x
        lda MarginChr,x
        sta (gp),y
        dex
        bpl ms3
        ldy t1
        iny
        cpy #11
        bne ms2
        ldx #0                  ; display list
ms4     lda DlData,x
        sta DLGAME,x
        inx
        cpx #DlEnd-DlData
        bne ms4
        rts
MarginPos dta 0,1,2,40,41,42,37,38,39,77,78,79
MarginChr dta 70,68,70,71,69,71,72,74,72,73,75,73

DlData  dta $70,$f0
        dta $44,a(SCREEN),$84
        :10 dta $04,$84
        dta $30
        dta $4e,a(PANEL)
        .rept 22
        dta $0e
        .endr
        dta $8e
        dta $10
        dta $42,a(TXT)
        dta $41,a(DLGAME)
DlEnd

GameColours                     ; A = brightness 0-7
        asl
        sta t1
        ldy #4
gc1     ldx ntsc
        lda Pal,y
        cpx #0
        beq gc2
        lda Pal+5,y
gc2     jsr Dim
        cpy #4                  ; the floor begins with the board, the border stays black
        bne gc5
        sta cfloor
        lda #0
gc5     sta COLOR0,y            ; steel amber black green floor
        dey
        bpl gc1
        lda #$28                ; hair
        ldx ntsc
        beq gc3
        lda #$38
gc3     jsr Dim
        sta PCOLR0
        sta PCOLR0+1
        sta PCOLR0+2
        sta PCOLR0+3
        rts
Dim     pha                     ; not brighter than t1
        and #$0f
        cmp t1
        bcc di1
        lda t1
di1     sta t2
        pla
        and #$f0
        ora t2
        rts
Pal     dta $98,$ea,$00,$ba,$90
        dta $98,$2a,$00,$da,$90
cfloor  dta 0
pcol    dta $f4,$fa,$ba         ; NTSC: one hue further, see TitlePage

FadeIn  lda #0
fa1     pha
        jsr GameColours
        lda #2
        jsr WaitA
        pla
        clc
        adc #1
        cmp #8
        bne fa1
        rts
FadeOut lda #7
fo1     pha
        jsr GameColours
        lda #2
        jsr WaitA
        pla
        sec
        sbc #1
        bpl fo1
        rts

; the three characters left and right of the board
Margins ldx #0
mr1     stx slt
        lda LBUF+187,x
        ldy #<$220
        jsr mr2
        ldx slt
        lda LBUF+198,x
        ldy #<$240
        jsr mr2
        ldx slt
        inx
        cpx #11
        bne mr1
        rts
mr2     sty dp
        sta t1
        asl
        asl
        asl
        asl
        asl
        sta gp
        lda t1
        lsr
        lsr
        lsr
        clc
        adc #>TILES
        sta gp+1
        lda slt
        asl
        asl
        adc #>CHARS+2
        sta dp+1
        ldy #31
mr3     lda (gp),y
        sta (dp),y
        dey
        bpl mr3
        rts

; ---- panel --------------------------------------------------------------------
Digit   sty t4                  ; A = 0-9 at column Y of the panel
        asl
        asl
        asl
        adc #$80
        sta gp
        lda #$e0
        sta gp+1
        tya
        clc
        adc #<[PANEL+320]
        sta dp
        lda #>[PANEL+320]
        adc #0
        sta dp+1
        ldx #0
dg3     txa
        tay
        lda (gp),y
        pha
        lsr
        lsr
        lsr
        lsr
        tay
        lda Wide,y
        ldy #0
        sta (dp),y
        pla
        and #15
        tay
        lda Wide,y
        ldy #1
        sta (dp),y
        lda dp
        clc
        adc #40
        sta dp
        bcc dg4
        inc dp+1
dg4     inx
        cpx #8
        bne dg3
        rts
Wide    dta $00,$02,$08,$0a,$20,$22,$28,$2a,$80,$82,$88,$8a,$a0,$a2,$a8,$aa

Panel_  lda #$ff                ; level and moves
        sta dig
        sta dig+1
        sta dig+2
        ldx level
        inx
        txa
        jsr Tens
        pha
        txa
        ldy #12
        jsr Digit
        pla
        ldy #14
        jsr Digit
PanelMoves                      ; only digits that have changed
        lda moves
        ldy moves+1
        ldx #0
pm1     cpy #1
        bcs pm2
        cmp #100
        bcc pm3
pm2     sec
        sbc #100
        bcs pm4
        dey
pm4     inx
        bne pm1
pm3     sta t1
        txa
        ldx #0
        jsr pm5
        lda t1
        jsr Tens
        sta t1
        txa
        ldx #1
        jsr pm5
        lda t1
        ldx #2
pm5     cmp dig,x
        beq te11
        sta dig,x
        ldy MoveCol,x
        jmp Digit
MoveCol dta 29,31,33
Tens    ldx #0                  ; A -> X tens, A ones
te10    cmp #10
        bcc te11
        sbc #10
        inx
        bne te10
te11    rts

Message                         ; A = number of a text of 40 letters
        tax
        lda TextLo,x
        sta gp
        lda TextHi,x
        sta gp+1
        ldy #39
mg11    lda (gp),y
        sta TXT,y
        dey
        bpl mg11
        rts
TextLo  dta <T_KEYS,<T_DEAD,<T_WON
TextHi  dta >T_KEYS,>T_DEAD,>T_WON

; ---- game -----------------------------------------------------------------------
StartGame
        jsr ScreenOff
        lda #<$f700             ; pictures that lay under the title
        sta gp
        sta dp
        lda #>$f700
        sta gp+1
        lda #>$4000
        sta dp+1
        ldx #9
        jsr RomCopyHigh
        ldx #5                  ; from the last row to the first
gp1     lda GapLo,x
        sta gp
        lda GapHi,x
        sta gp+1
        lda #$80
        sta dp
        txa
        asl
        asl
        adc #>CHARS+2
        sta dp+1
        inc gp+1                ; 384 bytes, backwards
        inc dp+1
        ldy #$7f
gp2     lda (gp),y
        sta (dp),y
        dey
        bpl gp2
        dec gp+1
        dec dp+1
        ldy #$ff
gp3     lda (gp),y
        sta (dp),y
        dey
        cpy #$ff
        bne gp3
        dex
        bpl gp1
        jsr MakeScreen
        lda #MUS_GAME
        jsr mus_start

BeginLevel
        jsr ScreenOff
        jsr LoadLevel
        jsr Nets
        jsr Margins
        lda #1                  ; down
        sta facing
        lda #$ff
        ldx #0
bl_1    sta DTID,x
        sta DOBJ,x
        sta BUFOF,x
        inx
        bne bl_1
        jsr Scan
        lda #0
        sta idle
        jsr BuildSlots
        jsr DrawAll
        jsr Panel_
        lda #0
        jsr Message
        lda #8
        sta px
        lda #0
        jsr GameColours
        lda #<DLGAME
        sta SDLSTL
        lda #>DLGAME
        sta SDLSTL+1
        lda #>CHARS
        sta CHBAS
        lda #<DliFloor
        sta dlivec
        lda #>DliFloor
        sta dlivec+1
        jsr WaitFrame
        lda #$3a
        sta SDMCTL
        lda #$c0
        sta NMIEN
        jsr WaitFrame
        jsr PlaceSlots
        lda #SFX_START-SfxTab
        jsr Sfx
        jsr FadeIn
        lda #$ff
        sta CH

Loop    jsr WaitFrame
        jsr Clocks
        bcc lp3
        inc idle
        lda idle
        cmp #94                 ; 30 + 64: never back below 30
        bcc lp2
        lda #30
        sta idle
lp2     jsr BuildSlots
        jsr Refresh
        jsr PlaceSlots
lp3     jsr Input
        lda won
        bne LevelDone
        lda pln
        beq lp4
        lda dead
        beq Loop
        lda #0
        beq lp5
lp4     lda dead
        bne Loop
        lda #1
lp5     sta dead
        jsr Message
        jmp Loop

Clocks                          ; every eighth frame the animations go on: carry
        lda fcnt
        sec
        sbc lastclk
        cmp #8
        bcc ck2
        lda fcnt
        sta lastclk
        inc clock
        ldx clk6
        inx
        cpx #6
        bcc ck1
        ldx #0
ck1     stx clk6
        sec
ck2     rts

LevelDone
        lda #2
        jsr Message
        lda #MUS_WIN
        jsr mus_start
        lda #0
        sta gstep
ld1     jsr BuildSlots
        lda gstep
        lsr
        cmp #4
        bcc ld2
        lda #3
ld2     clc
        adc #FR_WIN
        ldx #3
ld3     sta SLF,x
        dex
        bpl ld3
        sta wrow
        ldx #0                  ; the drawn part of her
ld4     stx slt
        cpx nslot
        bcs ld5
        lda SLC,x
        tax
        lda wrow
        jsr DrawFrame
        ldx slt
        inx
        bne ld4
ld5     jsr PlaceSlots
        lda #6
        jsr WaitA
        inc gstep
        lda gstep
        cmp #14
        bne ld1
        jsr FadeOut
        jsr HideSlots
        lda #0
        sta nslot
        ldx level
        inx
        cpx #LEVEL_COUNT
        bcs EndPage
        stx level
        lda #MUS_GAME
        jsr mus_start
        jmp BeginLevel

ScreenOff
        lda #0
        sta SDMCTL
        lda #$40
        sta NMIEN
        jsr WaitFrame
        jmp HideSlots

EndPage lda #0
        sta level
        lda #1
        dta $2c
TitlePage
        lda #0
        sta latch               ; 1 = after the last level
        jsr ScreenOff
        lda #$c0
        sta gp+1
        lda #>TITLE
        sta dp+1
        lda #0
        sta gp
        sta dp
        ldx #16
        jsr RomCopyHigh
        lda #$f2
        sta gp+1
        ldx #5
        jsr RomCopyHigh
        lda #$40
        sta NMIEN
        lda ntsc                ; its hues are one step further
        beq tp0
        ldx #0
tpa     lda TITLE+$1300,x
        jsr Hue
        sta TITLE+$1300,x
        lda TITLE+$1300+240,x
        jsr Hue
        sta TITLE+$1300+240,x
        inx
        cpx #240
        bne tpa
        lda pcol
        cmp #$f4
        bne tp0
        ldx #2
tpb     lda pcol,x
        jsr Hue
        sta pcol,x
        dex
        bpl tpb
tp0     ldx #0
tp1     lda #0
        sta MENU,x
        cpx #160
        bcs tp2
        lda MenuText,x
        sta MENU,x
tp2     inx
        bne tp1
        lda latch
        beq tp3
        ldx #39
tp4     lda EndText,x
        sta MENU,x
        dex
        bpl tp4
tp3     ldx #0                  ; display list: 120 lines, 102 before the border at $5000
        lda #$70
        jsr dl1
        lda #$f0
        jsr dl1
        lda #$4e
        jsr dl1
        lda #<TITLE
        jsr dl1
        lda #>TITLE
        jsr dl1
        ldy #101
        jsr dl2
        lda #$4e
        jsr dl1
        lda #0
        jsr dl1
        lda #>[TITLE+$1000]
        jsr dl1
        ldy #17
        jsr dl2
        ldy #0
tp5     lda MenuDl,y
        jsr dl1
        iny
        cpy #MenuDlEnd-MenuDl
        bne tp5
        jsr ShowLevel
        lda #<DLTITLE
        sta SDLSTL
        lda #>DLTITLE
        sta SDLSTL+1
        lda #$e0
        sta CHBAS
        lda #<DliTitle
        sta dlivec
        lda #>DliTitle
        sta dlivec+1
        lda #0
        sta COLBK
        lda #MUS_TITLE
        jsr mus_start
        jsr WaitFrame
        lda #$22
        sta SDMCTL
        lda #$c0
        sta NMIEN
        lda #$ff
        sta CH
        lda #20
        jsr WaitA
        lda #1
        sta held
tl_1    jsr WaitFrame
        lda STRIG0
        beq tl_go
        lda CONSOL
        lsr
        bcc tl_go
        lda CH
        cmp #$ff
        beq tl_stick
        ldx #$ff
        stx CH
        and #$3f
        cmp #33
        beq tl_go
        cmp #12
        beq tl_go
        cmp #37
        beq tl_mus
        cmp #6
        beq tl_less
        cmp #7
        beq tl_more
        bne tl_1
tl_mus  jsr Music
        jmp tl_1
tl_stick
        lda STICK0
        and #12
        cmp #12
        bne tl_2
        lda #1
        sta held
        bne tl_1
tl_2    dec held                ; repeats while it is held
        bne tl_1
        ldx #10
        stx held
        cmp #8
        beq tl_less
tl_more ldx level
        inx
        cpx #LEVEL_COUNT
        bcc tl_3
        ldx #0
        beq tl_3
tl_less ldx level
        dex
        bpl tl_3
        ldx #LEVEL_COUNT-1
tl_3    stx level
        jsr ShowLevel
        jmp tl_1
tl_go   lda STRIG0
        beq tl_go
        jmp StartGame

Hue     cmp #$10
        bcc hu1
        adc #$0f
        bcc hu1
        adc #$1f                ; $f is the same brown as 1 on PAL, 2 on NTSC
hu1     rts
dl1     sta DLTITLE,x
        inx
        rts
dl2     lda #$0e
        jsr dl1
        dey
        bne dl2
        rts
ShowLevel
        ldx level
        inx
        txa
        jsr Tens
        ora #16
        sta MENU+63
        txa
        ora #16
        sta MENU+62
        rts
Music   lda mus_mute
        eor #1
        sta mus_mute
        rts
MenuDl  dta $70,$42,a(MENU),$60,$42,a(MENU+40),$70,$42,a(MENU+80),$20,$42,a(MENU+120)
        dta $41,a(DLTITLE)
MenuDlEnd
GapLo   :6 dta <[$4000+#*384]
GapHi   :6 dta >[$4000+#*384]

; ---- keys and stick -----------------------------------------------------------
Input   lda CONSOL
        and #7
        cmp #7
        beq in1
        ldx latch
        bne in2
        inc latch
        cmp #3                  ; OPTION
        beq in_undo
        cmp #5                  ; SELECT
        beq in_rest
        cmp #6                  ; START: title
        bne in2
        pla
        pla
        jmp TitlePage
in_undo jmp DoUndo
in_rest jmp DoRestart
in_mus  jmp Music
in1     lda #0
        sta latch
in2     lda CH
        cmp #$ff
        beq in5
        ldx #$ff
        stx CH
        and #$3f
        cmp #23                 ; Z
        beq in_undo
        cmp #40                 ; R
        beq in_rest
        cmp #37                 ; M
        beq in_mus
        cmp #28                 ; ESC
        bne in3
        pla
        pla
        jmp TitlePage
in3     jsr KeyDir
        bpl Go
in5     jsr HeldDir
        bpl Go
        rts

; One step; while the stick or the key is held the next one follows at once
Go      ldx #0
        stx cont
        stx steps
go2     ldx pln
        bne go1
        rts
go1     jsr Turn
        jsr PanelMoves
        jsr Clocks
        inc steps
        lda won
        bne go4
        lda mcnt                ; against a wall: wait for the next picture
        beq go4
        jsr HeldDir
        bmi go3
        ldx #1
        stx cont
        bne go2
go3     lda steps               ; repeats of a held key are no steps of their own
        cmp #2
        bcc go4
        lda #$ff
        sta CH
go4     rts

HeldDir                         ; A = direction that is held, or $ff (N)
        lda STICK0
        and #15
        cmp #15
        beq hd2
        tax
        lda StickDir,x
        bpl hd1
        ldy facing              ; between two directions: the old one stays
        txa
        and StickBit,y
        bne hd3
        tya
hd1     rts
hd2     lda SKSTAT
        and #4
        bne hd3
        lda KBCODE
        and #$3f
        jmp KeyDir
hd3     lda #$ff
        rts
StickBit dta 1,2,4,8
DoUndo  jsr UndoTurn
        bcc un_no
        lda #SFX_UNDO-SfxTab
        bne do1
DoRestart
        jsr Restart
        lda #SFX_START-SfxTab
do1     jsr Sfx
        lda #0
        sta idle
        jsr BuildSlots
        jsr Refresh
        lda #8
        sta px
        jsr WaitFrame
        jsr PlaceSlots
        jmp PanelMoves
un_no   rts
KeyDir  ldx #3
kd1     cmp KeyTab,x
        beq kd2
        dex
        bpl kd1
kd2     txa
        rts
KeyTab  dta 14,15,6,7
StickDir
        dta $ff,$ff,$ff,$ff,$ff,$ff,$ff,3,$ff,$ff,$ff,2,$ff,1,0,$ff

; ---- sound effects on voice 4 ---------------------------------------------------
EventSound
        lda ev
        beq es9
        ldx #7                  ; the most important one
es1     asl
        bcs es2
        dex
        bpl es1
es9     rts
es2     lda EvSfx,x
Sfx     sta mus_sfx
        sta sfxpos
        rts
EvSfx   dta SFX_STEP-SfxTab,SFX_PUSH-SfxTab,SFX_KEY-SfxTab,SFX_GATE-SfxTab
        dta SFX_COPY-SfxTab,SFX_GONE-SfxTab,SFX_ALIEN-SfxTab,SFX_CAUGHT-SfxTab
