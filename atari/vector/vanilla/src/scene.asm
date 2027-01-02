; What is on a picture: tunnel, spokes, obstacles, rocks, ship.  Same places as in ../vbxe/src/scene.asm, half the size.

; the bends of this picture, from the units of ../vbxe to pixels: * 5/16
.proc bends
        jsr camera
        lda bendx
        jsr b1
        sta bendx
        lda bendy
        jsr b1
        sta bendy
        rts
b1      ldy #80
        jmp smul
.endp

; centre and radius of the tunnel at depth zidx (4 units)
.proc centre
        ldx zidx
        lda zidx+1
        bne far
        lda zrad,x
        sta rad
        ldy zbend,x
        jmp c1
far     lda zrad+256,x
        sta rad
        ldy zbend+256,x
c1      sty t4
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
.endp

; ------------------------------------------------------------ tunnel
NRINGS = 6
NSPOKES = 8
.proc tunnel
        lda #0
        sta ring
rings   lda ring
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
        jsr circ
        lda #RMAX               ; the spokes start at the edge of the porthole
        sta rad
        ldx #0
        jsr corners
        jmp next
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
        ldx ring
        ldy spokes,x            ; do the spokes have a corner here?
        bmi nospoke
        tya
        tax
        jsr corners
nospoke
circle_ jsr circ
next    inc ring
        lda ring
        cmp #NRINGS
        bne rings
        ldx #0                  ; spokes
s1      stx part
        lda ringx,x
        sta xa
        lda ringy,x
        sta ya
        lda ringx+NSPOKES,x
        sta xb
        lda ringy+NSPOKES,x
        sta yb
        jsr line1
        ldx part
        inx
        cpx #2*NSPOKES
        bne s1
        rts
circ    lda rad
        ldx ring                ; the near ones are far enough from each other
        cpx #3
        bcs circ1
        jmp circle3
circ1   jmp circle1
spokes  dta 0,$ff,NSPOKES,$ff,$ff,2*NSPOKES,$ff
; eight points of a ring at ringx/ringy + X: two angles, turned by quarters
corners stx part
        lda worlda
        sta ang
        lda worlda+1
        sta ang+1
        lda rad
        setmul
        jsr four
        lda ang+1
        clc
        adc #$20
        sta ang+1
        inc part
four    jsr polar
        ldx part                ; (dx, dy), (-dy, dx), (-dx, -dy), (dy, -dx)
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
        sta ringx+6,x
        sec
        lda cenx
        sbc t1
        sta ringx+2,x
        sec
        lda cenx
        sbc t0
        sta ringx+4,x
        clc
        lda ceny
        adc t0
        sta ringy+2,x
        sec
        lda ceny
        sbc t1
        sta ringy+4,x
        sec
        lda ceny
        sbc t0
        sta ringy+6,x
        rts
.endp

; ------------------------------------------------------------ obstacles

; the next two obstacles; the near one first
.proc obstacles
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
        lda #2                  ; near: every second row is glass, far: every fourth
        sta hstep
o2      lda oz+1
        cmp #6
        bcs skip                ; too far
        ldx oidx
        lda rt_flags,x
        sta oflags
        jsr obstacle
skip    inc ring
        lda ring
        cmp #2
        beq done
        lda #4
        sta hstep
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
        stx oidx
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

; obstacle oidx at depth oz, oticks before it is reached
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
        ldx rad                 ; half widths of the disc, 1 smaller than the tunnel: the edge is a line
        dex
        lda dw_l,x
        sta dwp
        lda dw_h,x
        sta dwp+1
        lda ostyle
        cmp #S_GATE
        jeq plate
        ldx #0
        cmp #S_WALL             ; an arch is open in the middle
        bne noeye
        cpy #K_CLAW
        bcs noeye
        lda rad
        setmul
        ldy #EYE_K
        mulhi
        tax
        lda dw_l,x
        sta hwp
        lda dw_h,x
        sta hwp+1
        ldy okind
noeye   stx eye
        lda k_half_l,y
        sta half
        lda k_half_h,y
        sta half+1
        lda k_rate_l,y          ; turning: rate * ticks
        beq still
        lda oticks
        sta tk
        lda oticks+1
        sta tk+1
        ldx k_rate_l,y
        lda #0
        jsr mul16
        ldy okind
        lda k_sign,y
        and oflags
        bmi plus                ; sign -1: offset = + rate * ticks
        sec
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
still   ldy ocount              ; the first part: half a step from there
        lda sp_h,y
        lsr @
        sta t0
        lda sp_l,y
        ror @
        cpy #1                  ; one part is opposite: half of a whole turn
        bne b1
        ldx #$80
        stx t0
