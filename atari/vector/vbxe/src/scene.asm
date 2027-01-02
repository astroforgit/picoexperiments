; What is on a picture: tunnel, spokes, obstacles, ship -> parameters of the engine.

MIDX = 128
MIDY = 100
HIDDEN = 248                    ; a line that is never shown

; A (signed) * X (signed) / 128
.proc smul2
        cpx #$80
        bcc pos
        sta t0
        txa
        eor #$ff
        clc
        adc #1
        tax
        sec
        lda #0
        sbc t0
pos     sta t0
        txa
        asl @
        tay
        bcc ok
        ldy #255                ; (-128)
ok      lda t0
        jmp smul
.endp

; centre and radius of the tunnel at depth zidx (4 units)
.proc centre
        ldx zidx
        lda zidx+1
        bne far
        lda zrad,x
        sta rad
        lda zbend,x
        jmp c1
far     lda zrad+256,x
        sta rad
        lda zbend+256,x
c1      sta t4
        tay
        lda wild
        bne cw
        lda bendx
        beq x0
        jsr smul
x0      clc
        adc #MIDX
        sta cenx
        ldy t4
        lda bendy
        beq y0
        jsr smul
y0      clc
        adc #MIDY
        sta ceny
        rts
cw      tya                     ; carousel: the farther, the more the bend is ahead in time
        lsr @
        lsr @
        lsr @
        sta t3
        clc
        adc tw1+1
        tax
        lda sin8,x
        ldy #100
        jsr smul
        sta t2
        lda t3
        asl @
        adc t3
        adc tw2+1
        tax
        lda sin8,x
        ldy #23
        jsr smul
        clc
        adc t2
        ldy wild
        jsr smul
        clc
        adc bendx
        ldy t4
        jsr smul
        clc
        adc #MIDX
        sta cenx
        lda t3
        lsr @
        clc
        adc t3
        adc tw3+1
        tax
        lda sin8,x
        ldy #90
        jsr smul
        ldy wild
        jsr smul
        clc
        adc bendy
        ldy t4
        jsr smul
        clc
        adc #MIDY
        sta ceny
        rts
.endp

; ------------------------------------------------------------ tunnel
.proc tunnel
        lda #0
        sta ring
rings   jsr poll
        lda ring
        bne behind
        lda run_dist+1          ; ring 0 is beside or behind the ship
        lsr @
        lsr @
        tax
        lda zneg,x
        sta rad
        lda #MIDX
        sta cenx
        lda #MIDY
        sta ceny
        jmp have
behind  lda run_dist+1          ; depth = ring * 256 - way, less 1
        eor #$ff
        sta zidx
        lda ring
        sec
        sbc #1
        lsr @
        ror zidx
        lsr @
        ror zidx
        sta zidx+1
        jsr centre
have    ldx ring                ; outline: between two discs
        lda rad
        cpx #4
        bcs thin
        adc #1                  ; near ones with light around them
thin
        sta pa_r,x
        cmp #100
        bcc r1
        lda #100
r1      sta t0                  ; lines above the middle
        ldy ring
        lda pa_r,x
        sec
        sbc rimw,y
        sta pa_q,x
        cmp #100
        bcc r2
        lda #100
r2      sec                     ; the inner disc starts so many lines later
        sbc t0
        sta pa_l,x
        bcs r3                  ; (negative: from the page before)
        dec pa_q,x
r3      lda cenx
        clc
        adc #1
        sta pa_x,x
        lda ceny
        sta pa_y,x
        lda rimcol,y
        sta pa_c,x
        lda rimcol2,y
        sta pa_d,x
        lda spokes,y            ; do the spokes have a corner here?
        bmi nospoke
        jsr corners
nospoke inc ring
        lda ring
        cmp #NRINGS
        jne rings
        jmp space
rimw    dta 4,3,3,3,1,1,1,1,1
rimcol  dta 0,0,64,128,192,192,192,224,224
rimcol2 dta 32,32,96,160,192,192,192,224,224
spokes  dta 0,16,32,$ff,48,$ff,$ff,$ff,64

; twelve points of a ring at ringx/ringy + A: three angles, turned by quarters
corners sta part
        lda worlda
        sta ang
        lda worlda+1
        sta ang+1
        lda rad
        setmul
        lda #3
        sta stepa
c1      lda ring
        beq near
        jsr polar
        jsr four
c2      clc                     ; 30 degrees
        lda ang
        adc #<5461
        sta ang
        lda ang+1
        adc #>5461
        sta ang+1
        inc part
        dec stepa
        bne c1
        rts
near    lda #0                  ; ring 0: only to the edge of the picture, for two and two
        jsr cut
        jsr polar
        ldx part
        jsr put
        jsr back
        sta tmpx
        lda part
        clc
        adc #6
        tax
        jsr put2
        lda ang+1
        clc
        adc #$40
        sta ang+1
        jsr cut
        jsr polar
        lda part
        clc
        adc #3
        tax
        jsr put
        jsr back
        lda part
        clc
        adc #9
        tax
        jsr put2
        lda ang+1
        sec
        sbc #$40
        sta ang+1
        jmp c2
cut     lda ang+1               ; quarter index -> rclip; in odd quarters mirrored
        sta t0
        lda ang
        asl @
        rol t0
        asl @
        rol t0
        lda t0
        bit ang+1
        bvc cut1
        eor #$ff
cut1    tay
        lda rclip,y
        cmp rad
        bcc cut2
        lda rad
cut2    setmul
        rts
back    sec                     ; the point opposite
        lda #2*MIDX-256
        sbc xr
        sta xb
        sec
        lda #2*MIDY
        sbc yr
        sta yb
        rts
