; Texts, menu, line of state, colours, interrupts, joystick and keys.

PL_S = $41                      ; letters that the system does not have
PL_O = $42
PL_L = $43
PL_N = $44
E_FULL = $45                    ; energy: two parts, one, none
E_HALF = $46
E_NONE = $47


; text X in the middle of the line p0 (32 letters, emptied before)
.proc centred
        lda msg_l,x
        sta p1
        lda msg_h,x
        sta p1+1
        ldy #31
        lda #0
c0      sta (p0),y
        dey
        bpl c0
        iny
c1      lda (p1),y
        cmp #$ff
        beq c2
        iny
        bne c1
c2      tya
        lsr @
        eor #$ff
        sec
        adc #16                 ; 16 - length / 2
        clc
        adc p0
        sta p0
        ldy #0
c3      lda (p1),y
        cmp #$ff
        beq done
        sta (p0),y
        iny
        bne c3
done    rts
.endp
; text X in line A below the picture (0, 1; title: 0 - 5)
.proc message
        asl @
        asl @
        asl @
        asl @
        asl @
        adc #<textb
        sta p0
        lda #>textb
        sta p0+1
        jmp centred
.endp

M_NONE  = 0
M_FULL  = 1
M_TRAIN = 2
M_PAUSE = 3
M_GO    = 4
M_TIME  = 5
M_KEYS  = 6
M_ENDLESS = 7
M_START = 8
M_STEER = 9
M_LEVEL = 13
M_ENERGY = 15
M_CONTIN = 17
M_AGAIN = 19
msg_l   dta l(m0),l(m1),l(m2),l(m4),l(m5),l(endtext),l(m8),l(m15),l(m3),l(m9),l(m10),l(m11),l(m12),l(m13),l(m14),l(m16),l(m17),l(m20),l(m21),l(m22)
msg_h   dta h(m0),h(m1),h(m2),h(m4),h(m5),h(endtext),h(m8),h(m15),h(m3),h(m9),h(m10),h(m11),h(m12),h(m13),h(m14),h(m16),h(m17),h(m20),h(m21),h(m22)
m0      dta $ff
m1      dta $5e,d'  PE',PL_L,d'NY LOT  ',$5f,$ff
m2      dta $5e,d'  TRENING: ETAP '
m2n     dta d'2  ',$5f,$ff
m3      dta d'FIRE: START',$ff
m9      dta d'STEROWANIE: ZWYK',PL_L,d'E',$ff
m10     dta d'ODWR',PL_O,d'CONE: ',$5e,$5f,$ff
m11     dta d'ODWR',PL_O,d'CONE: ',$5c,$5d,$ff
m12     dta d'ODWR',PL_O,d'CONE: ',$5e,$5f,d' ',$5c,$5d,$ff
m15     dta $5e,d'  FALE BEZ KO',PL_N,d'CA  ',$5f,$ff
m4      dta d'PAUZA',$ff
m5      dta d'FIRE: DALEJ   ESC: KONIEC',$ff
m8      dta d'FIRE: DALEJ ',$5d,d': OD NOWA ESC: MENU',$ff
m13     dta d'POZIOM: ',PL_S,d'REDNI',$ff
m14     dta d'POZIOM: ',PL_L,d'ATWY',$ff
m16     dta d'ENERGIA: TAK',$ff
m17     dta d'ENERGIA: NIE',$ff
m20     dta d'KONTYNUACJA: NIE',$ff
m21     dta d'KONTYNUACJA: TAK',$ff
m22     dta d'FIRE: JESZCZE RAZ   ESC: MENU',$ff
endtext dta d'CZAS 00:00  REKORD 00:00',$ff

.proc no_text
        lda #0
        ldx #M_NONE
        jsr message
        lda #1
        ldx #M_NONE
        jmp message
.endp

; menu: the chosen line is inverse
.proc panel_title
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
t1_     lda #0
        jsr message
        lda level
        clc
        adc #M_LEVEL
        tax
        lda #1
        jsr message
        lda noenergy
        clc
        adc #M_ENERGY
        tax
        lda #2
        jsr message
        lda contin
        clc
        adc #M_CONTIN
        tax
        lda #3
        jsr message
        lda control
        clc
        adc #M_STEER
        tax
        lda #4
        jsr message
        lda #5
        ldx #M_START
        jsr message
        lda menurow
        asl @
        asl @
        asl @
        asl @
        asl @
        tax
        ldy #31
