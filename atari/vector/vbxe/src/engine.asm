; The vector engine, 6502 side.  It writes small parameter arrays (p?_... in the window); the blitter does the rest.

        .macro setmul           ; a of the next products
        sta ma
        sta mb
        eor #$ff
        sta mc
        sta md
        .endm
        .macro mulhi            ; high byte of a * Y
        sec
        lda (ma),y
        sbc (mc),y
        lda (mb),y
        sbc (md),y
        .endm

.proc engine_init               ; tables in video memory: slopes, discs, ramp
        lda #>sq1l
        sta ma+1
        lda #>sq1h
        sta mb+1
        lda #>sq2l
        sta mc+1
        lda #>sq2h
        sta md+1
; page f of V_TM: (f * i + 128) / 256 for i < 128, then f * i
        lda #0
        sta t4                  ; f
slopes  lda t4
        lsr @
        lsr @
        lsr @
        lsr @
        ora #V_TM >> 12
        jsr setbank
        lda t4
        and #15
        ora #>WINDOW
        sta p0+1
        sta p1+1
        lda #0
        sta p0
        sta t0                  ; k * i
        lda #$80
        sta p1
        sta t1                  ; f * i + 128
        ldx #0
        ldy #0
s1      txa
        sta (p0),y
        lda t0
        sta (p1),y
        clc
        adc t4
        sta t0
        lda t1
        clc
        adc t4
        sta t1
        bcc s2
        inx
s2      iny
        bpl s1
        inc t4
        bne slopes
; the ramp
        lda #V_RAMP >> 12
        jsr setbank
        ldx #0
r1      txa
        sta WINDOW+(V_RAMP&$fff),x
        inx
        bne r1
; page r of V_DX: -half width of the lines of a disc, of V_DY: their y; 200 lines at most; the last one repeats
        lda #V_DX >> 12         ; radius 0: a point
        jsr setbank
        lda #$ff
        jsr page0
        lda #V_DY >> 12
        jsr setbank
        lda #0
        jsr page0
        lda #1
        sta rad
discs   jsr disc
        inc rad
        lda rad
        cmp #163
        bne discs
        lda #PARBANK
        jmp setbank

page0   ldx #0
pg1     sta WINDOW,x
        inx
        bne pg1
        rts

; Widths of one quarter from the middle line outwards to texbuf-like buffer discw, then both halves.
disc    lda #0                  ; e = h*h + y*(y+1) - r*r, starts with h = r, y = 0
        sta t0
        sta t1
        ldy #0                  ; y
        lda rad
        sta t2                  ; h
d1      lda t1                  ; while e > 0: h--, e -= 2h+1
        bmi d2
        ora t0
        beq d2
        dec t2
        lda t2
        asl @
        sta t3
        lda #0
        rol @
        sta t4
        sec                     ; (the 1 of 2h+1: borrow)
        lda t0
        sbc t3
        sta t0
        lda t1
        sbc t4
        sta t1
        lda t0
        bne d1a
        dec t1
d1a     dec t0
        jmp d1
d2      lda t2
        bne d2a
        lda #1
d2a     cmp #127
        bcc d3
        lda #127
d3      eor #$ff
        clc
        adc #1
        sta discw,y             ; -h
        iny                     ; e += 2y
        cpy rad
        beq d4
        cpy #100
        beq d4
        tya
        asl @
        sta t3
        lda #0
        rol @
        sta t4
        clc
        lda t0
        adc t3
        sta t0
        lda t1
        adc t4
        sta t1
        jmp d1
d4      sty t0                  ; lines of a half
        ldx #V_DX >> 16
        jsr page
        ldx #0                  ; upper half: outermost first
        ldy t0
d5      dey
        lda discw,y
        stx t1
        sty t2
        ldy t1
        sta (p0),y
        ldy t2
        inx
        cpy #0
        bne d5
        stx t1                  ; lower half
        ldx #0
        ldy t1
d6      lda discw,x
        sta (p0),y
        iny
        inx
        cpx t0
        bne d6
        lda #0                  ; the 4 bytes before the next page: lines above the disc of that page
        ldy #252
d6a     sta (p0),y
        iny
        bne d6a
        ldy t0
        tya
        asl @
        tay
        cpy #200
        bcs d8
        lda #$ff                ; below it: the last line again, as a point
d7      sta (p0),y
        iny
        cpy #200
        bne d7