put     lda xr
        sta ringx,x
        lda yr
        sta ringy,x
        rts
put2    lda xb
        sta ringx,x
        lda yb
        sta ringy,x
        rts
four    ldx part                ; (dx, dy), (-dy, dx), (-dx, -dy), (dy, -dx)
        lda xr
        sta ringx,x
        sec
        sbc cenx
        sta t0
        lda yr
        sta ringy,x
        sec
        sbc ceny
        sta t1
        clc
        adc cenx
        sta ringx+9,x
        sec
        lda cenx
        sbc t1
        sta ringx+3,x
        sec
        lda cenx
        sbc t0
        sta ringx+6,x
        clc
        lda ceny
        adc t0
        sta ringy+3,x
        sec
        lda ceny
        sbc t1
        sta ringy+6,x
        sec
        lda ceny
        sbc t0
        sta ringy+9,x
        rts
.endp

; stars and a galaxy around the far end of the tunnel (cenx, ceny); they turn with it
.proc space
        lda cenx                ; half the way from the middle to there
        clc
        adc #MIDX
        ror @
        sta pt_x
        cmp #MIDX-26
        bcs s1
        lda #MIDX-26
s1      cmp #MIDX+26
        bcc s2
        lda #MIDX+26
s2      sec
        sbc #64                 ; (the picture: 128 x 76)
        sta cenx
        lda ceny
        clc
        adc #MIDY
        ror @
        sta pt_y
        cmp #MIDY-18
        bcs s3
        lda #MIDY-18
s3      cmp #MIDY+18
        bcc s4
        lda #MIDY+18
s4      sec
        sbc #38
        sta ceny
        ldx theme               ; which one, and where
        cpx #10
        bcc s5
        ldx #0
s5      lda worlda
        sta ang
        lda skyang
        clc
        adc gdir,x
        sta ang+1
        lda gpic,x
        pha
        lda #30
        setmul
        jsr polar
        pla
        tay
        lda xr
        sta pg_x
        sta pg_x+1
        lda yr
        sta pg_y
        clc
        adc #38
        sta pg_y+1
        ldx #0
s6      lda skyl,y
        sta pg_sl,x
        lda skym,y
        sta pg_sm,x
        lda skyh,y
        sta pg_sh,x
        iny
        inx
        cpx #2
        bne s6
; the turn: cosine and sine without signs, and the signs of the four products
        lda skyang
        sta t0
        lda worlda
        asl @
        rol t0
        asl @
        rol t0
        ldy t0
        lda costab,y
        ldx sintab,y
        bit skyang
        bvc s7                  ; odd quarters: the other way round
        txa
        ldx costab,y
s7      sta turnc
        stx turns
        lda skyang
        rol @
        rol @
        rol @
        and #3
        tay
        lda cneg,y
        sta pt_g                ; x = X cos - Y sin
        sta pt_g+3              ; y = X sin + Y cos
        lda sneg,y
        sta pt_g+2
        eor #$ff
        sta pt_g+1
; the layers: three come closer, each a third of a cycle behind the other; the last one stays
        lda run_dist+2
        sta t0
        lda run_dist+1
        lsr t0
        ror @
        lsr t0
        ror @
        lsr t0
        ror @
        sta t2
        ldx #NLAYERS-2
s8      ldy t2
        lda #0
        cpy #216
        rol @
        sta pt_w,x
        tya
        lsr @
        lsr @
        lsr @
        lsr @
        lsr @
        tay
        lda starcol,y
        sta pt_col,x
        ldy t2
        lda starz,y
        setmul
        ldy turnc
        mulhi
        sta pt_c,x
        ldy turns
        mulhi
        sta pt_s,x
        lda t2
        clc
        adc #85
        sta t2
        dex
        bpl s8
        lda turnc
        sta pt_c+NLAYERS-1
        lda turns
        sta pt_s+NLAYERS-1
        lda #0
        sta pt_w+NLAYERS-1
        lda #C_SKY+2
        sta pt_col+NLAYERS-1
        rts
gdir    dta 150,40,128,200,100,128,20,128,60,128           ; by theme
gpic    dta 4,0,2,0,2,4,0,2,4,0
cneg    dta 0,255,255,0
sneg    dta 0,0,255,255
starcol dta C_SKY+1,C_SKY+1,C_SKY+2,C_SKY+2,C_SKY+2,C_SKY+3,C_SKY+3,C_SKY+3
skyl    sky_l
skym    sky_m
skyh    sky_h
.endp

.proc spokelines
        jsr lines_begin
        ldx #0
l1      stx tmpx
        txa
        lsr @
        lsr @
        lsr @
        lsr @
        tay
        lda spokecol,y
        sta pcol
; (the same as line, but faster; that one only where its check for room is needed)
        lda lrow+1
        cmp #$f8+LINE_PAGES-1
        bcc fast
        lda ringx,x
        sta xa
        lda ringy,x
        sta ya
        lda ringx+16,x
        sta xb
        lda ringy+16,x
        sta yb
        jsr line
        jmp next
fast    ldy lcount
        sec
        lda ringy+16,x
        sbc ringy,x
        bcs down
        eor #$ff
        adc #1
        sta t2                  ; height
        lda ringy+16,x
        sta pl_y,y
        lda ringx+16,x
        sta t0
        sec
        lda ringx,x
        sbc t0
        jmp side
down    bne d1
        lda #1
d1      sta t2
        lda ringy,x
        sta pl_y,y
        lda ringx,x
        sta t0
        sec
        lda ringx+16,x
        sbc t0
