;  KOSMOTRONIK for the stock Atari XL/XE (64 KB, no VBXE) with a 1 MB AtariMax cartridge.   Build: ./build.sh    How it works: README.md

        opt h+
        icl 'gen/equ.asm'
        icl 'src/equ.asm'
        icl 'gen/course.asm'

        org $2000
start   sei                     ; no OS from here on
        cld
        lda #0
        sta NMIEN
        sta DMACTL
        sta IRQEN
        ldx #$ff
        txs
        lda #$ff                ; the ROM is needed once more, for its letters
        sta PORTB
        jsr font_init
        lda #$fe                ; RAM under the OS
        sta PORTB
        ldx #0
        txa
z1      sta $84,x               ; ($80 - $83 too, see below)
        inx
        cpx #$7c
        bne z1
        ldx #0
z2      sta $0600,x
        sta $0700,x
        sta PM+$300,x
        sta PM+$400,x
        sta PM+$500,x
        sta PM+$600,x
        sta PM+$700,x
        inx
        bne z2
        lda #$40                ; both pictures empty
        sta p+1
        lda #0
        ldx #96
z3      ldy #95
z4      sta (p),y
        dey
        bpl z4
        inc p+1
        dex
        bne z3
        ldx #NSTARS-1           ; stars around the porthole
z7      lda star_y,x
        sta p+1
        lda star_b,x
        ldy star_x,x
        sta (p),y
        pha
        tya
        ora #32
        tay
        pla
        sta (p),y
        pha
        tya
        eor #96
        tay
        pla
        sta (p),y
        dex
        bpl z7
        lda #>sq1l
        sta ma+1
        lda #>sq1h
        sta mb+1
        lda #>sq2l
        sta mc+1
        lda #>sq2h
        sta md+1
        lda PALNTS
        and #$0e
        sta ntsc
        lda #255
        sta keynow
        sta keyold
        sta shape
        sta theme
        jsr squares
        jsr display_init
        jsr title_list
        ldx #7                  ; players: middle of the picture is 128
z5      lda hpos,x
        sta HPOSP0,x
        dex
        bpl z5
        ldx #3
z6      lda pcols,x
        sta COLPM0,x
        lda #0
        sta SIZEP0,x
        dex
        bpl z6
        lda #$21                ; in front, two and two mixed
        sta PRIOR
        lda #>PM
        sta PMBASE
        lda #>FONT
        sta CHBASE
        lda #0
        sta COLBK
        sta COLPF3
        jsr mus_init
        jsr course_set
        jsr to_title
        lda #$c0
        sta NMIEN
        jmp loop
hpos    dta 120,120,128,128, 0,0,0,0
pcols   dta $86,$08,$86,$08

; ------------------------------------------------------------ one picture after the other
loop    lda mode
        bne fly
        ldx #TITLE_BANK         ; the title shows its picture out of the cartridge
        lda ntsc
        beq pal
        ldx #TITLE_BANK2        ; (with the hues of NTSC)
pal     lda BANKSW,x
        jsr title_kernel
        jsr title_step
        jmp loop
fly     jsr step_all
        lda mode
        beq loop
        jsr bends
        jsr clear
        jsr tunnel
        lda mode
        cmp #3
        beq boom
        jsr obstacles
        jsr bricks
        jmp draw2
boom    jsr explosion
draw2   jsr ship
        jsr hud
        jsr theme_step
        inc pics
        bne l1
        inc pics+1
l1      lda flip                ; the last one must be on the screen first
        bne l1
        ldx buffer
        inx
        stx flip
l2      ldx vbi.shown           ; draw where nothing is shown and nothing waits
        ldy next1,x
        lda flip
        beq l3
        sec
        sbc #1
        stx t0
        clc
        adc t0                  ; 3 - both
        eor #3
        tay
l3      cpx vbi.shown
        bne l2
        cpy #3
        bcs l2
        sty buffer
        jmp loop
next1   dta 1,2,0

; the rules for the time that has passed
.proc step_all
        jsr input
        jsr music_key
        sei
        lda clock50
        ldx #0
        stx clock50
        cmp #3
        bcc s1
        inc late
        cmp #6
        bcc s1
        lda #5                  ; (slower rather than jumping)
s1      sta tmpy
        ldx mode
        dex
        beq flight
        dex
        beq pause
        dex
        beq crash
        jsr newfire             ; 4: the end: fire starts again
        bcs further
        lda contin              ; (or goes on from there, and down starts again)
        beq f4_
        lda joyold
        and #15
        bne f4_
        lda joy
        and #2
        bne again
f4_
        lda #$1c
        jsr newkey
        bcs totitle
        rts
again   jmp to_flight
further lda contin
        beq again
        jsr go_on
        jmp to_flight.enter
totitle jmp to_title
pause   jsr newfire
        bcs resume
        lda #$0a
        jsr newkey
        bcs resume
        lda #$1c
        jsr newkey
        bcs totitle
        rts
resume  lda #1
        sta mode
        jmp no_text
crash   clc
        lda boomt
        adc tmpy
        sta boomt
        cmp #45
        bcc no
        lda #4
        sta mode
        jmp panel_end
no      rts
flight  lda joy                 ; the chosen controls
        sta t0
        ldx control
        and #12
        beq f0_
        eor turnx,x