d8      ldx #V_DY >> 16
        jsr page
        lda #0
        sec
        sbc t0
        ldy #0
        ldx t0
        dex
        stx t1
d9      sta (p0),y
        cmp t1
        beq d10
        clc
        adc #1
d10     iny
        cpy #200
        bne d9
        rts
page    txa                     ; page rad of 64 KB bank X
        asl @
        asl @
        asl @
        asl @
        sta t3
        lda rad
        lsr @
        lsr @
        lsr @
        lsr @
        ora t3
        jsr setbank
        lda rad
        and #15
        ora #>WINDOW
        sta p0+1
        lda #0
        sta p0
        rts
.endp
discw   = $0700                 ; (only now)

.proc setbank                   ; keeps X
        ora #$80
        ldy #VB_BANK
        sta (VB),y
        rts
.endp


; Chains wait in a queue (at most 3); 'poll', called from all long calculations, starts the next one as soon as the
; blitter is free.  After the last one the picture is ready to be shown.
; queue chain X: 0 tunnel and lines, 3 explosion, 6 rest
.proc start_chain
        ldy qlen
        txa
        sta queue,y
        inc qlen
.endp                           ; (on into poll)
.proc poll                      ; changes A, X, Y
        lda qlen
        beq no
        ldy #VB_BLIT
        lda (VB),y
        bne no
        ldx queue
        lda queue+1
        sta queue
        lda queue+2
        sta queue+1
        lda queue+3
        sta queue+2
        lda queue+4
        sta queue+3
        dec qlen
        lda chains,x
        ldy #VB_BL0
        sta (VB),y
        iny
        lda chains+1,x
        sta (VB),y
        iny
        lda chains+2,x
        sta (VB),y
        iny
        lda #1
        sta (VB),y
        cpx #6
        bne no
        sta flip                ; (the interrupt waits for the blitter)
no      rts
.endp
.proc wait_blit                 ; until everything is drawn
        jsr poll
        lda qlen
        bne wait_blit
        ldy #VB_BLIT
        lda (VB),y
        bne wait_blit
        rts
.endp
chains  dta l(CHAIN_A),h(CHAIN_A),b(CHAIN_A>>16)
        dta l(CHAIN_C),h(CHAIN_C),b(CHAIN_C>>16)
        dta l(CHAIN_B2),h(CHAIN_B2),b(CHAIN_B2>>16)
        dta l(CHAIN_W),h(CHAIN_W),b(CHAIN_W>>16)
        dta l(CHAIN_B1),h(CHAIN_B1),b(CHAIN_B1>>16)

; xr,yr = centre + rad (already in setmul) at angle ang
.proc polar
        lda ang+1
        sta t0
        lda ang
        asl @
        rol t0
        asl @
        rol t0
        ldy t0                  ; 1/1024 turns in the quarter
        lda costab,y
        sta t1
        lda sintab,y
        tay
        mulhi
        sta t0                  ; rad * sin
        ldy t1
        mulhi                   ; rad * cos
        bit ang+1
        bmi upper
        bvs q1
        clc                     ; 0-90: left and down
        adc ceny
        sta yr
        sec
        lda cenx
        sbc t0
        sta xr
        rts
q1      sta t1                  ; 90-180: left and up
        sec
        lda cenx
        sbc t1
        sta xr
        sec
        lda ceny
        sbc t0
        sta yr
        rts
upper   bvs q3
        sta t1                  ; 180-270: right and up
        clc
        lda cenx
        adc t0
        sta xr
        sec
        lda ceny
        sbc t1
        sta yr
        rts
q3      clc                     ; 270-360: right and down
        adc cenx
        sta xr
        clc
        lda ceny
        adc t0
        sta yr
        rts
.endp

; slk.slf = X / Y (X = width without sign, Y = height 1..255); sgn < 0: negative
.macro m_slope
        txa
        setmul
        tya
        tax
        ldy rcp_l,x
        mulhi
        sta slf
        ldy rcp_h,x
        sec
        lda (ma),y
        sbc (mc),y
        sta slk
        lda (mb),y
        sbc (md),y
        tax
        lda slk
        clc
        adc slf
        sta slf
        bcc s1
        inx
s1      stx slk
.endm
; ------------------------------------------------------------ polygons