side    bcs right
        eor #$ff
        adc #1
        tax
        ldy t2
        m_slope
        ldy lcount
        txa
        sta pl_w,y              ; width - 1
        sec
        lda #0
        sbc slf
        sta pl_f,y
        lda #0
        sbc slk
        sta pl_k,y
        sec
        lda t0
        sbc slk
        jmp both
right   tax
        ldy t2
        m_slope
        ldy lcount
        txa
        sta pl_w,y
        sta pl_k,y
        lda slf
        sta pl_f,y
        lda t0
both    sta pl_x,y
        lda lrow
        sta pl_dl,y
        clc
        adc t2
        sta lrow
        lda lrow+1
        sta pl_dm,y
        adc #0
        sta lrow+1
        lda t2
        sbc #0                  ; (C = 0: less 1)
        sta pl_h,y
        lda pcol
        sta pl_c,y
        inc lcount
next    ldx tmpx
        txa
        lsr @
        bcs l2
        jsr poll
        ldx tmpx
        cpx #48                 ; far away every second one is enough
        bcc l2
        inx
l2      inx
        txa
        and #15
        cmp #12
        jcc l1
        txa
        clc
        adc #4
        tax
        cpx #64
        jne l1
        jsr streaks
        jmp lines_end
.endp

spokecol dta C_RIM+1,C_RIM+2,C_RIM+3,C_RIM+4

; white lines that rush past: four, six in a dive, eight in a warp
.proc streaks
        ldx theme
        cpx #7
        bne sn
        lda #7
        bne s0
sn
        lda boost
        cmp #24
        lda #5
        bcs s0
        lda #3
s0
        sta part
s1      ldx part
        lda run_dist+1          ; way * 2 + part of its own
        asl @
        sta t0
        lda run_dist+2
        rol @
        sta t1
        clc
        lda t0
        adc sway,x
        eor #$ff
        sta zidx
        lda t1
        adc #0
        and #1
        eor #1
        lsr @
        ror zidx
        lsr @
        ror zidx
        sta zidx+1
        lda worlda
        sta ang
        lda worlda+1
        clc
        adc sturn,x
        sta ang+1
        jsr centre
        lda rad
        setmul
        jsr polar
        lda xr
        pha
        lda yr
        pha
        lda zidx
        clc
        adc #20
        sta zidx
        jsr centre
        lda rad
        setmul
        jsr polar
        lda xr
        sta xb
        lda yr
        sta yb
        pla
        sta ya
        pla
        sta xa
        lda #C_WHITE
        sta pcol
        jsr line
        dec part
        bpl s1
        rts
sway    dta 0,90,180,40,130,220,65,155
sturn   dta 10,53,95,138,181,223,74,202
.endp

; ------------------------------------------------------------ obstacles

; the next three obstacles
.proc obstacles
        lda #0
        sta mkon
        ldx #NDISCS-1           ; nothing yet
        lda #HIDDEN
o1      sta pd_y,x
        pha
        lda #0
        sta pd_r,x
        pla
        dex
        bpl o1
        ldx run_idx
        stx oidx
        lda run_rem+1
        sta oz
        lda run_rem+2
        sta oz+1
        lda run_left
        sta oticks
        lda run_left+1
        sta oticks+1
        lda run_turn
        sta oturn
        lda run_turn+1
        sta oturn+1
        lda #0
        sta ring
o2      ldx ring
        jsr batch_begin
        lda mode                ; (after a crash the near one stays)
        lda oz+1
        cmp #8
        bcs skip                ; too far
        ldx oidx
        lda rt_flags,x
        sta oflags
draw    jsr obstacle
skip    jsr batch_end
        inc ring
        lda ring
        cmp #3
        beq done
        lda oturn               ; the one after it
        sta stt
        lda oturn+1
        sta stt+1
        ldx oidx
        jsr next_idx
        lda stt
        sta oturn
        lda stt+1
        sta oturn+1
o3      stx oidx
        clc
        lda oz
        adc rt_len_l,x
        sta oz
        lda oz+1
        adc rt_len_h,x
        sta oz+1
        clc
        lda oticks
        adc rt_ticks,x
        sta oticks
        bcc o2
        inc oticks+1
        jmp o2
done    rts
.endp

; obstacle oidx at depth oz, oticks before it is reached, as batch 'ring'
.proc obstacle
        lda oz+1
        sta zidx+1
        lda oz
        lsr zidx+1
        ror @
        lsr zidx+1
        ror @
        sta zidx
        jsr centre
        ldx oidx
        lda rt_kind,x
        sta okind
        tay
        lda k_style,y
        cmp #S_NONE             ; meteors: nothing but what 'bricks' draws
        bne some
        rts
some    sta ostyle
        lda k_count,y
        sta ocount
        clc                     ; middle = goal + angle
        lda rt_goal_l,x
        adc oturn
        sta base
        lda rt_goal_h,x
        adc oturn+1
        sta base+1
        clc
        lda base
        adc angle
        sta base
        lda base+1
        adc angle+1
        sta base+1
        lda ring
        bne nomark
        jsr markgoal
nomark  ldy okind
        lda ostyle
        cmp #S_GATE
        jeq gate
        lda k_half_l,y
        sta half
        lda k_half_h,y
        sta half+1
        lda k_rate_l,y          ; turning: rate * ticks, backwards
        ora k_rate_h,y
        beq still
        lda oticks
        sta tk
        lda oticks+1
        sta tk+1
        ldx k_rate_l,y
        lda k_rate_h,y
        jsr mul16
        ldy okind
        lda k_sign,y
        and oflags
        bmi plus                ; sign -1: offset = + rate * ticks
minus   sec
        lda base
        sbc tk
        sta base
        lda base+1
        sbc tk+1
        sta base+1
        jmp still
plus    clc
        lda base
        adc tk
        sta base
        lda base+1
        adc tk+1
        sta base+1
