; KOSMOTRONIK for the Atari XL/XE with VBXE.  Build: ./build.sh    Engine and rules: README.md

        opt h+
        icl 'gen/equ.asm'
        icl 'src/equ.asm'
        icl 'src/load.asm'      ; first in the file: it unpacks the pieces that follow it

        org $2000
start   lda vb_ok
        bne ok
        ldx #0                  ; no VBXE: say so
        lda #11
        sta $342
        lda #<novbxe
        sta $344
        lda #>novbxe
        sta $345
        lda #<(novbxe_end-novbxe)
        sta $348
        stx $349
        jsr CIOV
        jmp *
novbxe  dta 'KOSMOTRONIK NEEDS A VBXE (FX CORE).',$9b
novbxe_end
ok      lda #0
        sta SDMCTL
        sta COLOR4
        ldx #0                  ; variables (VB is set)
z1      sta $0600,x
        sta $0480,x
        inx
        bne z1
        ldx #$7d
z2      sta $82,x
        dex
        bpl z2
        ldx #2                  ; everything was "used" before: the first picture clears it
z3      lda bt_eend,x
        sta elast,x
        lda bt_pend,x
        sta plast,x
        dex
        bpl z3
        lda #MAXLINES
        sta llast
        sta wlast
        lda #255
        sta wskip
        lda $d014
        and #$0e
        sta ntsc
        lda #255
        sta keynow
        sta keyold
        jsr squares
        jsr engine_init
        ldx #0
        txa
z4      sta WINDOW,x            ; parameters
        sta WINDOW+$100,x
        sta WINDOW+$200,x
        sta WINDOW+$300,x
        sta WINDOW+$400,x
        sta WINDOW+$500,x
        sta WINDOW+$600,x
        inx
        bne z4
        ldx #14                 ; the sheet of every sprite
        lda #V_SPR>>16
z5      sta ps_sh,x
        dex
        bpl z5
        jsr colours_init
        jsr hud_clear
        jsr display_init
        jsr mus_init
        lda #7
        ldx #>vbi
        ldy #<vbi
        jsr SETVBV
        jsr to_title

; ------------------------------------------------------------ one picture after the other
        jsr prepare
loop    jsr poll
        lda qlen                ; the last picture must be on the screen before its predecessor is overwritten
        ora flip
        bne loop
        lda buffer
        sta p_fb
        ldx #0
        jsr start_chain         ; tunnel and spokes, prepared already
        jsr wires_begin
        jsr obstacles
        jsr wires_end
        ldx #9                  ; the lines once more, for the obstacles
        jsr start_chain
        ldx #12
        jsr start_chain
        jsr bricks
        jsr ship
        lda #0
        sta comon
        lda mode
        cmp #3
        beq l0a
        jsr marks
        jmp l0b
l0a     jsr explosion
l0b     lda comon
        beq l0
        ldx #3
        jsr start_chain
l0      ldx #6
        jsr start_chain
        inc pics
        bne l1
        inc pics+1
l1      jsr step_all            ; while it draws: the next step and everything for the next tunnel
        jsr hud
        jsr theme_step
        jsr prepare
        jmp loop

.proc prepare
        jsr camera
        jsr tunnel
        jmp spokelines
.endp

; the rules for the time that has passed
.proc step_all
        jsr input
        lda #$25                ; M: music on and off
        jsr newkey
        bcc s0
        lda muted
        eor #1
        sta muted
s0      sei
        lda clock50
        ldx #0
        stx clock50
        cli
        cmp #3
        bcc s1
        inc late
        cmp #5
        bcc s1
        lda #4                  ; (slower rather than jumping)
s1      sta tmpy
        ldx mode
        beq title
        dex
        jeq flight
        dex
        beq pause
        dex
        beq crash
; 4: the end
        .ifdef AUTOPLAY
        lda #200                ; by itself back to the title after 8 seconds
        jsr waited
        bcs totitle
        .endif
        jsr newfire             ; fire starts again
        bcs further
        lda contin              ; (or goes on from there, and down starts again)
        beq f4_
        lda joyold
        and #15
        bne f4_
        lda joy
        and #2
        bne again
f4_     lda #$1c
        jsr newkey
        bcs totitle
        rts
further lda contin
        beq again
        jsr go_on
        jmp to_flight.enter
again   jmp to_flight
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
        jmp sprites_off
crash   clc
        lda boomt
        adc tmpy
        sta boomt
        cmp #45
        bcc no
        lda #4
        sta mode
        jsr panel_end
        jmp panel_on
no      rts
title   jsr newfire
        bcs again
        .ifdef AUTOPLAY
        lda joy
        and #15
        beq tw_
        lda #0
        sta idle
tw_     lda #125                ; 5 seconds of the title, then it flies
        jsr waited
        bcc tx_
        lda #2
        sta jumpto
tx_
        .endif
        lda jumpto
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
        cmp #ENDLESS+1
        bcs t3_
        sta practice
        bcc t2_
c1_     bne c2_
        lda level               ; line 1: level
        eor #1
        sta level
        jmp t2_