b1      clc
        adc base
        sta base
        lda t0
        adc base+1
        sta base+1
b2      sec
        lda base
        sbc half
        sta an_l
        lda base+1
        sbc half+1
        sta an_h
        clc
        lda base
        adc half
        sta an_l+1
        lda base+1
        adc half+1
        sta an_h+1
        jsr sector
        ldx okind               ; the next part
        ldy k_count,x
        clc
        lda base
        adc sp_l,y
        sta base
        lda base+1
        adc sp_h,y
        sta base+1
        dec ocount
        bne b2
        lda okind
        cmp #K_CLAW
        bcc hub_s
        lda rad                 ; the closed middle
        setmul
        ldy #HUB
        mulhi
        pha
        jsr disc
        pla
        jmp circle2
hub_s   lda eye
        beq hub_b
        jmp circle2
hub_b   lda rad                 ; blades: a small hub
        lsr @
        lsr @
        lsr @
        jmp circle2
sp_l    dta 0,0,<32768,<21845,<16384,<13107
sp_h    dta 0,0,>32768,>21845,>16384,>13107
.endp

; first row of glass at or below row A
.macro rowup
        clc
        adc hstep
        sec
        sbc #1
        ldx hstep
        and rowmask-2,x
.endm
rowmask dta $fe,$ff,$fc

; glass: a disc around the middle with radius A (no edge)
.proc disc
        tax
        beq no
        lda dw_l,x
        sta hwp
        lda dw_h,x
        sta hwp+1
        stx t0
        lda ceny
        sec
        sbc t0
        rowup
        sta row_
d1      sec
        sbc ceny
        bcs d2
        eor #$ff
        adc #1
d2      cmp t0
        beq d3
        bcs no                  ; (only below the middle)
d3      tay
        lda cenx
        clc
        adc (hwp),y
        sta xe
        sec
        lda cenx
        sbc (hwp),y
        sta xl
        lda row_
        clc
        adc #$40
        sta p+1
        jsr span
        lda row_
        clc
        adc hstep
        sta row_
        bne d1
no      rts
.endp

; ------------------------------------------------------------ gate: a plate with holes
.proc plate
        ldx oidx
        lda rt_gate,x
        sta oslot
        tax
        lda gcount,x
        sta ocount
        lda gsize,x             ; radius of the holes
        tay
        lda rad
        setmul
        mulhi
        sta hr
        tay
        lda dw_l,y
        sta hwp
        lda dw_h,y
        sta hwp+1
        lda ocount
        cmp #1
        beq single
; more holes: the whole plate, then the holes out of it
        ldx rad
        dex
        txa
        jsr disc
        ldy hr                  ; (disc has used the pointer)
        lda dw_l,y
        sta hwp
        lda dw_h,y
        sta hwp+1
m1      jsr place
        jsr dig
        jsr rim_
        ldx oslot
        clc
        lda base
        adc gstep_l,x
        sta base
        lda base+1
        adc gstep_h,x
        sta base+1
        dec ocount
        bne m1
        jmp edge
single  jsr place
        ldx rad
        dex
        stx t0
        lda ceny
        sec
        sbc t0
        rowup
        sta row_
s1      sec
        sbc ceny
        bcs s2
        eor #$ff
        adc #1
s2      cmp t0
        beq s3
        bcs send
s3      tay
        lda cenx
        clc
        adc (dwp),y
        sta xe
        sec
        lda cenx
        sbc (dwp),y
        sta xl
        lda row_
        clc
        adc #$40
        sta p+1
        lda row_
        sec
        sbc hy
        bcs s4
        eor #$ff
        adc #1
s4      cmp hr
        beq s5
        bcs whole
s5      tay                     ; left and right of the hole
        lda xe
        pha
        lda hx
        sec
        sbc (hwp),y
        sta t1
        clc
        lda hx
        adc (hwp),y
        sta t2
        ldx t1
        dex
        cpx xl
        bcc s6
        stx xe
        jsr span
s6      pla
        sta xe
        ldx t2
        inx
        stx xl
        cpx xe
        beq whole
        bcs snext
whole   jsr span
snext   lda row_
        clc
        adc hstep
        sta row_
        jmp s1
send    jsr rim_
edge    lda rad
        jmp circle2
; hole at angle base: hx, hy
place   ldx oslot
        ldy gdepth,x
        beq mid_
        lda rad
        setmul
        mulhi
        setmul
        lda base
        sta ang
        lda base+1
        sta ang+1
        jsr polar
        lda xr
        sta hx
        lda yr
        sta hy
        rts