still   lda okind
        cmp #3
        beq swing
        cmp #4
        beq iris
        cmp #9
        beq pulse
        cmp #6
        beq split
        jmp parts
; swing: +- (.52 + .045 level) * sin(2.35 t)
swing   ldx #<490
        lda #>490
        jsr wave
        ldx oidx
        ldy rt_lv,x
        ldx swamp,y
        jsr ampl
        lda oflags
        bpl sw1                 ; time is negative: sign 1 -> subtract
        jsr addtk
        jmp parts
sw1     jsr subtk
        jmp parts
; iris: half = .515 + .165 cos(4.4 t)
iris    ldx #<918
        lda #>918
        jsr wave_c
        ldx #7
        jsr ampl
        clc
        lda #<5372
        adc tk
        sta half
        lda #>5372
        adc tk+1
        sta half+1
        jmp parts
; pulse: half = .33 + .105 cos(5 t)
pulse   ldx #<1043
        lda #>1043
        jsr wave_c
        ldx #4
        jsr ampl
        clc
        lda #<3442
        adc tk
        sta half
        lda #>3442
        adc tk+1
        sta half+1
        jmp parts
; split: two and two blades at +- (.77 + .22 sin(3 t))
split   ldx #<626
        lda #>626
        jsr wave
        ldx #9
        jsr ampl
        sec
        lda #<8032
        sbc tk
        sta gatea
        lda #>8032
        sbc tk+1
        sta gatea+1
        clc
        lda base
        adc gatea
        sta base
        lda base+1
        adc gatea+1
        sta base+1
        jsr bodies
        asl gatea
        rol gatea+1
        sec
        lda base
        sbc gatea
        sta base
        lda base+1
        sbc gatea+1
        sta base+1
        jsr bodies
        jmp finish
parts   jsr bodies
        ldx ring
        bne finish
        lda ostyle
        cmp #S_TOOTH
        bne finish
        jsr lights
; what the style needs in discs
finish  ldx ring
        lda ostyle
        cmp #S_TOOTH
        bcs f9
        cmp #S_WALL
        beq fwall
        ldy bodydisc,x          ; blades: the hub
        lda #41
        jmp disc_mid
f9      rts
fwall   lda okind
        cmp #K_CLAW
        bcc fopen
        ldy bodydisc,x          ; walls of the waves: closed, with a light core
        lda #HUB
        jsr disc_mid
        lda ring
        bne f9
        ldy #D_NEAR+1
        lda #HUB/6
        jsr disc_mid
        lda #HUB
        jsr eight
        lda #15
        jmp loop_
fopen   cpx #0
        bne fw1
        ldy #D_NEAR+1           ; light inner edge
        lda #164
        jsr disc_mid
        ldx #0
fw1     ldy holedisc,x
        lda #143
        jmp disc_mid

; disc Y, radius A/256 of the tunnel, in the middle
disc_mid
        pha
        lda cenx
        sta xr
        lda ceny
        sta yr
        pla
disc_at sty t4                  ; ... around xr,yr
        tay
        lda rad
        setmul
        mulhi
        cmp #1
        adc #0                  ; at least 1
        bne d1
        lda #1
d1      ldy t4
        sta pd_r,y
        lda xr
        clc
        adc #1
        sta pd_x,y
        lda yr
        sta pd_y,y
        cpy #D_FAR1             ; the far body has an edge of its own: everything but 2 lines inside
        bne d3_
        sta pd_y+1,y
        lda pd_x,y
        sta pd_x+1,y
        lda pd_r,y
        sec
        sbc #2
        bcs d2_
        lda #0
d2_     sta pd_r+1,y
d3_     rts
bodydisc dta D_NEAR,D_FAR1,D_FAR2
holedisc dta D_NEAR+2,D_FAR1+2,D_FAR2+1
bodycol  dta COL_O,COL_F,COL_F
swamp    dta 21,23,25,27,28,30

; tk = sine (-127..127) of ticks * rate (X, A)
wave    jsr phase
        ldx tk+1
        lda sin8,x
        sta tk
        rts
wave_c  jsr phase
        lda tk+1
        clc
        adc #64
        tax
        lda sin8,x
        sta tk
        rts
phase   sta t1
        lda oticks
        sta tk
        lda oticks+1
        sta tk+1
        lda t1
        jmp mul16
; tk = sine * X * 2: 16 bit signed (X = amplitude / 256)
ampl    lda tk
        sta sgn
        bpl a1
        eor #$ff
        clc
        adc #1
a1      setmul
        txa
        asl @
        tay
        sec
        lda (ma),y
        sbc (mc),y
        sta tk
        lda (mb),y
        sbc (md),y
        sta tk+1
        bit sgn
        bpl a2
        sec
        lda #0
        sbc tk
        sta tk
        lda #0
        sbc tk+1
        sta tk+1
a2      rts
addtk   clc
        lda base
        adc tk
        sta base
        lda base+1
        adc tk+1
        sta base+1
        rts
subtk   sec
        lda base
        sbc tk
        sta base
        lda base+1
        sbc tk+1
        sta base+1
        rts

; ocount parts around the circle, the first half a step from base
bodies  ldx ring
        lda bodycol,x
        sta pcol
        jsr around
b1      jsr body
        jsr nextpart
        bne b1
        rts
lights  lda #COL_O|COL_D
        sta pcol
        jsr around
l1      ldx #0
        stx nv
        lda p0                  ; tooth: one light face
        sta ang
        lda p0+1
        sta ang+1
        lda #90
        jsr vert
        jsr left_
        lda #184
        jsr vert
        lda p0
        sta ang
        lda p0+1
        sta ang+1
        lda #154
        jsr vert
        jsr polygon
        jsr nextpart
        bne l1
        rts