c2_     dex
        bne c3_
        lda noenergy            ; line 2: energy
        eor #1
        sta noenergy
        jmp t2_
c3_     dex
        bne c4_
        lda contin              ; line 3: going on
        eor #1
        sta contin
        jmp t2_
c4_     dex
        bne c5_
        clc                     ; line 4: controls
        adc control
        and #3
        sta control
        jmp t2_
c5_     lda marksw              ; line 5: marks
        eor #1
        sta marksw
        jmp t2_
up_     dex
        bpl r0_
        ldx #5
        bne r0_
down_   inx
        cpx #6
        bcc r0_
        ldx #0
r0_     stx menurow
t2_     jsr panel_title
t3_     lda #1
        sta demo
        jmp steps
flight
        .ifdef AUTOPLAY
        lda demo                ; fire: a game of one's own
        beq fx_
        jsr newfire
        bcs again_
fx_
        .endif
        lda joy                 ; the chosen controls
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
        jsr panel_pause
        jmp panel_on
        jmp steps
turnx   dta 0,12,0,12
turny   dta 0,0,3,3
steps   lda tmpy
        jeq nostep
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
        .ifdef AUTOPLAY
again_  jmp to_flight
waited  inc idle                ; C = 1: for A pictures nobody did anything
        cmp idle
        bcs wa_
        lda #0
        sta idle
        sec
        rts
wa_     clc
        rts
        .endif
.endp

.proc squares                   ; the tables of all products
        lda #0
        sta t0                  ; i * i / 4
        sta t1
        sta t2                  ; i
        sta t3
        sta p0
        sta p1
        lda #>sq1l
        sta p0+1
        lda #>sq1h
        sta p1+1
        ldy #0
q1      lda t0
        sta (p0),y
        lda t1
        sta (p1),y
                                ; + (i + 1) / 2
        lda t3
        lsr @
        lda t2
        ror @                   ; i / 2, C = odd
        adc t0
        sta t0
        bcc q2
        inc t1
q2      inc t2
        bne q3
        inc t3
q3      iny
        bne q1
        inc p0+1
        inc p1+1
        lda p0+1
        cmp #>sq1h
        bne q1
        ldx #0
        ldy #255
q4      lda sq1l,y
        sta sq2l,x
        lda sq1h,y
        sta sq2h,x
        lda sq1l+1,x
        sta sq2l+256,x
        lda sq1h+1,x
        sta sq2h+256,x
        dey
        inx
        bne q4
        lda #1                  ; RESET: start the machine anew (DOS is gone)
        sta COLDST
        rts
.endp

.proc to_title
        lda #0
        sta idle
        sta mode
        sta practice
        lda #1
        sta nohit
        sta demo
        sta stage
        jsr fly_start
        jsr sprites_off
        jsr panel_title
        jsr logo_on
        jsr panel_on
        lda #MUS_TITLE
        jmp mus_start
.endp

; The course of the chosen level.  The cartridge has a bank for it; the program file has its part behind the program, and
; that changes places with the one at $a000.
.proc course_set
        lda level
        cmp levnow
        beq done
        sta levnow
        lda rt_level            ; RAM or cartridge?
        eor #$ff
        sta rt_level
        cmp rt_level
        beq ram
        ldx #1
        lda level
        beq bank_
        ldx #EASY_BANK
bank_   lda $d500,x
done    rts
ram     eor #$ff
        sta rt_level
        lda #<rt_level
        sta p0
        lda #>rt_level
        sta p0+1
        lda #<ez_level
        sta p1
        lda #>ez_level
        sta p1+1
        ldy #0
s1      lda (p0),y
        tax
        lda (p1),y
        sta (p0),y
        txa
        sta (p1),y
        inc p0
        bne s2
        inc p0+1
s2      inc p1
        bne s3
        inc p1+1
s3      lda p0
        cmp #<rt_level_end
        bne s1
        lda p0+1
        cmp #>rt_level_end
        bne s1
        rts
.endp

.proc to_flight
        jsr course_set
        lda #0
        sta idle
        sta nohit
        sta demo
        ldx practice
        inx
        stx stage
        jsr fly_start
enter   lda #1
        sta mode
        jsr sprites_off
        lda #SFX_BEGIN
        jsr sfx_start
        lda #0
        sta clock50
        lda #MUS_GAME
        jmp mus_start
.endp

        icl 'src/engine.asm'
        icl 'src/scene.asm'
        icl 'src/rules.asm'
        icl 'src/ui.asm'
        icl 'src/sound.asm'
        icl '../../../makeatarimusic/player/player.asm'
        icl 'music/orbita.asm'
        icl 'gen/rules.asm'
abscol  ins 'gen/abs.bin'
        icl 'gen/tables.asm'
        icl 'gen/easy.asm'
code_end
        .if code_end > $8c00
        .error "program too long"
        .endif

        org $a000               ; the cartridge keeps this bank switched on, the XEX loads it into the RAM under BASIC
        icl 'gen/route.asm'
route_end_
        .if route_end_ > $bfe0
        .error "route too long"
        .endif