mid_    lda cenx
        sta hx
        lda ceny
        sta hy
        rts
; neon line around the hole
rim_    lda cenx
        pha
        lda ceny
        pha
        lda hx
        sta cenx
        lda hy
        sta ceny
        lda hr
        jsr circle2
        pla
        sta ceny
        pla
        sta cenx
        rts
dig     lda hy
        sec
        sbc hr
        rowup
        sta row_
g1      sec
        sbc hy
        bcs g2
        eor #$ff
        adc #1
g2      cmp hr
        beq g3
        bcs gend
g3      tay
        lda hx
        clc
        adc (hwp),y
        sta xe
        sec
        lda hx
        sbc (hwp),y
        sta xl
        lda row_
        clc
        adc #$40
        sta p+1
        jsr hole_
        lda row_
        clc
        adc hstep
        sta row_
        bne g1
gend    rts
.endp

; ------------------------------------------------------------ a slice of the disc from angle an to an+1 (clockwise)
; In each half of the picture the distance u from the vertical through the middle grows with the angle:
; u = -x below, x above.  A row of the disc is -w .. w; the first edge cuts off what is before it, the second what is behind it.
.proc sector
        lda rad
        setmul
        ldx #1
e1      stx side
        lda an_l,x
        sta ang
        lda an_h,x
        sta ang+1
        jsr polar
        ldx side
        lda xr
        sta ex,x
        lda yr
        sta ey,x
        sec
        sbc ceny
        bcs e2
        eor #$ff
        adc #1
e2      bne e3
        lda #1
e3      sta rd,x
        tay
        lda ang+1
        clc
        adc #$40
        and #$80
        sta rh,x                ; 0: below
        beq e4
        sec
        lda xr
        sbc cenx
        jmp e5
e4      sec
        lda cenx
        sbc xr
e5      sta sgn                 ; the end of the edge in u
        bcs e6
        eor #$ff
        adc #1
e6      tax
        lda #1                  ; beyond its end: everything or nothing
        bcc e7
        lda #127
e7      ldy side
        sta rlim,y
        lda rd,y
        tay
        lda ma                  ; (the radius stays in the products)
        sta t3
        jsr slope
        lda t3
        setmul
        ldx side
        lda sgn
        bmi e8
        lda slf
        sta rs_l,x
        lda slk
        sta rs_h,x
        jmp e9
e8      sec
        lda #0
        sbc slf
        sta rs_l,x
        lda #0
        sbc slk
        sta rs_h,x
e9      lda rs_l,x              ; twice, four times
        asl @
        sta rt_l,x
        lda rs_h,x
        rol @
        sta rt_h,x
        lda hstep
        and #4
        beq e10
        asl rt_l,x
        rol rt_h,x
e10     dex
        jpl e1
        sec                     ; width
        lda an_l+1
        sbc an_l
        sta t0
        lda an_h+1
        sbc an_h
        sta t1
        lda #0                  ; below, then above
        sta side
h1      ldx #0
        stx use1
        stx use2
        stx twice
        lda rh
        cmp side
        bne h2
        inc use1
h2      lda rh+1
        cmp side
        bne h3
        inc use2
h3      lda use1
        ora use2
        bne h4
        sec                     ; no edge here: is its middle inside?
        lda #0
        sbc an_l
        sta t2
        lda side
        sbc an_h
        cmp t1
        bcc h5
        bne h6
        lda t2
        cmp t0
        bcs h6
h5      jsr halfdisc
h6      lda side
        bne out
        lda #$80
        sta side
        bne h1
h4      lda use1
        and use2
        beq h5
        lda t1                  ; both, but the wrong way round: two pieces
        bpl h5
        inc twice
        bne h5
out     lda #0
        jsr edge_
        lda #1
        jsr edge_
        lda ring
        bne nobow
        jmp bow
nobow   rts

halfdisc
        lda rad
        sta dlim
        lda use1                ; both edges end on the same side: nothing behind the longer one
        and use2
        beq hd1
        lda twice
        bne hd1
        lda rlim
        cmp rlim+1
        bne hd1
        lda rd
        cmp rd+1
        bcs hd0
        lda rd+1
hd0     adc #0                  ; (one more, or the same)
        cmp dlim
        bcs hd1
        sta dlim
        inc dlim
hd1     lda side
        bne up1
        lda ceny
        rowup
        sta row_
        sec
        sbc ceny
        sta dy
        jmp st