around  ldy ocount
        sty part
        lda sp_h,y
        lsr @
        sta stepa+1
        lda sp_l,y
        ror @
        sta stepa
        cpy #1                  ; one part is opposite: half of a whole turn
        bne ar1
        lda #$80
        sta stepa+1
ar1     clc                     ; p0 = middle of the part
        lda base
        adc stepa
        sta p0
        lda base+1
        adc stepa+1
        sta p0+1
        rts
nextpart
        ldy ocount
        clc
        lda p0
        adc sp_l,y
        sta p0
        lda p0+1
        adc sp_h,y
        sta p0+1
        dec part
        rts
sp_l    dta 0,0,<32768,<21845,<16384,<13107
sp_h    dta 0,0,>32768,>21845,>16384,>13107

; ang = left (first) or right edge of the part
left_   sec
        lda p0
        sbc half
        sta ang
        lda p0+1
        sbc half+1
        sta ang+1
        rts
right_  clc
        lda p0
        adc half
        sta ang
        lda p0+1
        adc half+1
        sta ang+1
        rts

; corner at ang, radius A/256 of the tunnel
vert    tay
        lda rad
        setmul
        mulhi
        setmul
vert2   jsr polar               ; (radius still set)
        ldx nv
        lda xr
        sta vx,x
        lda yr
        sta vy,x
        inc nv
        rts

body    lda #0
        sta nv
        lda ostyle
        beq blade
        cmp #S_WALL
        jeq wedge
; tooth
        lda p0
        sta ang
        lda p0+1
        sta ang+1
        lda #90
        jsr vert
        ldx ring
        cpx #2
        beq t2_
        jsr left_
        lda #184
        jsr vert
t2_     jsr left_
        lda #255
        jsr vert
        ldx ring
        bne t3_
        lda p0
        sta ang
        lda p0+1
        sta ang+1
        jsr vert2
t3_     jsr right_
        jsr vert2
        ldx ring
        cpx #2
        beq t4_
        lda #184
        jsr vert
t4_     jmp polygon
; Small (far away) a triangle is enough: faster, and rounding cannot turn it inside out.
SMALL = 44
blade   lda rad
        cmp #SMALL
        bcs blarge
        jsr left_
        lda #255
        jsr vert
        jsr right_
        jsr vert2
        jmp tocentre
blarge  jsr left_
        lda #36
        jsr vert
        lda #255
        jsr vert
        ldx ring
        bne bl1
        lda p0
        sta ang
        lda p0+1
        sta ang+1
        jsr vert2
bl1     jsr right_
        jsr vert2
        lda #36
        jsr vert
        jmp polygon

; the last corner is the centre
tocentre
        ldx nv
        lda cenx
        sta vx,x
        lda ceny
        sta vy,x
        inc nv
        jmp polygon

; a wall is a slice from the middle; the hole is cut later.  Wider than half a turn: two slices.
wedge   lda half+1
        cmp #$40
        bcc slice
        lda p0
        pha
        lda p0+1
        pha
        lda half
        pha
        lda half+1
        pha
        lsr half+1
        ror half
        sec
        lda p0
        sbc half
        sta p0
        lda p0+1
        sbc half+1
        sta p0+1
        lda #0
        sta wskip
        jsr slice
        clc
        lda p0
        adc half
        sta p0
        lda p0+1
        adc half+1
        sta p0+1
        clc
        lda p0
        adc half
        sta p0
        lda p0+1
        adc half+1
        sta p0+1
        lda #0
        sta nv
        lda #1
        sta wskip
        jsr slice
        lda #255
        sta wskip
        pla
        sta half+1
        pla
        sta half
        pla
        sta p0+1
        pla
        sta p0
        rts
slice   lda cenx
        sta vx
        lda ceny
        sta vy
        lda #1
        sta nv
        jsr long
        ldx ring                ; number of chords from the width
        beq s1
        ldy chordset-1,x
        tya
        tax
s1      lda half+1
        cmp #$0c
        bcc s2
        inx
        cmp #$19
        bcc s2
        inx
        cmp #$2c
        bcc s2
        inx
s2      lda chords,x
        sta t3
        sta tmpy
        lda half                ; step = 2 * half / chords
        sta tk
        lda half+1
        sta tk+1
        lda t3
        cmp #6
        beq s6
s3      lsr @                   ; 2: half, 4: half / 2, 8: half / 4
        cmp #1
        beq s4
        lsr tk+1
        ror tk
        jmp s3
s6      ldx #85                 ; 6: a third
        lda half+1
        setmul
        ldy #85
        sec
        lda (ma),y
        sbc (mc),y
        sta tk
        lda (mb),y
        sbc (md),y
        sta tk+1
s4      jsr left_
        lda #255
        jsr vert
        dec tmpy
s5      clc
        lda ang
        adc tk
        sta ang
        lda ang+1
        adc tk+1
        sta ang+1
        jsr vert2
        dec tmpy
        bne s5
        jsr right_
        jsr vert2
        jsr long
        jmp polygon
; A long wall is solid from the wall before (just passed) to this one: seen from inside, the same slice as far as the ship.
; So its outer corners are those of a slice at the ship; the second call puts the values back.
long    lda ring
        bne lg9
        lda oflags
        and #32
        beq lg9
        ldx #2
lg1     lda cenx,x
        ldy atship,x
        sta atship,x
        tya
        sta cenx,x
        dex
        bpl lg1
lg9     rts
atship  dta MIDX,MIDY,RADIUS0
chords  dta 2,4,6,8, 2,2,4,6, 2,2,2,4     ; the next obstacle, the second, the third
chordset dta 4,8