; X = batch: 0 the next obstacle, 1 and 2 those behind it
.proc batch_begin
        stx batch
        lda bt_e,x
        sta ecount
        lda bt_eend,x
        sta eend
        lda bt_p,x
        sta pcount
        lda bt_pend,x
        sta pend
        lda bt_r_l,x
        sta rowp
        lda bt_r_h,x
        sta rowp+1
        lda bt_rend_l,x
        sta rowend
        lda bt_rend_h,x
        sta rowend+1
        rts
.endp

; edges and polygons that the last picture had and this one has not: one harmless byte
.proc batch_end
        ldy batch
        ldx ecount
        txa
        pha
e2      txa
        cmp elast,y
        bcs e3
        lda #0
        sta pe_dl,x
        sta pe_h,x
        lda #$fc
        sta pe_dm,x
        inx
        bne e2
e3      pla
        sta elast,y
        ldx pcount
        txa
        pha
p1_     txa
        cmp plast,y
        bcs p2_
        lda #0
        sta pp_dl,x
        sta pp_h,x
        lda #$fc
        sta pp_dm,x
        inx
        bne p1_
p2_     pla
        sta plast,y
        rts
.endp

; A filled convex polygon: nv corners vx, vy, clockwise on the screen; pcol = colour bits.
.proc polygon
        ldx nv
        lda vx-1,x              ; close it
        sta xa
        lda vy-1,x
        sta ya
        sta ytop
        sta t4                  ; lowest
        dex
m1      lda vy-1,x
        cmp ytop
        bcs m2
        sta ytop
m2      cmp t4
        bcc m3
        sta t4
m3      dex
        bne m1
        sec
        lda t4
        sbc ytop
        beq nope
        sta t4                  ; lines
        clc                     ; room for them, the polygon and its edges?
        adc rowp
        tax
        lda rowp+1
        adc #0
        cpx rowend
        tay
        sbc rowend+1
        bcs nope
        lda ecount
        clc
        adc nv
        cmp eend
        beq fits
        bcs nope
fits    lda pcount
        cmp pend
        bcc room
nope    rts
room    txa                     ; rows after this polygon
        pha
        tya
        pha
        ldx pcount
        lda ytop
        sta pp_y,x
        lda pcol
        sta pp_c,x
        lda rowp
        sta pp_dl,x
        lda rowp+1
        sta pp_dm,x
        ldy t4
        dey
        tya
        sta pp_h,x
        inc pcount
        ldx ring                ; wires along its sides?  Not for light parts and not for the third obstacle
        lda pcol
        and #COL_D
        beq w0
        ldx #2
w0      lda wirecol,x
        sta wcol
        lda #0
        sta t3
e1      ldx t3
        lda vx,x
        sta xb
        lda vy,x
        sta yb
        cpx wskip
        bne e2
        lda wcol                ; (the side between two halves)
        pha
        lda #0
        sta wcol
        jsr edge
        pla
        sta wcol
        jmp e3
e2      jsr edge
e3      lda xb
        sta xa
        lda yb
        sta ya
        inc t3
        lda t3
        cmp nv
        bne e1
        pla
        sta rowp+1
        pla
        sta rowp
none    rts

flat    lda wcol
        beq none
        lda pcol
        pha
        lda wcol
        sta pcol
        jsr wire
        pla
        sta pcol
        rts

; from xa,ya to xb,yb.  Down: a right side, up: a left side.
edge    sec
        lda yb
        sbc ya
        beq flat
        bcc left
        sta t2
        lda ya
        sta t1
        ldy #4                  ; the right edges lie 4 pages on
        ldx xa
        inx
        inx                     ; the blitter needs right > left: 1 for that, 1 for rounding
        stx t0
        sec
        lda xb
        sbc xa
        jmp side
left    eor #$ff
        adc #1
        sta t2
        lda yb
        sta t1
        ldy #0
        lda xb
        sta t0
        sec
        lda xa
        sbc xb
side    ror sgn                 ; C=0: negative -> bit 7 = 0
        bit sgn
        bmi pos
        eor #$ff
        clc
        adc #1
pos     tax
        sty t4
        ldy t2
        m_slope
        ldy ecount
        bit sgn
        bmi put
        sec
        lda #0
        sbc slf
        sta pe_f,y
        lda #0
        sbc slk
        jmp put2
put     lda slf
        sta pe_f,y
        lda slk
