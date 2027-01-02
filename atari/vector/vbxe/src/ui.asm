; Texts (the system's letters), line of state, panel, input, colours.

PL_S = $80                      ; letters that the system does not have
PL_O = $81
PL_L = $82
PL_N = $83
E_FULL = $84                    ; energy: two parts, one, none
E_HALF = $85
E_NONE = $86

; letter A (screen code) at tx, page ty (bits 8-15) of 64 KB bank 6, colour tcol, size tdbl (0, 1)
.proc putch
        ldx #0
        stx p0+1
        cmp #$80
        bcs own
        asl @
        asl @
        rol p0+1
        asl @
        rol p0+1
        sta p0
        lda p0+1
        ora #>ROMFONT
        sta p0+1
        bne have
own     and #7
        asl @
        asl @
        asl @
        clc
        adc #<ownfont
        sta p0
        lda #>ownfont
        adc #0
        sta p0+1
have    ldy #7
h1      lda (p0),y
        sta glyph,y
        dey
        bpl h1
        lda ty
        sta t4
        lda #0
        sta part                ; row of the letter
        sta p1
r1      lda tdbl
        sta sgn
r2      lda t4                  ; window for this line
        lsr @
        lsr @
        lsr @
        lsr @
        ora #$80|[V_SPR >> 12]
        ldy #VB_BANK
        sta (VB),y
        lda t4
        and #15
        ora #>WINDOW
        sta p1+1
        ldx part
        lda glyph,x
        sta t3
        ldy tx
        ldx #8
b1      asl t3
        bcc clear
        lda tcol
        sta (p1),y
        lda tdbl
        beq next
        iny
        lda tcol
        sta (p1),y
        bne next
clear   lda tback
        beq c2
        sta (p1),y
c2      lda tdbl
        beq next
        iny
next    iny
        dex
        bne b1
        inc t4
        dec sgn
        bpl r2
        inc part
        lda part
        cmp #8
        bne r1
        lda #8
        ldx tdbl
        beq w1
        asl @
w1      clc
        adc tx
        sta tx
        rts
.endp
ownfont dta $0c,$3c,$60,$3c,$06,$06,$3c,0
        dta $0c,$3c,$66,$66,$66,$66,$3c,0
        dta 0,$60,$68,$70,$e0,$60,$7e,0
        dta $0c,$66,$76,$7e,$7e,$6e,$66,0
        dta $77,$77,$77,$77,$77,$77,$77,0
        dta $70,$70,$70,$70,$70,$70,$77,0
        dta 0,0,0,0,0,0,$77,0
glyph   .ds 8
tx      .ds 1
ty      .ds 1
tcol    .ds 1
tback   .ds 1
tdbl    .ds 1
tptr    .ds 1

; text X (number in the list) in the panel: centred in line ty
.proc centred
        lda msg_l,x
        sta c1+1
        sta c3+1
        lda msg_h,x
        sta c1+2
        sta c3+2
        ldx #0
c1      lda $ffff,x
        cmp #$ff
        beq c2
        inx
        bne c1
c2      txa                     ; 104 - length * 4 (8)
        asl @
        asl @
        ldx tdbl
        beq c4
        asl @
c4      eor #$ff
        sec
        adc #104
        sta tx
        ldx #0
c3      lda $ffff,x
        cmp #$ff
        beq done
        stx tptr
        jsr putch
        ldx tptr
        inx
        bne c3
done    rts
.endp

M_START = 0                     ; (title: in the line of state)
M_FULL  = 1
M_TRAIN = 2
M_HELP  = 3
M_PAUSE = 4
M_GO    = 5
M_AGAIN = 6
M_TIME  = 7
M_KEYS  = 8
M_STEER = 9
M_MARKS = 13
M_ENDLESS = 15
M_LEVEL = 16
M_ENERGY = 18
M_CONTIN = 20
M_KEYS2 = 22
M_ONCE = 23
msg_l   dta l(m0),l(m1),l(m2),l(m3),l(m4),l(m5),l(m6),l(endtext),l(m8),l(m9),l(m10),l(m11),l(m12),l(m13),l(m14),l(m15),l(m16),l(m17),l(m18),l(m19),l(m20),l(m21),l(m22),l(m23)
msg_h   dta h(m0),h(m1),h(m2),h(m3),h(m4),h(m5),h(m6),h(endtext),h(m8),h(m9),h(m10),h(m11),h(m12),h(m13),h(m14),h(m15),h(m16),h(m17),h(m18),h(m19),h(m20),h(m21),h(m22),h(m23)
m0      dta d'FIRE: START',$ff
m16     dta d'POZIOM: ',PL_S,d'REDNI',$ff
m17     dta d'POZIOM: ',PL_L,d'ATWY',$ff
m18     dta d'ENERGIA: TAK',$ff
m19     dta d'ENERGIA: NIE',$ff
m20     dta d'KONTYNUACJA: NIE',$ff
m21     dta d'KONTYNUACJA: TAK',$ff
m22     dta d'FIRE: START   ESC: MENU',$ff
m23     dta d'JESZCZE RAZ',$ff
m1      dta d'PE',PL_L,d'NY LOT',$ff
m2      dta d'TRENING: ETAP '
m2n     dta d'2',$ff
m3      dta $5e,$5f,d' OBR',PL_O,d'T ',$5c,d' ',PL_S,d'RODEK ',$5d,d' BRZEG',$ff
m9      dta d'STEROWANIE: ZWYK',PL_L,d'E',$ff
m10     dta d'ODWR',PL_O,d'CONE: ',$5e,$5f,$ff
m11     dta d'ODWR',PL_O,d'CONE: ',$5c,$5d,$ff
m12     dta d'ODWR',PL_O,d'CONE: ',$5e,$5f,d' ',$5c,$5d,$ff
m13     dta d'ZNACZNIKI: NIE',$ff
m15     dta d'FALE BEZ KO',PL_N,d'CA',$ff
m14     dta d'ZNACZNIKI: TAK',$ff
m4      dta d'PAUZA',$ff
m5      dta d'FIRE: DALEJ   ESC: KONIEC',$ff
m6      dta d'FIRE: DALEJ',$ff
m8      dta $5d,d': OD NOWA   ESC: MENU',$ff
endtext dta d'CZAS 00:00  REKORD 00:00',$ff

; clear the panel and frame it
.proc panel_clear
        jsr wait_blit
        ldx #20
p1_     lda pb1,x
        sta rb,x
        dex
        bpl p1_
        jsr runblock            ; frame
        lda #TXT_BACK
        sta rb+16
        lda #1
        sta rb+6
        lda #49
        sta rb+7
        lda #205
        sta rb+12
        lda #PANEL_H-2
        sta rb+14
        jsr runblock
        lda #0
        sta tback
        sta tdbl
        rts
PANEL_H = 53
pb1     dta 0,0,0,0,0,0, 0,48,V_SPR>>16, 0,1,1, 207,0,PANEL_H, 0,TXT_FRAME,0,0,0,0
.endp

.proc panel_on
        jsr wait_blit           ; (the chain may still read its sprites)
        lda #0
        sta ps_sl+2
        lda #48
        sta ps_sm+2
        lda #24
        sta ps_x+2
        lda #207
        sta ps_w+2
        lda #panel_clear.PANEL_H
        sta ps_h+2
        lda #141
        ldx mode
        cpx #2
        bne p1_
        lda #72
p1_     sta ps_y+2
        rts
.endp
.proc sprites_off               ; logo and panel
        jsr wait_blit
        lda #HIDDEN
        sta ps_y+1
        sta ps_y+2
        ldx #11                 ; the pilot and the bricks
        lda #0
s1      sta ps_w+3,x
        sta ps_h+3,x
        dex
        bpl s1
        ldx #11
        lda #HIDDEN
s2      sta ps_y+3,x
        dex
        bpl s2
        lda #0
        sta ps_w+1
        sta ps_w+2
        sta ps_h+1
        sta ps_h+2
        sta ps_x+1
        sta ps_x+2
        rts
.endp
.proc logo_on
        jsr wait_blit
        lda #0
        sta ps_sl+1
        sta ps_sm+1
        lda #4
        sta ps_x+1
        lda #8
        sta ps_y+1
        lda #247
        sta ps_w+1
        lda #47
        sta ps_h+1
        rts
.endp

.proc panel_title
        jsr panel_clear
        ldy #0
        jsr row
        ldx #M_FULL
        lda practice
        beq t1_
        ldx #M_ENDLESS
        cmp #ENDLESS
        beq t1_
        clc
        adc #$11
        sta m2n
        ldx #M_TRAIN
t1_     jsr centred
        ldy #1
        jsr row
        lda level
        clc
        adc #M_LEVEL
        tax
        jsr centred
        ldy #2
        jsr row
        lda noenergy
        clc
        adc #M_ENERGY
        tax
        jsr centred
        ldy #3
        jsr row
        lda contin
        clc
        adc #M_CONTIN
        tax
        jsr centred
        ldy #4
        jsr row
        lda control
        clc
        adc #M_STEER
        tax
        jsr centred
        ldy #5
        jsr row
        lda marksw
        clc
        adc #M_MARKS
        tax
        jsr centred
        ldx #$5c                ; the hints during the flight show what to press
        ldy #$5d
        lda control
        and #2
        beq t2_
        inx
        dey
t2_     stx hud.sec7+3
        sty hud.sec8+3
        jmp par_bank
; line Y of the menu: its place and colour; the chosen one is gold between two arrows
row     lda rowy,y
        sta ty
        lda #TXT_BLUE
        sta tcol
        cpy menurow
        bne r1_
        lda #TXT_GOLD
        sta tcol
        lda #6
        sta tx
        lda #$5e
        jsr putch
        lda #194
        sta tx
        lda #$5f
        jmp putch
r1_     rts
rowy    dta 51,59,67,75,83,91
.endp
.proc panel_pause
        jsr panel_clear
        lda #55
        sta ty
        lda #TXT_WHITE
        sta tcol
        inc tdbl
        ldx #M_PAUSE
        jsr centred
        dec tdbl
        lda #79
        sta ty
        lda #TXT_BLUE
        sta tcol
        ldx #M_GO
        jsr centred
        jmp par_bank
.endp
.proc panel_end
        jsr record
        tya
        pha
        lda mins
        ldx #5
        jsr two
        lda secs
        ldx #8
        jsr two
        pla
        pha
        tay
        lda record.bests+1,y
        ldx #19
        jsr two
        pla
        tay
        lda record.bests,y
        ldx #22
        jsr two
        jsr panel_clear
        lda #52
        sta ty
        lda #TXT_WHITE
        sta tcol
        inc tdbl
        ldx #M_ONCE
        lda contin
        beq e2
        ldx #M_AGAIN
e2      jsr centred
        dec tdbl
        lda #71
        sta ty
        lda #TXT_GOLD
        sta tcol
        ldx #M_TIME
        jsr centred
        lda #83
        sta ty
        lda #TXT_BLUE
        sta tcol
        ldx #M_KEYS2
        lda contin
        beq e3
        ldx #M_KEYS
e3      jsr centred
        jmp par_bank
two     ldy #$10                ; A as two digits to endtext + X
t1_     cmp #10
        bcc t2_
        sbc #10
        iny
        bne t1_
t2_     ora #$10
        sta endtext+1,x
        tya
        sta endtext,x
        rts
.endp
.proc par_bank
        lda #PARBANK
        jmp setbank
.endp

; ------------------------------------------------------------ line of state
.proc hud_clear
        jsr wait_blit
        ldx #20
h1      lda hb,x
        sta rb,x
        dex
        bpl h1
        jsr runblock
        ldx #31
        lda #0
h2      sta hudnow,x
        sta hudnew,x
        dex
        bpl h2
        rts
hb      dta 0,0,0,0,0,0, 0,>V_HUD,V_HUD>>16, 0,1,1, 255,0,15, 0,1,0,0,0,0
.endp

.proc hud
        lda mode
        bne on
        ldx #31                 ; title: how to start
t1_     lda #0
        cpx #10
        bcc t2_
        cpx #21
        bcs t2_
        lda m0-10,x
t2_     sta hudnew,x
        dex
        bpl t1_
        jmp show
on      lda mins
        ldx #1
        jsr two
        lda #$1a
        sta hudnew+3
        lda secs
        ldx #4
        jsr two
        lda run_v+1             ; km/h = speed / 16 * 1.06
        sta t1
        lda run_v
        ldx #4
s1      lsr t1
        ror @
        dex
        bne s1
        sta t0
        lsr @
        lsr @
        lsr @
        lsr @
        ldx t1
        beq s2
        ora #$10
s2      clc
        adc t0
        sta t0
        bcc s3
        inc t1
s3      lda t0                  ; tens, slowly moving
        ldx #$10
s4      sta t0
        sec
        sbc #100
        tay
        lda t1
        sbc #0
        bcc s5
        sta t1
        tya
        inx
        bne s4
s5      stx hudnew+23
        lda t0
        ldx #24
        jsr two
        ldx #4
s6      lda kmh,x
        sta hudnew+26,x
        dex
        bpl s6
        jsr section
; during the flight one letter a picture (each takes 3000 cycles), elsewhere four; the search goes round
show    ldy #1
        lda mode
        cmp #1
        beq sh1
        ldy #4
sh1     sty tmpx
        lda #32
        sta hudn
d1      lda hudx
        and #31
        tax
        lda hudnew,x
        cmp hudnow,x
        beq d2
        sta hudnow,x
        stx tptr
        pha
        txa
        asl @
        asl @
        asl @
        sta tx
        lda #[>V_HUD]+4
        sta ty
        lda #2
        cpx #7
        bcc col
        cpx #23
        bcs col
        lda #3
col     sta tcol
        lda #1
        sta tback
        lda #0
        sta tdbl
        pla
        jsr putch
        dec hudx
        dec tmpx
        beq out
        bne d3
d2      dec hudx
d3      dec hudn
        bne d1
out     jmp par_bank
kmh     dta d' KM/H'
two     ldy #$10
w1      cmp #10
        bcc w2
        sbc #10
        iny
        bne w1
w2      ora #$10
        sta hudnew+1,x
        tya
        sta hudnew,x
        rts
; what is ahead
section ldx run_idx
        lda #0
        sta okgate
        lda rt_flags,x
        and #8
        bne hole
        lda rt_theme,x
        ldy #0
        cmp #4
        bcc say                 ; stage
        iny
        cmp #4                  ; narrow part
        beq say
        iny
        cmp #6                  ; carousel
        beq say
        iny
        lda rt_slot,x           ; descent, turbo, straight
        cmp #2
        beq say
        iny
        cmp #3
        beq say
        iny
        bne say
hole    jsr goal_angle
        jsr port_now
        jsr gate_fits
        bcc h1
        inc okgate
        ldy #6
        bne say
h1      ldy oslot
        lda gk,y
        ldy #7
        sec
        sbc rk                  ; + : farther out
        beq turn
        bcs out_
        cmp #$fa                ; up to 6 steps: turn
        bcs turn
        bcc say
out_    cmp #6
        bcc turn
        iny
        dta $2c
turn    ldy #9
say     ldx run_idx
        lda rt_flags,x
        and #4+16
        beq say1
        ldy #11
        and #4
        bne say2
        ldy #13
        bne say2
say1    lda rt_theme,x
        cmp #7
        bcc say2
        adc #2                  ; (C = 1) warp 10, roller coaster 12
        tay
say2    lda sec_l,y
        sta p0
        lda sec_h,y
        sta p0+1
        ldy #13
y1      lda (p0),y
        sta hudnew+8,y
        dey
        bpl y1
        lda p0
        cmp #<sec0
        bne y2
        lda p0+1
        cmp #>sec0
        bne y2
        lda stage
        ldx #17
        jsr two
y2      ldx #2                  ; energy
y3      stx t1
        jsr energy_cell
        ldx t1
        cpx #0                  ; (nothing: a hint may stand in the other two)
        beq y7
        cmp #0
        beq y4
y7      sta hudnew+7,x
y4      dex
        bpl y3
        lda practice            ; a stage for training
        beq y5
        cmp #ENDLESS
        beq y6
        lda #$34
        bne y5
y6      lda #0
y5      sta hudnew
        rts
sec_l   dta l(sec0),l(sec1),l(sec2),l(sec3),l(sec4),l(sec5),l(sec6),l(sec7),l(sec8),l(sec9),l(sec10),l(sec11),l(sec12),l(sec13)
sec_h   dta h(sec0),h(sec1),h(sec2),h(sec3),h(sec4),h(sec5),h(sec6),h(sec7),h(sec8),h(sec9),h(sec10),h(sec11),h(sec12),h(sec13)
sec0    dta d'    ETAP      '
sec1    dta d'    GARD',PL_L,d'O    '
sec2    dta d'   KARUZELA   '
sec3    dta d'    ZJAZD     '
sec4    dta d'    TURBO     '
sec5    dta d'    PROSTA    '
sec6    dta d'    GOTOWY    '
sec7    dta d'   ',$5c,d' ',PL_S,d'RODEK   '
sec8    dta d'   ',$5d,d' BRZEG    '
sec12   dta d'    KOLEJKA   '
sec11   dta d'     FALA     '
sec13   dta d'    METEORY   '
sec10   dta d'     WARP     '
sec9    dta d'  ',$5e,d' OBR',PL_O,d'T ',$5f,d'   '
.endp

; a wall that turns: the hole turns until the ship is there
.proc port_now
        ldx run_idx
        ldy rt_gate,x
        lda gturn,y
        beq no
        lda run_left
        sta tk
        lda run_left+1
        sta tk+1
        ldx #69
        lda #0
        jsr mul16
        sec
        lda ang
        sbc tk
        sta ang
        lda ang+1
        sbc tk+1
        sta ang+1
no      rts
.endp

; ------------------------------------------------------------ colours
; palette 1: 0-127 tunnel of a theme (16 colours through 8 kinds of obstacles), 128-255 the rest; palette 2: texts
.proc colours_init
        lda #1
        ldy #VB_PSEL
        sta (VB),y
        lda #128
        ldy #VB_CSEL
        sta (VB),y
        lda #<abscol
        sta p0
        lda #>abscol
        sta p0+1
        ldx #128
        jsr copy
        lda #0                  ; palette 0, colour 0: the border
        ldy #VB_PSEL
        sta (VB),y
        ldy #VB_CSEL
        sta (VB),y
        lda #<hudcol
        sta p0
        lda #>hudcol
        sta p0+1
        ldx #1
        jsr copy
        lda #2
        ldy #VB_PSEL
        sta (VB),y
        lda #1
        ldy #VB_CSEL
        sta (VB),y
        ldx #3
        jsr copy
        lda #$ff
        sta theme
        sta thpos
        sta pulse
        rts
; X colours from p0
copy    ldy #0
        lda (p0),y
        pha
        iny
        lda (p0),y
        pha
        iny
        lda (p0),y
        ldy #VB_CB              ; (blue last: it goes on to the next colour)
        sta t0
        pla
        dey
        sta (VB),y
        pla
        dey
        sta (VB),y
        lda t0
        ldy #VB_CB
        sta (VB),y
        lda p0
        clc
        adc #3
        sta p0
        bcc c1
        inc p0+1
c1      dex
        bne copy
        rts
.endp
hudcol  dta 0,0,4, 0,0,4, 240,248,255, 255,210,74       ; border; 1 background, 2 numbers, 3 what is ahead

; 32 colours a picture towards theme A
.proc theme_step
        ldx run_idx
        lda rt_theme,x
        cmp theme
        beq same
        sta theme
        lda #SFX_WARP           ; a wave begins with the sound of the start
        ldx theme
        cpx #7                  ; (of a warp: its own)
        beq snd
        lda #SFX_BEGIN
snd
        jsr sfx_start
nowarp  lda #0
        sta thpos
same    lda thpos
        cmp #128
        bcs done
        ldy theme               ; [WINDOW+(V_THEMES&$fff)] + theme * 384 + thpos * 3
        lda th_l,y
        sta p0
        lda th_h,y
        sta p0+1
        lda thpos
        ldx #3
m1      clc
        adc p0
        sta p0
        bcc m2
        inc p0+1
m2      lda thpos
        dex
        bne m1
        ldy #VB_PSEL
        lda #1
        sta (VB),y
        lda thpos
        ldy #VB_CSEL
        sta (VB),y
        clc
        adc #16
        sta thpos
        lda #V_THEMES >> 12
        jsr setbank
        ldx #16
        jsr colours_init.copy
        jmp par_bank
done    jsr light
        jsr markcol
        ldx #0                  ; outline of the ship: white before a gate, green when it fits
        ldy run_idx
        lda rt_flags,y
        and #8
        beq d1
        ldx #3
        lda okgate
        beq d1
        ldx #6
d1      cpx outline
        beq d2
        stx outline
        txa
        clc
        adc #<outcol
        sta p0
        lda #>outcol
        adc #0
        sta p0+1
        ldy #VB_PSEL
        lda #1
        sta (VB),y
        lda #C_OUTLINE
        ldy #VB_CSEL
        sta (VB),y
        ldx #1
        jmp colours_init.copy
d2      rts
; colour of the marks: fire of the explosion, gold, white
markcol ldx mkcol
        cpx mkold
        beq d2
        stx mkold
        txa
        clc
        adc #<marktab
        sta p0
        lda #>marktab
        adc #0
        sta p0+1
        ldy #VB_PSEL
        lda #1
        sta (VB),y
        lda #$80
        ldy #VB_CSEL
        sta (VB),y
        ldx #1
        jmp colours_init.copy
mkold   dta 0
marktab dta 255,98,52, 255,200,60, 255,255,255
; a pulse of light runs along the lines, from the far end to the ship
light   lda flashq              ; a wall of a wave: all lines flash for two pictures
        beq li0
        dec flashq
        cmp #2
        jeq li9
        ldy theme
        bcc lf1
        lda fl,y
        sta p0
        lda #>[WINDOW+(V_FLASH&$fff)]
        sta p0+1
        bne lf2
lf1     lda th_l,y
        adc #C_RIM*3            ; (C = 0)
        sta p0
        lda th_h,y
        adc #0
        sta p0+1
lf2     lda #255
        sta pulse
        lda #C_RIM
        ldx #5
        bne li6
li0     lda ticks
        lsr @
        lsr @
        and #15
        eor #15                 ; 15 .. 0: only 4 .. 0 are lines
        cmp #5
        bcc li1
        lda #255
li1     cmp pulse
        beq li9
        ldx pulse
        sta pulse
        txa
        bmi li2                 ; the last one gets its colour back
        clc
        adc #C_RIM
        ldy theme
        sta t4
        asl t4
        adc t4                  ; * 3
        clc
        adc th_l,y
        sta p0
        lda th_h,y
        adc #0
        sta p0+1
        lda t4
        lsr @
        jsr li5
li2     lda pulse
        bmi li9
        ldy theme
        asl @
        adc pulse
        adc fl,y
        sta p0
        lda #>[WINDOW+(V_FLASH&$fff)]
        sta p0+1
        lda pulse
        adc #C_RIM
li5     ldx #1
li6     stx lin
        pha
        ldy #VB_PSEL
        lda #1
        sta (VB),y
        pla
        ldy #VB_CSEL
        sta (VB),y
        lda #V_THEMES >> 12
        jsr setbank
        ldx lin
        jsr colours_init.copy
        jmp par_bank
li9     rts
lin     dta 1
fl      :10 dta l([V_FLASH+#*15])
outcol  dta 7,9,30, 255,255,255, 80,255,110
th_l    dta l([WINDOW+(V_THEMES&$fff)]),l([WINDOW+(V_THEMES&$fff)]+384),l([WINDOW+(V_THEMES&$fff)]+768),l([WINDOW+(V_THEMES&$fff)]+1152),l([WINDOW+(V_THEMES&$fff)]+1536),l([WINDOW+(V_THEMES&$fff)]+1920),l([WINDOW+(V_THEMES&$fff)]+2304),l([WINDOW+(V_THEMES&$fff)]+2688),l([WINDOW+(V_THEMES&$fff)]+3072),l([WINDOW+(V_THEMES&$fff)]+3456)
th_h    dta h([WINDOW+(V_THEMES&$fff)]),h([WINDOW+(V_THEMES&$fff)]+384),h([WINDOW+(V_THEMES&$fff)]+768),h([WINDOW+(V_THEMES&$fff)]+1152),h([WINDOW+(V_THEMES&$fff)]+1536),h([WINDOW+(V_THEMES&$fff)]+1920),h([WINDOW+(V_THEMES&$fff)]+2304),h([WINDOW+(V_THEMES&$fff)]+2688),h([WINDOW+(V_THEMES&$fff)]+3072),h([WINDOW+(V_THEMES&$fff)]+3456)
.endp

; ------------------------------------------------------------ input
; joy: 1 up 2 down 4 left 8 right; fire; keynow = key (255 none)
.proc input
        lda fire
        sta fireold
        lda keynow
        sta keyold
        lda joy
        sta joyold
        lda PORTA
        eor #$ff
        and #15
        sta joy
        lda TRIG0
        and #1
        eor #1
        sta fire
        ldx #255
        lda SKSTAT
        and #4
        bne none
        lda KBCODE
        and #$3f
        tax
none    stx keynow
        txa
        ldy #keys_end-keys-1
k1      cmp keys,y
        beq k2
        dey
        bpl k1
        rts
k2      lda joy
        ora keyjoy,y
        sta joy
        cpy #8
        bcc k3
        lda #1
        sta fire
k3      rts
keys    dta $0e,$0f,$06,$07,$2e,$3e,$3f,$3a,$21,$0c     ; arrows, W S A D, space, return
keys_end
keyjoy  dta 1,2,4,8,1,2,4,8,0,0
.endp
joy     .ds 1
joyold  .ds 1
stage   .ds 1
gates   .ds 1
; C=1: fire is new
.proc newfire
        lda fire
        beq no
        lda fireold
        bne no
        sec
        rts
no      clc
        rts
.endp
; C=1: key A is new
.proc newkey
        cmp keynow
        bne no
        cmp keyold
        beq no
        sec
        rts
no      clc
        rts
.endp