; ------------------------------------------------------------ gate: a plate with a hole
gate    jsr gateport
        ldx oslot
        lda gweb,x
        beq plate
        lda ring
        bne web_
        lda base                ; a web: the field that is nearest to the ship
        sta ang
        lda base+1
        clc
        adc #$20
        and #$3f
        sec
        sbc #$20
        sta ang+1
        jsr markat
web_    jmp web
plate   lda ring
        bne plate2
        sta mky                 ; the lowest hole gets the marks
plate2  ldx ring
        ldy bodydisc,x
        lda #255
        jsr disc_mid
        lda ring
        bne g0
        jsr rim
g0      ldx ring
        lda holedisc,x
        sta part                ; next disc
        ldx oslot
        lda gcount,x
        sta ocount
g1      jsr poll
        ldx oslot               ; place of the hole
        ldy gdepth,x
        lda rad
        setmul
        mulhi
        setmul
        lda base
        sta ang
        lda base+1
        sta ang+1
        jsr polar
        ldx oslot
        lda gsize,x
        ldy part
        inc part
        jsr disc_at
        lda ring
        jne g3
        lda yr
        cmp mky
        bcc g1a
        sta mky
        lda xr
        sta mkx
        ldx oslot
        ldy gsize,x
        lda rad
        setmul
        mulhi
        ldy #154                ; .6
        setmul
        mulhi
        jsr markd
g1a     ldx oslot               ; light around it: a disc for one hole, polygons for more
        lda gsize,x
        clc
        adc #10
        ldy gcount,x
        dey
        bne g2
        ldy #D_NEAR+1
        jmp disc_at
g2      jsr octagon
g3      ldx oslot               ; the next one
        clc
        lda base
        adc gstep_l,x
        sta base
        lda base+1
        adc gstep_h,x
        sta base+1
        dec ocount
        jne g1
        rts
; a web: four threads from the middle to the wall, two rounds of cross threads (far away: a ring)
web     ldx ring
        lda bodycol,x
        sta pcol
        clc                     ; the first hole is in the middle of a field
        lda base+1
        adc #$20
        sta base+1
        lda #4
        sta ocount
wb1     jsr poll
        lda #0
        sta nv
        lda rad                 ; far away they are thicker, or they would vanish
        cmp #SMALL
        lda #>WEBHALF
        bcs wb0
        lda #>[WEBHALF*3]
wb0     sta half+1
        sec
        lda base
        sbc #<WEBHALF
        sta ang
        lda base+1
        sbc half+1
        sta ang+1
        lda #255
        jsr vert
        clc
        lda base
        adc #<WEBHALF
        sta ang
        lda base+1
        adc half+1
        sta ang+1
        jsr vert2
        lda rad
        cmp #SMALL
        bcs wb0a
        jsr tocentre
        jmp wb0b
wb0a    lda base
        sta ang
        lda base+1
        clc
        adc #$40
        sta ang+1
        lda #8
        jsr vert
        lda ang+1
        eor #$80
        sta ang+1
        jsr vert2
        jsr polygon
wb0b    jsr wbnext
        jne wb1
        ldx ring
        bne wbhoop
        lda rad
        cmp #SMALL
        bcs wb2
wbhoop
        lda #84
        ldy bodydisc,x
        jsr disc_mid
        ldx ring
        lda #72
        ldy holedisc,x
        jmp disc_mid
wb2     lda #97
        jsr wbround
        lda #54
wbround sta amp
        lda #4
        sta ocount
wb3     jsr poll
        lda #0
        sta nv
        lda base
        sta ang
        lda base+1
        sta ang+1
        lda amp
        jsr vert
        clc
        lda ang+1
        adc #$40
        sta ang+1
        jsr vert2
        sec
        lda amp
        sbc #12
        jsr vert
        lda base+1
        sta ang+1
        jsr vert2
        jsr polygon
        jsr wbnext
        bne wb3
        rts
wbnext  clc
        lda base+1
        adc #$40
        sta base+1
        dec ocount
        rts
WEBHALF = 313                   ; half a thread at the wall: .03 / 2 pi * 65536

; the marks at the goal: base, .82 of the radius
markgoal
        lda base
        sta ang
        lda base+1
        sta ang+1
markat  ldy #210
        lda rad
        setmul
        mulhi
        setmul
        jsr polar
        lda xr
        sta mkx
        lda yr
        sta mky
        lda #1
        sta mkon
        ldy #42
        lda rad
        setmul
        mulhi
markd   cmp #3
        bcs md1
        lda #3
md1     sta mkd
        rts
; around xr,yr, A/256 of the tunnel
octagon jsr eight
        lda #COL_O|COL_D
        sta pcol
        jmp polygon
eight   tay
        lda rad
        setmul
        mulhi
        setmul
        ldy #98
        mulhi
        sta t0
        ldy #237
        mulhi
        sta t1
        ldx #7
oc1     lda ocx,x
        ldy xr
        jsr ocadd
        sta vx,x
        lda ocy,x
        ldy yr
        jsr ocadd
        sta vy,x
        dex
        bpl oc1
        lda #8
        sta nv
        rts
; a wire in colour A around the corners vx, vy; the second half of them lies opposite the first half
loop_   sta pcol
        ldx nv
        txa
        lsr @
        sta nv
        lda vx-1,x
        sta xa
        lda vy-1,x
        sta ya
        ldx #0
lo1     stx nx
        lda vx,x
        sta xb
        lda vy,x
        sta yb
        jsr wire
        jsr twin
        ldx nx
        lda vx,x
        sta xa
        lda vy,x
        sta ya
        inx
        cpx nv
        bne lo1
        rts