t2_     lda textb,x
        ora #$80
        sta textb,x
        inx
        dey
        bpl t2_
        rts
.endp
.proc panel_pause
        lda #0
        ldx #M_PAUSE
        jsr message
        lda #1
        ldx #M_GO
        jmp message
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
        lda #0
        ldx #M_TIME
        jsr message
        ldx #M_AGAIN
        lda contin
        beq e2
        ldx #M_KEYS
e2      lda #1
        jmp message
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

; ------------------------------------------------------------ line of state: time, what comes, speed
.proc hud
        lda mins
        ldx #1
        jsr two
        lda #$1a
        sta textt+3
        ldx #2                  ; energy
s0      stx t1
        jsr energy_cell
        ldx t1
        sta textt+7,x
        dex
        bpl s0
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
s3      lda t0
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
s5      stx textt+22
        lda t0
        ldx #23
        jsr two
        ldx #4
s6      lda kmh,x
        sta textt+25,x
        dex
        bpl s6
        ldx run_idx             ; what is ahead
        ldy #0
        lda rt_flags,x
        and #16
        bne say
        ldy #1
        lda rt_flags,x
        and #4
        bne say
        ldy #2
        lda rt_theme,x
        cmp #7
        beq say
        ldy #3
        bcs say
        ldy #4
say     lda sec_l,y
        sta p0
        lda sec_h,y
        sta p0+1
        ldy #8
y1      lda (p0),y
        sta textt+11,y
        dey
        bpl y1
        rts
kmh     dta d' KM/H'
two     ldy #$10
w1      cmp #10
        bcc w2
        sbc #10
        iny
        bne w1
w2      ora #$10
        sta textt+1,x
        tya
        sta textt,x
        rts
sec_l   dta l(sec0),l(sec1),l(sec2),l(sec3),l(sec4)
sec_h   dta h(sec0),h(sec1),h(sec2),h(sec3),h(sec4)
sec0    dta d' METEORY '
sec1    dta d'  FALA   '
sec2    dta d'  WARP   '
sec3    dta d' KOLEJKA '
sec4    dta d'  TUNEL  '
.endp

; ------------------------------------------------------------ colours
.proc theme_step
        ldx run_idx
        lda rt_theme,x
        cmp theme
        beq same
        sta theme
        ldx #SFX_WARP
        cmp #7
        beq snd
        ldx #SFX_BEGIN
snd     txa
        jsr sfx_start
        lda #4
        sta flashq
same    ldx theme
        lda th_edge,x
        ldy mode
        cpy #3
        bne t1_
        lda #$1e                ; fire
        ldy boomt
        cpy #8
        bcc t1_
        lda #$28
t1_     ldy ntsc
        jsr tint
        sta edgec
        lda th_glass,x
        jsr tint
        sta glassc
        lda th_line,x
        ldy flashq              ; a wall of a wave: the lines flash for two pictures
        beq t2_
        dec flashq
        lda th_flash,x
t2_     jsr tint
        sta glow
        rts
tint    ldy ntsc                ; NTSC: the next hue
        beq ti_
        cmp #$10
        bcc ti_
        clc
        adc #$10
        bcc ti_
        ora #$10
ti_     rts
.endp

; ------------------------------------------------------------ display lists and interrupts
.proc display_init
        ldx #0
        jsr one
        ldx #1
        jsr one
        ldx #2
one     lda #0
        sta p0
        lda dl_h,x
        sta p0+1
        lda clear.low,x
        sta t0
        ldy #0
i1      lda head,y
        sta (p0),y
        iny
        cpy #headend-head
        bne i1
        lda #$40
        sta t1
i2      lda #$4d                ; 96 rows, every one with its address
        ldx t1
        cpx #$9f
        bne i3
        lda #$cd                ; after the last one: the colours of the text