up1     ldx ceny
        dex
        txa
        ldx hstep
        and rowmask-2,x
        sta row_
        sec
        lda ceny
        sbc row_
        sta dy
st      ldx #1                  ; both edges at the first row
st1     lda #128
        sta ul,x
        lda #64
        sta uh,x
        ldy dy
        beq st3
st2     clc
        lda ul,x
        adc rs_l,x
        sta ul,x
        lda uh,x
        adc rs_h,x
        sta uh,x
        dey
        bne st2
st3     dex
        bpl st1
row     ldy dy
        cpy dlim
        bcc r0
        rts
r0      lda row_
        clc
        adc #$40
        sta p+1
        lda #64
        sec
        sbc (dwp),y
        sta xl
        lda #64
        clc
        adc (dwp),y
        sta xe
        lda twice
        bne two
        lda use1
        beq r2
        lda uh
        cpy rd
        bcc r1
        beq r1
        lda rlim
r1      cmp xl
        bcc r2
        sta xl
r2      lda use2
        beq r4
        lda uh+1
        cpy rd+1
        bcc r3
        beq r3
        lda rlim+1
r3      cmp xe
        bcs r4
        sta xe
r4      jsr piece
        jmp next
two     lda xe                  ; -w .. second edge, first edge .. w
        pha
        lda uh+1
        cpy rd+1
        bcc w1
        beq w1
        lda rlim+1
w1      cmp xe
        bcs w2
        sta xe
w2      tya
        pha
        jsr piece
        pla
        tay
        pla
        sta xe
        lda #64
        sec
        sbc (dwp),y
        sta xl
        lda uh
        cpy rd
        bcc w3
        beq w3
        lda rlim
w3      cmp xl
        bcc w4
        sta xl
w4      jsr piece
next    ldy hstep
        tya
        clc
        adc dy
        sta dy
        lda use1
        beq n1
        clc
        lda ul
        adc rt_l
        sta ul
        lda uh
        adc rt_h
        sta uh
n1      lda use2
        beq n3
        clc
        lda ul+1
        adc rt_l+1
        sta ul+1
        lda uh+1
        adc rt_h+1
        sta uh+1
n3
        lda side
        bne n2
        clc
        lda row_
        adc hstep
        sta row_
        jmp row
n2      sec
        lda row_
        sbc hstep
        sta row_
        jmp row
; from u (64 = middle) to x
piece   lda eye
        beq pc0
        ldy dy
        cpy eye
        bcs pc0
        lda xe                  ; the open middle: what is left of it, then what is right of it
        pha
        lda (hwp),y
        clc
        adc #64
        cmp xl
        bcs pe1
        lda xl
pe1     pha
        sec
        lda #64
        sbc (hwp),y
        cmp xe
        bcs pe2
        sta xe
pe2     jsr pc0
        pla
        sta xl
        pla
        sta xe
pc0     lda xe
        cmp xl
        bcc empty
        ldx side
        bne pc1
        sec                     ; below: turned over
        lda cenx
        sbc xe
        clc
        adc #64
        tay
        sec
        lda cenx
        sbc xl
        clc
        adc #64
        sta xe
        sty xl
        jmp span
pc1     clc
        adc cenx
        sec
        sbc #64
        sta xe
        lda xl
        clc
        adc cenx
        sec
        sbc #64
        sta xl
        jmp span
empty   rts
; the edge A: neon line from the hub to the wall
edge_   tax
        stx side
        lda ex,x
        sta xb
        lda ey,x
        sta yb
        lda #EYE_K
        ldy eye
        bne ed1
        lda okind
        cmp #K_CLAW
        bcc mid_
        lda #HUB                ; a third of the way is inside of the hub
ed1     sta tk
        sec
        lda ex,x
        sbc cenx
        ldy tk
        jsr smul
        clc
        adc cenx
        sta xa
        ldx side
        sec
        lda ey,x
        sbc ceny
        ldy tk
        jsr smul
        clc
        adc ceny
        sta ya
        jmp line2
mid_    lda cenx
        sta xa
        lda ceny
        sta ya
        jmp line2
; the outer edge: chords
bow     lda rad
        setmul
        sec
        lda an_l+1
        sbc an_l
        sta tk
        lda an_h+1
        sbc an_h
        sta tk+1
        cmp #$10                ; narrow: one
        bcs bo0
        lda ey
        sta ya
        lda ey+1
        sta yb
        lda ex+1
        sta xb
        lda ex
        sta xa
        jmp line2
bo0     ldx #1
        cmp #$18
        bcc bo1
        inx
        cmp #$40
        bcc bo1
        inx
bo1     lda chords,x
        sta part