; the plate: twelve corners around it, which turn with the tunnel, and three wires across it
rim     lda angle
        sta ang
        lda angle+1
        sta ang+1
        lda rad
        setmul
        inc ring                ; (0 would be the ring at the ship)
        lda #80
        sta part
        lda #3
        sta stepa
        jsr tunnel.c1
        dec ring
        lda #15
        sta pcol
        ldx #5
ri1     stx nx
        lda ringx+80,x
        sta xa
        lda ringy+80,x
        sta ya
        lda ringx+81,x
        sta xb
        lda ringy+81,x
        sta yb
        jsr wire
        jsr twin
        dec nx
        ldx nx
        bpl ri1
        lda #13
        sta pcol
        ldx #4
ri2     stx nx
        lda ringx+80,x
        sta xa
        lda ringy+80,x
        sta ya
        lda ringx+86,x
        sta xb
        lda ringy+86,x
        sta yb
        jsr wire
        ldx nx
        dex
        dex
        bpl ri2
        rts
; Y + part A: 0 t0, 1 t1, $80 -t0, $81 -t1
ocadd   sty t2
        asl @
        bcs oc3
        beq oc2
        lda t1
        dta $2c
oc2     lda t0
        clc
        adc t2
        rts
oc3     beq oc4
        lda t1
        dta $2c
oc4     lda t0
        eor #$ff
        sec
        adc t2
        rts
ocx     dta $80,0,1,1,0,$80,$81,$81
ocy     dta $81,$81,$80,0,1,1,0,$80

.endp

; A mod 5
.proc mod5
        sec
m1      sbc #5
        bcs m1
        adc #5
        rts
.endp

; middle of the hole of gate oidx -> base (it has goal + angle), oslot = its type
.proc gateport
        ldx oidx
        ldy rt_gate,x
        sty oslot
        lda gturn,y
        beq g3                  ; it turns: .33 a second
        lda oticks
        sta tk
        lda oticks+1
        sta tk+1
        ldx #69
        lda #0
        jsr mul16
        sec
        lda base
        sbc tk
        sta base
        lda base+1
        sbc tk+1
        sta base+1
g3      rts
.endp

; kinds: fan rim wall swing iris teeth split slalom maze pulse wide arch debris hole
k_style dta 0,1,1,0,1,2,0,1,1,2,0,1,3,4,1,1,1,1,1,1,1,S_NONE
k_count dta 4,3,2,3,3,5,2,2,1,4,2,2,1,1
        waves_count
k_half_l dta <1617,<5111,<10535,<4068,<7093,<2451,<2555,<10952,<26301,<4537,<1930,<4902,0,0
        waves_half_l
k_half_h dta >1617,>5111,>10535,>4068,>7093,>2451,>2555,>10952,>26301,>4537,>1930,>4902,0,0
        waves_half_h
k_rate_l dta 96,<[-58],88,0,81,138,0,0,79,181,0,0,0,0,0,0,0,0,90,0,0,0
k_rate_h dta 0,>[-58],0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
k_sign  dta $80,0,$80,$80,$80,$80,0,0,0,$80,0,0,0,0,0,0,0,0,$80,$80,0,0

; ------------------------------------------------------------ bricks

; the bricks on the way to the next obstacle, and the meteors of the next three: sprites 3 to 14
.proc bricks
        ldx #11
        lda #0
b0      sta ps_w+3,x
        sta ps_h+3,x
        dex
        bpl b0
        ldx #11
        lda #HIDDEN
b0_     sta ps_y+3,x
        dex
        bpl b0_
        lda mode
        cmp #1
        beq b1
        cmp #3                  ; (after a crash the one that was hit stays)
        beq b1
        rts
b1      ldx run_idx
        stx oidx
        lda run_rem+1
        sta oz
        lda run_rem+2
        sta oz+1
        lda run_turn
        sta oturn
        lda run_turn+1
        sta oturn+1
        lda #3                  ; last sprite of the group
g1      sta group
        jsr one
        ldx oidx
        lda rt_flags,x
        and #16
        beq gend                ; what comes after a wall would be drawn over it
        lda group
        cmp #11
        beq gend
        lda oturn
        sta stt
        lda oturn+1
        sta stt+1
        jsr next_idx
        stx oidx
        lda rt_flags,x
        and #16
        beq gend
        lda stt
        sta oturn
        lda stt+1
        sta oturn+1
        clc
        lda oz
        adc rt_len_l,x
        sta oz
        lda oz+1
        adc rt_len_h,x
        sta oz+1
        lda group
        clc
        adc #4
        bne g1
gend    rts
one     ldx oidx
        lda rt_bt,x
        jeq none
        sec                     ; how far: twice the way, they fly towards the ship as fast as it flies itself
        lda oz
        sbc rt_bl_l,x
        sta zidx
        lda oz+1
        sbc rt_bl_h,x
        bcc passed
        lsr @                   ; * 2 / 4
        ror zidx
        sta zidx+1
        cmp #2
        jcs none
        jsr centre
        jmp b3
passed  tay                     ; already behind the ship: past the eye, larger and larger
        sec
        lda #0
        sbc zidx
        sta zidx
        tya
        eor #255
        adc #0                  ; (C = 1 only if the low byte was 0)
        lsr @
        jne none
        lda zidx
        ror @
        cmp #64
        jcs none
        tax
        lda zneg,x
        sta rad
        lda #MIDX
        sta cenx
        lda #MIDY
        sta ceny
b3
        ldx oidx
        clc
        lda rt_goal_l,x
        adc oturn
        sta base
        lda rt_goal_h,x
        adc oturn+1
        sta base+1
        clc
        lda base
        adc angle
        sta base
        lda base+1
        adc angle+1
        clc
        adc rt_ba,x
        sta base+1
        lda group
        sta slot
        lda #3
        sta part