f0_     sta t1
        lda t0
        and #3
        beq f1_
        eor turny,x
f1_     ora t1
        sta stick
        lda #$0a
        jsr newkey
        bcs halt
        lda #$1c
        jsr newkey
        bcc steps
halt    jsr steps               ; the time until now still counts, or the music would be ahead
        lda mode
        cmp #1
        bne nostep
        lda #2
        sta mode
        jmp panel_pause
turnx   dta 0,12,0,12
turny   dta 0,0,3,3
steps   lda tmpy
        beq nostep
        lda run_idx
        sta tmpx
        jsr rules_step
        lda run_idx             ; a new stage every five obstacles
        cmp tmpx
        beq t5_
        jsr mod5
        bne t5_
        inc stage
t5_     lda mode
        cmp #3
        beq nostep
        dec tmpy
        jmp steps
nostep  rts
.endp
.proc music_key
        lda #$25                ; M: music on and off
        jsr newkey
        bcc s0
        lda muted
        eor #1
        sta muted
s0      rts
.endp

.proc title_step
        jsr input
        jsr music_key
        jsr newfire
        bcc t1_
        jmp to_flight
t1_     lda jumpto              ; (tests)
        beq t0_
        jsr to_flight
        lda jumpto
        lsr @
        sta demo
        lda #0
        sta jumpto
        rts
t0_     lda joy                 ; up and down choose the line, left and right change it
        and #15
        beq t3_
        ldx joyold
        bne t3_
        ldx menurow
        lsr @
        bcs up_
        lsr @
        bcs down_
        ldy #1
        lsr @
        bcc c0_
        ldy #$ff                ; left: back
c0_     tya
        dex
        bpl c1_
        clc                     ; line 0: first stage
        adc practice
        bpl c3_
        lda #ENDLESS
c3_     cmp #ENDLESS+1
        bcc c4_
        lda #0
c4_     sta practice
        jmp panel_title
c1_     bne c5_
        lda level               ; line 1: level
        eor #1
        sta level
        jmp panel_title
c5_     dex
        bne c6_
        lda noenergy            ; line 2: energy
        eor #1
        sta noenergy
        jmp panel_title
c6_     dex
        bne c7_
        lda contin              ; line 3: going on
        eor #1
        sta contin
        jmp panel_title
c7_     clc                     ; line 4: controls
        adc control
        and #3
        sta control
        jmp panel_title
up_     dex
        bpl r0_
        ldx #4
        bne r0_
down_   inx
        cpx #5
        bcc r0_
        ldx #0
r0_     stx menurow
        jmp panel_title
t3_     rts
.endp

.proc to_title
        lda #0
        sta flip
        lda #1
        sta stage
        lda #3
        sta vbi.blank
        lda #0
        sta mode
        sta practice
        jsr ship                ; (away)
        jsr panel_title
        lda #MUS_TITLE
        jmp mus_start
.endp

; the course of the chosen level is switched on
.proc course_set
        ldx #1
        lda level
        beq c1
        ldx #EASY_BANK
c1      stx levnow
        lda BANKSW,x
        rts
.endp

.proc to_flight
        jsr course_set
        lda #0
        sta nohit
        sta demo
        ldx practice
        inx
        stx stage
        jsr fly_start
enter   lda #6                  ; dark until the first picture is there
        sta vbi.blank
        lda #1
        sta mode
        jsr no_text
        lda #SFX_BEGIN
        jsr sfx_start
        lda #0
        sta clock50
        lda #MUS_GAME
        jmp mus_start
.endp

; the letters of the OS and our own; before the ROM goes
.proc font_init
        ldx #0
f1      lda $e000,x
        sta FONT,x
        lda $e100,x
        sta FONT+$100,x
        lda $e200,x
        sta FONT+$200,x
        lda $e300,x
        sta FONT+$300,x
        inx
        bne f1
        ldx #ownend-ownfont-1
f2      lda ownfont,x
        sta FONT+8*PL_S,x
        dex
        bpl f2
        rts
ownfont dta $0c,$3c,$60,$3c,$06,$06,$3c,0
        dta $0c,$3c,$66,$66,$66,$66,$3c,0
        dta 0,$60,$68,$70,$e0,$60,$7e,0
        dta $0c,$66,$76,$7e,$7e,$6e,$66,0
        dta $77,$77,$77,$77,$77,$77,$77,0                   ; two parts of the energy, one, none
        dta $70,$70,$70,$70,$70,$70,$77,0
        dta 0,0,0,0,0,0,$77,0
ownend
.endp
        icl 'src/math.asm'
        icl 'src/draw.asm'
        icl '../vbxe/src/sound.asm'
        icl 'gen/tables.asm'
low_end
        .if low_end > $4000
        .error "low program too long"
        .endif

        org $c000
        icl '../../../makeatarimusic/player/player.asm'
        icl '../vbxe/music/orbita.asm'
mid_end
        .if mid_end > $d000
        .error "music too long"
        .endif

        org COL
        ins 'gen/masks.bin'
        icl 'src/scene.asm'
        icl '../vbxe/src/rules.asm'
        icl 'src/ui.asm'
high_end
        .if high_end > $fffa
        .error "program too long"
        .endif
        icl 'gen/rules.asm'     ; small tables behind the rows of the pictures
        org $fffa
        dta a(nmi),a(start),a(irq)

        opt h-
        opt f-