put2    sta pe_k,y
        lda t0
        sta pe_x,y
        ldx t2
        dex
        txa
        sta pe_h,y
        sec
        lda t1
        sbc ytop
        clc
        adc rowp
        sta pe_dl,y
        lda rowp+1
        adc t4                  ; (no carry from 4)
        sta pe_dm,y
        inc ecount
        lda wcol
        bne along
        rts
; the wire along it, with the slope that is known already (see m_line)
along   clc
        lda wrow
        adc t2
        sta xr
        lda wrow+1
        adc #0
        cmp #$f8+LINE_PAGES
        bcs al9
        sta yr
        ldx wcount
        cpx #MAXLINES
        bcs al9
        lda pe_f,y
        sta pw_f,x
        lda pe_k,y
        sta pw_k,x
        lda slk
        sta pw_w,x
        lda t4
        beq al1
        dec t0                  ; (a right side is 2 farther)
        dec t0
al1     lda t0
        bit sgn
        bmi al2
        sec
        sbc slk
al2     sta pw_x,x
        lda t1
        sta pw_y,x
        lda wrow
        sta pw_dl,x
        lda wrow+1
        sta pw_dm,x
        lda pe_h,y
        sta pw_h,x
        lda wcol
        sta pw_c,x
        lda xr
        sta wrow
        lda yr
        sta wrow+1
        inc wcount
al9     rts
wirecol dta 15,13,0
.endp

; ------------------------------------------------------------ lines

; The same lines are drawn twice a picture with their own parameters: pl (tunnel, spokes, speed lines), pw (wires of obstacles).
.macro m_begin
        lda #0
        sta :2
        sta :3
        lda #$f8
        sta :3+1
        rts
.endm
.macro m_end
        ldx :2
        txa
        pha
l1      cpx :4
        bcs l2
        lda #0
        sta :1_dl,x
        sta :1_h,x
        lda #$fc
        sta :1_dm,x
        inx
        bne l1
l2      pla
        sta :4
        sec                     ; rows that are used * 21 + place of the control byte
        lda :3+1
        sbc #$f8
        sta t1
        lda :3
        asl @
        rol t1
        asl @
        rol t1                  ; 4
        sta t0
        ldx t1
        clc
        adc :3                  ; + 1
        sta t2
        txa
        adc :3+1
        sbc #$f8-1              ; (C = 0: less $f8)
        sta t3
        asl t0
        rol t1
        asl t0
        rol t1                  ; + 16
        clc
        lda t0
        adc t2
        sta t2
        lda t1
        adc t3
        sta t3
        clc
        lda t2
        adc #<(B1_ROWS+20)
        sta :1_e
        lda t3
        adc #>(B1_ROWS+20)
        sta :1_e+1
        rts
.endm
; xa,ya - xb,yb in colour pcol; changes X, Y, t0-t2
.macro m_line
        lda :2
        cmp #MAXLINES
        bcs out
        sec
        lda yb
        sbc ya
        bcs down
        eor #$ff
        adc #1
        sta t2                  ; height
        lda yb
        sta t1
        lda xb
        sta t0
        sec
        lda xa
        sbc xb
        jmp go
out     rts
down    bne d1
        lda #1
d1      sta t2
        lda ya
        sta t1
        lda xa
        sta t0
        sec
        lda xb
        sbc xa
go      ror sgn
        bit sgn
        bmi pos
        eor #$ff
        clc
        adc #1
pos     tax
        clc                     ; room?
        lda :3
        adc t2
        sta xr
        lda :3+1
        adc #0
        cmp #$f8+LINE_PAGES
        bcs out
        sta yr
        ldy t2
        m_slope
        ldx :2
        lda slk                 ; width - 1
        sta :1_w,x
        bit sgn
        bmi p1_
        sec
        lda #0
        sbc slf
        sta :1_f,x
        lda #0
        sbc slk
        sta :1_k,x
        sec
        lda t0
        sbc slk
        jmp p2_
p1_     sta :1_k,x
        lda slf
        sta :1_f,x
        lda t0
p2_     sta :1_x,x
        lda t1
        sta :1_y,x
        lda :3
        sta :1_dl,x
        lda :3+1
        sta :1_dm,x
        ldy t2
        dey
        tya
        sta :1_h,x
        lda pcol
        sta :1_c,x
        lda xr
        sta :3
        lda yr
        sta :3+1
        inc :2
        rts