i3      jsr put
        lda t0
        jsr put
        lda t1
        jsr put
        inc t1
        lda t1
        cmp #$a0
        bne i2
        ldx #0
i4      lda tail,x
        jsr put
        inx
        cpx #tailend-tail
        bne i4
        lda p0+1
        and #$fe
        pha
        lda #0
        jsr put
        pla
        jmp put
put     sta (p0),y
        iny
        bne pu1
        inc p0+1
pu1     rts
head    dta $70,$70,$c2,a(textt),$10
headend
tail    dta $10,$42,a(textb),$02,$41
tailend
.endp

; title: picture from its bank, three lines of text
.proc title_list
        ldy #0
t1_     lda thead,y
        sta TDL,y
        iny
        cpy #5
        bne t1_
        ldx #TITLE_LINES-1
t2_     lda #$0e
        cpx #TITLE_LINES-102    ; (here the picture crosses 4 KB)
        bne t3_
        lda #$4e
        sta TDL,y
        iny
        lda #$00
        sta TDL,y
        iny
        lda #$b0
t3_     sta TDL,y
        iny
        dex
        bne t2_
t4_     lda ttail,x
        sta TDL,y
        iny
        inx
        cpx #ttend-ttail
        bne t4_
        rts
thead   dta $70,$70,$4e,a($a010)
ttail   dta $20,$42,a(textb),$10,$02,$10,$02,$10,$02,$10,$02,$10,$02,$41,a(TDL)
ttend
.endp
TDL     = $1200
dl_h    dta >DL0,>DL1,>DL2

; everything stands ready: only 40 cycles until the colours have to be there
.proc nmi
        bit NMIST
        bmi dli
        pha
        txa
        pha
        tya
        pha
        cld
        jsr vbi
        pla
        tay
        pla
        tax
        pla
        rti
dli     pha
        lda dlin
        bne below
        inc dlin
        lda glow
        sta WSYNC
        sta COLPF0
        lda edgec
        sta COLPF1
        lda glassc
        sta COLPF2
        pla
        rti
below   lda #$0c
        sta WSYNC
        sta COLPF1
        lda #0
        sta COLPF2
        pla
        rti
dlin    dta 0
.endp

.proc vbi
        lda #0
        sta nmi.dlin
        sta COLPF2
        lda #$0c
        sta COLPF1
        ldx mode
        beq title
        lda flip
        beq no
        sec
        sbc #1
        sta shown
        lda #0
        sta flip
no      lda #0
        sta DLISTL
        ldx shown
        lda dl_h,x
        sta DLISTH
        lda #3
        sta GRACTL
        lda #$39                ; narrow picture, players, one line each
        bne v1
title   lda #<TDL
        sta DLISTL
        lda #>TDL
        sta DLISTH
        ldx #0                  ; no players
        stx GRACTL
        txa
        ldy #4
v0      sta $d00d,y
        dey
        bpl v0
        lda #$22
v1      ldx blank
        beq v2
        dec blank
        lda #0
v2      sta DMACTL
        lda ntsc                ; 50 ticks a second on both
        beq pal
        inc nacc
        lda nacc
        cmp #6
        bne pal
        lda #0
        sta nacc
        beq n2
pal     inc clock50
n2      inc frames
        jmp sound_frame
shown   dta 0
blank   dta 0
frames  dta 0
.endp
irq     rti

ti_c0   = $a010+40*TITLE_LINES
ti_c1   = ti_c0+TITLE_LINES
ti_c2   = ti_c1+TITLE_LINES

; the colours of the title, line by line; then back with time for the menu
.proc title_kernel
k0      lda VCOUNT
        cmp #11
        bne k0
k1      lda VCOUNT              ; picture from line 24
        cmp #12
        bne k1
        ldx #0
k2      lda ti_c0,x
        ldy ti_c1,x
        sta WSYNC
        sta COLPF0
        sty COLPF1
        lda ti_c2,x
        sta COLPF2
        inx
        cpx #TITLE_LINES
        bne k2
        lda #$0c
        sta WSYNC
        sta COLPF1
        lda #0
        sta COLPF2
        lda #$21                ; the menu is narrow
        sta DMACTL
        rts
.endp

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