b4      ldx oidx
        lda rt_bp,x
        clc
        adc part
        tax
        lda bp_k,x
        cmp #255
        jeq next
        lda base
        sta ang
        clc
        lda base+1
        adc bp_a,x
        sta ang+1
        ldy bp_r,x
        lda rad
        setmul
        mulhi
        setmul
        jsr polar
        lda rad
        lsr @
        lsr @
        lsr @
        cmp #BRICK_SIZES
        bcc b5
        lda #BRICK_SIZES-1
b5      tay
        ldx slot
        lda br_bank,y
        sta ps_sh+3,x
        tya
        pha
        lda br_x,y
        sta ps_sl+3,x
        lda br_size,y
        tay
        dey
        lsr @
        sta t0
        lda xr
        cmp #13
        bcc next_
        cmp #243
        bcs next_
        sec
        sbc t0
        sta ps_x+3,x
        lda yr
        cmp #12
        bcc next_
        cmp #188
        bcs next_
        sec
        sbc t0
        sta ps_y+3,x
        tya
        sta ps_w+3,x
        sta ps_h+3,x
        pla
        sta t0
        lda pics                ; they tumble
        lsr @
        lsr @
        clc
        adc part
b6      cmp #3
        bcc b7
        sbc #3
        bcs b6
b7      tay
        lda looks,y
        ldy t0
        cpy #BRICK_LARGE
        bcc b8
        tay
        lda looks_-104,y
b8      sta ps_sm+3,x
        jmp next
next_   pla
next    dec slot
        dec part
        jpl b4
none    rts
group   dta 0
slot    dta 0
looks   dta 104,121,138
looks_ = *
        dta 77
        :16 dta 0
        dta 102
        :16 dta 0
        dta 127
.endp

; ------------------------------------------------------------ explosion

; four marks around the way through, if chosen; white when the ship would pass as it is
.proc marks
        lda marksw
        beq none
        lda mkon
        beq none
        sta comon
        jsr crossing            ; C = 1: not yet
        lda #3
        bcs m0
        lda #6
m0      sta mkcol
        ldx #NCOMET-1
m1      lda #HIDDEN
        sta pc_y,x
        lda #0
        sta pc_r,x
        cpx #4
        bcs m5
        lda mkd
        cmp #8
        lda #1
        adc #0
        sta pc_r,x
        lda mkd
        cpx #2
        bcc m2
        eor #$ff
        clc
        adc #1
m2      clc
        adc mky
        cmp #196
        bcs m5
        sta pc_y,x
        txa
        lsr @
        lda mkd
        bcc m3
        eor #$ff
        adc #0                  ; (C = 1)
m3      clc
        adc mkx
        clc
        adc #1
        sta pc_x,x
m5      dex
        bpl m1
none    rts
.endp

; fire where the ship was
.proc explosion
        lda #1
        sta comon
        lda #0
        sta mkcol
        ldx #NCOMET-1
e1      lda boomt
        cmp #40
        bcs gone
        sta t3
        lda ex,x
        ldy t3
        jsr spread
        adc #MIDX
        sta pc_x,x
        lda ey,x
        ldy t3
        jsr spread
        ldy rk
        adc shipy,y
        cmp #200
        bcc ok
        lda #HIDDEN
ok      sta pc_y,x
        lda boomt               ; grows, then shrinks
        cmp #12
        bcc up
        eor #$ff
        adc #40
        lsr @
up      lsr @
        clc
        adc er,x
        cmp #39/2
        bcc small
        lda #19
small   sta pc_r,x
next    dex
        bpl e1
        rts
gone    lda #HIDDEN
        sta pc_y,x
        lda #0
        sta pc_r,x
        beq next
spread  stx t4                  ; A * time / 16
        sta sgn
        tya
        asl @
        asl @
        asl @
        bcc s1
        lda #255
s1      tay
        lda sgn
        jsr smul
        ldx t4
        clc
        rts
ex      dta -60,55,10,-80,35,-30,70,0
ey      dta -20,-35,-60,10,40,30,20,0
er      dta 2,2,1,1,2,2,1,3
.endp

; ------------------------------------------------------------ ship, logo, panel: sprites 0, 1, 2
.proc ship
        lda mode
        beq emblem
        cmp #3
        bcs hide
        lda bank
        lsr @
        lsr @
        lsr @
        asl @                   ; * 32
        asl @
        asl @
        asl @
        asl @
        sta ps_sl
        lda pics
        and #1
        beq f1
        lda #24
f1      clc
        adc #104
        sta ps_sm
        lda #MIDX-16
        sta ps_x
        ldx rk
        lda shipy,x
        sec
        sbc #12
        sta ps_y
        lda #31
        sta ps_w
        lda #23
        sta ps_h
        rts
emblem  ldx #2                  ; the title: the pilot in three strips
em1     lda em_sl,x
        sta ps_sl+3,x
        lda em_sm,x
        sta ps_sm+3,x
        lda em_x,x
        sta ps_x+3,x
        lda em_sh,x
        sta ps_sh+3,x
        lda em_w,x
        sta ps_w+3,x
        lda #70
        sta ps_y+3,x
        lda #75
        sta ps_h+3,x
        dex
        bpl em1
        bmi hide
em_sh   dta (V_DY>>16),(V_DY>>16),(V_DX>>16)
em_sl   dta 200,200,200
em_sm   dta 1,77,1
em_x    dta 46,102,158
em_w    dta 55,55,51
hide    lda #HIDDEN
        sta ps_y
        lda #0
        sta ps_w
        sta ps_h
        rts
.endp