.endm
.proc lines_begin
        m_begin pl,lcount,lrow,llast
.endp
.proc lines_end
        m_end pl,lcount,lrow,llast
.endp
.proc line
        m_line pl,lcount,lrow,llast
.endp
.proc wires_begin
        m_begin pw,wcount,wrow,wlast
.endp
.proc wires_end
        m_end pw,wcount,wrow,wlast
.endp
.proc wire
        m_line pw,wcount,wrow,wlast
.endp
; The same wire again, opposite the point cenx,ceny: it has the same slope.  Directly after wire.
.proc twin
        ldx wcount
        beq out
        cpx #MAXLINES
        bcs out
        clc
        lda wrow
        adc t2
        sta xr
        lda wrow+1
        adc #0
        cmp #$f8+LINE_PAGES
        bcs out
        sta yr
        lda pw_f-1,x
        sta pw_f,x
        lda pw_k-1,x
        sta pw_k,x
        lda pw_w-1,x
        sta pw_w,x
        lda pw_h-1,x
        sta pw_h,x
        lda pw_c-1,x
        sta pw_c,x
        lda cenx                ; its upper end is opposite the lower end
        asl @
        sec
        sbc xa
        sec
        sbc xb
        clc
        adc pw_x-1,x
        sta pw_x,x
        lda ceny
        asl @
        sec
        sbc ya
        sec
        sbc yb
        clc
        adc pw_y-1,x
        sta pw_y,x
        lda wrow
        sta pw_dl,x
        lda wrow+1
        sta pw_dm,x
        lda xr
        sta wrow
        lda yr
        sta wrow+1
        inc wcount
out     rts
.endp

; A (signed) * Y / 256, signed
.proc smul
        cmp #$80
        bcs neg
        setmul
        mulhi
        rts
neg     eor #$ff
        adc #0                  ; (C = 1)
        setmul
        mulhi
        eor #$ff
        clc
        adc #1
        rts
.endp

; tk (16 bit) = tk * X (low), A (high) -> tk, low 16 bits
.proc mul16
        sta t1
        txa
        setmul
        ldy tk
        sec
        lda (ma),y
        sbc (mc),y
        sta t2
        lda (mb),y
        sbc (md),y
        sta t3
        ldy tk+1
        sec
        lda (ma),y
        sbc (mc),y
        clc
        adc t3
        sta t3
        lda t1
        setmul
        ldy tk
        sec
        lda (ma),y
        sbc (mc),y
        clc
        adc t3
        sta tk+1
        lda t2
        sta tk
        rts
.endp

; ------------------------------------------------------------ pictures

.proc display_init
        lda #PARBANK
        jsr setbank
        ldx #xdl_end-xdl-1
c       lda xdl,x
        sta WINDOW+$800,x
        sta WINDOW+$820,x
        dex
        bpl c
        lda #1                  ; the second list shows the second picture
        sta WINDOW+$820+xdl_bank-xdl
        lda #<V_XDL
        ldy #VB_XDL0
        sta (VB),y
        iny
        lda #>V_XDL
        sta (VB),y
        iny
        lda #^V_XDL
        sta (VB),y
        ldy #VB_VCTL
        lda #5                  ; on, colour 0 is not transparent
        sta (VB),y
        lda #0
        sta flip
        lda #1
        sta buffer
        rts
xdl     dta $24,$00,11                                          ; 12 empty lines
        dta $62,$08,15, l(V_HUD),h(V_HUD),b(V_HUD>>16), 0,1, $20,$ff     ; 256 wide, palette 2
        dta $62,$88,199, 0,0
xdl_bank dta 0, 0,1, $10,$ff                                    ; palette 1
xdl_end
.endp

.proc vbi
        cld
        lda flip
        beq no
        ldy #VB_BLIT            ; wait until it is drawn
        lda (VB),y
        bne no
        ldx buffer              ; the picture just drawn
        lda xlist,x
        ldy #VB_XDL0
        sta (VB),y
        txa
        eor #1
        sta buffer
        lda #0
        sta flip
no      lda ntsc                ; 50 ticks a second on both
        beq pal
        inc nacc
        lda nacc
        cmp #6
        bne pal
        lda #0
        sta nacc
        beq n2
pal     inc clock50
n2      jsr sound_frame
        jmp XITVBV
xlist   dta l(V_XDL),l(V_XDL+$20)
.endp