bo2     lsr tk+1
        ror tk
        dex
        bpl bo2
        lda an_l
        sta ang
        lda an_h
        sta ang+1
        lda ex
        sta hx
        lda ey
        sta hy
bo3     clc
        lda ang
        adc tk
        sta ang
        lda ang+1
        adc tk+1
        sta ang+1
        lda rad
        setmul
        jsr polar
        lda hx
        sta xa
        lda hy
        sta ya
        lda xr
        sta hx
        sta xb
        lda yr
        sta hy
        sta yb
        jsr line2
        dec part
        bne bo3
        rts
chords  dta 2,4,8,16
.endp

; kinds: fan rim wall swing iris teeth split slalom maze pulse wide arch debris hole ...; the course has only those with a style here
k_style dta 0,1,1,0,1,2,0,1,1,2,0,1,3,4,1,1,1,1,1,1,1,S_NONE
k_count dta 4,3,2,3,3,5,2,2,1,4,2,2,1,1
        waves_count
k_rate_l dta 96,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,90,0,0,0
k_sign  dta $80,0,$80,$80,$80,$80,0,0,0,$80,0,0,0,0,0,0,0,0,$80,$80,0,0

; A mod 5
.proc mod5
        sec
m1      sbc #5
        bcs m1
        adc #5
        rts
.endp

; ------------------------------------------------------------ rocks: on the way to the next obstacle, and the meteors of the next three
.proc bricks
        ldx run_idx
        stx oidx
        lda run_rem+1
        sta oz
        lda run_rem+2
        sta oz+1
        lda run_turn
        sta oturn
        lda run_turn+1
        sta oturn+1
        lda #3
        sta group
g1      jsr one
        ldx oidx
        lda rt_flags,x
        and #16
        beq gend                ; what comes after a wall would be drawn over it
        dec group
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
        jmp g1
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
b3      ldx oidx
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
        lda #3
        sta part
b4      ldx oidx
        lda rt_bp,x
        clc
        adc part
        tax
        lda bp_k,x
        cmp #255
        beq next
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
        cmp #43                 ; outside of the porthole
        bcs next
        setmul
        jsr polar
        lda xr                  ; only inside of the porthole, which is cleared
        sec
        sbc #22
        cmp #85
        bcs next
        lda yr
        sbc #7                  ; (C = 0)
        cmp #81
        bcs next
        lda rad
        lsr @
        lsr @
        cmp #NROCKS
        bcc b5
        lda #NROCKS-1
b5      asl @
        sta t0
        lda pics                ; they tumble
        lsr @
        lsr @
        clc
        adc part
        and #1
        ora t0
        jsr rock
next    dec part
        bpl b4
none    rts
group   dta 0
.endp

; ------------------------------------------------------------ crash: rings of fire around the place of the ship
.proc explosion
        ldx rk
        lda shipy,x
        lsr @
        clc
        adc #MIDY
        sta ceny
        lda #MIDX
        sta cenx
        lda boomt
        cmp #30
        bcs none
        lsr @
        adc #2
        sta part
        jsr circle2
        lda part
        lsr @
        jsr circle2
        lda part
        clc
        adc #2
        jmp circle2
none    rts
.endp

; ------------------------------------------------------------ the ship: two pairs of players, missiles for the engines
SHIPTOP = 34                    ; line of the players for row 0 of the picture
.proc ship
        lda mode
        beq hide
        cmp #3
        bcs hide
        lda safe                ; after a crash it blinks
        and #8
        bne hide
        lda bank
        lsr @
        lsr @
        lsr @
        tax
        lda look_l,x
        sta t0
        lda #SHIPTOP+96-12
        ldy rk
        clc
        adc shipy,y
        cmp shapey              ; the same as it is?
        bne new
        cpx shape
        bne new
        rts
hide    lda #255
        cmp shape
        beq no
        sta shape
        jsr wipe
no      rts
new     stx shape
        pha
        jsr wipe
        pla
        sta shapey
        tay
        ldx t0
        lda #24
        sta t1
n1      lda ship0,x
        sta PM+$400,y
        lda ship1,x
        sta PM+$500,y
        lda ship2,x
        sta PM+$600,y
        lda ship3,x
        sta PM+$700,y
        iny
        inx
        dec t1
        bne n1
        rts
wipe    ldy shapey
        ldx #24
        lda #0
w1      sta PM+$400,y
        sta PM+$500,y
        sta PM+$600,y
        sta PM+$700,y
        iny
        dex
        bne w1
        rts
look_l  dta 0,24,48,72,96
.endp
