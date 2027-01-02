; The rules of browser/Orbita.html, 50 steps a second.

; runner X (0 or RUNSIZE) goes on to the obstacle run_idx,x: its speeds and ticks
.proc run_load
        ldy run_idx,x
        lda rt_ticks,y
        sta run_left,x
        lda rt_inv_l,y
        sta run_inv,x
        lda rt_inv_h,y
        sta run_inv+1,x
        lda #0
        sta run_left+1,x
        sta run_acc,x
        sta run_acc+1,x
        sta run_neg,x
        sta run_rem,x
        lda rt_len_l,y
        sta run_rem+1,x
        lda rt_len_h,y
        sta run_rem+2,x
        sec                     ; from the speed of the last one to the new speed
        lda rt_v_l,y
        sbc rt_v_l-1,y
        sta run_dv,x
        lda rt_v_h,y
        sbc rt_v_h-1,y
        sta run_dv+1,x
        bcs up
        sec
        lda #0
        sbc run_dv,x
        sta run_dv,x
        lda #0
        sbc run_dv+1,x
        sta run_dv+1,x
        dec run_neg,x
up      lda rt_v_l-1,y
        sta run_v0,x
        lda rt_v_h-1,y
        sta run_v0+1,x
        rts
.endp

; start at obstacle A
.proc run_start
        sta run_idx,x
        ldy #0
        sty run_dist
        sty run_dist+1
        sty run_dist+2
        sty run_turn
        sty run_turn+1
; 2.4 seconds to obstacle run_idx
ahead   ldx #0
        ldy run_idx
        lda #120                ; (a beat of the music is 20)
        sta run_left,x
        lda #0
        sta run_left+1,x
        sta run_acc,x
        sta run_acc+1,x
        sta run_neg,x
        sta run_dv,x
        sta run_dv+1,x
        sta run_rem,x
        sta run_rem+1,x
        sta run_rem+2,x
        lda #<546
        sta run_inv,x
        lda #>546
        sta run_inv+1,x
        lda rt_v_l,y
        sta run_v0,x
        sta run_v,x
        lda rt_v_h,y
        sta run_v0+1,x
        sta run_v+1,x
        ldy #120                ; the way: 120 * speed
rs1     clc
        lda run_rem
        adc run_v
        sta run_rem
        lda run_rem+1
        adc run_v+1
        sta run_rem+1
        bcc rs2
        inc run_rem+2
rs2     dey
        bne rs1
        rts
.endp

; one tick; C=1: the obstacle is reached
.proc advance
        clc
        lda run_acc,x
        adc run_inv,x
        sta run_acc,x
        lda run_acc+1,x
        adc run_inv+1,x
        bcc a1
        lda #255
        sta run_acc,x
a1      sta run_acc+1,x
        tay
        lda run_dv,x            ; speed = v0 +- dv * smooth / 256
        ora run_dv+1,x
        beq same
        lda smooth,y
        setmul
        ldy run_dv,x
        mulhi
        sta t0
        ldy run_dv+1,x
        sec
        lda (ma),y
        sbc (mc),y
        sta t1
        lda (mb),y
        sbc (md),y
        sta t2
        clc
        lda t1
        adc t0
        sta t1
        bcc a2
        inc t2
a2      lda run_neg,x
        bmi slower
        clc
        lda run_v0,x
        adc t1
        sta run_v,x
        lda run_v0+1,x
        adc t2
        sta run_v+1,x
        jmp way
slower  sec
        lda run_v0,x
        sbc t1
        sta run_v,x
        lda run_v0+1,x
        sbc t2
        sta run_v+1,x
        jmp way
same    lda run_v0,x
        sta run_v,x
        lda run_v0+1,x
        sta run_v+1,x
way     clc
        lda run_dist,x
        adc run_v,x
        sta run_dist,x
        lda run_dist+1,x
        adc run_v+1,x
        sta run_dist+1,x
        bcc w1
        inc run_dist+2,x
w1      sec
        lda run_rem,x
        sbc run_v,x
        sta run_rem,x
        lda run_rem+1,x
        sbc run_v+1,x
        sta run_rem+1,x
        lda run_rem+2,x
        sbc #0
        sta run_rem+2,x
        bcs w2
        lda #0                  ; (rounding)
        sta run_rem,x
        sta run_rem+1,x
        sta run_rem+2,x
w2      lda run_left,x
        bne w3
        dec run_left+1,x
w3      dec run_left,x
        lda run_left,x
        ora run_left+1,x
        clc
        bne no
        sec
no      rts
.endp

WTURN   = 120                   ; 2/65536 turns a tick: a turn in 5.5 seconds (a multiple of 4)
; C = 1: obstacle A is in the second half of ten
.proc mod10
        sec
m1      sbc #10
        bcs m1
        adc #10
        cmp #5
        rts
.endp

ENDLESS = 6                     ; practice: nothing but waves

; the runner goes to the next obstacle
.proc run_next
        lda run_turn
        sta stt
        lda run_turn+1
        sta stt+1
        ldx run_idx
        jsr next_idx
        stx run_idx
        lda stt
        sta run_turn
        lda stt+1
        sta run_turn+1
        ldx #0
        jmp run_load
.endp
; X = the obstacle after X; stt = turn of the course
.proc next_idx
        jsr one
        lda practice
        cmp #ENDLESS
        bne done
        lda mode
        beq done
        lda rt_flags,x
        and #4
        bne done
        clc                     ; everything else is skipped; the goals go on from here
        lda stt
        adc rt_goal_l-1,x
        sta stt
        lda stt+1
        adc rt_goal_h-1,x
        sta stt+1
n1      jsr one
        lda rt_flags,x
        and #4
        beq n1
        sec
        lda stt
        sbc rt_goal_l-1,x
        sta stt
        lda stt+1
        sbc rt_goal_h-1,x
        sta stt+1
done    rts
one     ldy nxt,x
        inx
        sty t0
        cpx t0
        beq done
        clc                     ; not the one behind it: turned by the difference of the goals
        lda stt
        adc rt_goal_l-1,x
        sta stt
        lda stt+1
        adc rt_goal_h-1,x
        sta stt+1
        ldx t0
        sec
        lda stt
        sbc rt_goal_l-1,x
        sta stt
        lda stt+1
        sbc rt_goal_h-1,x
        sta stt+1
        rts
.endp

; The order of the waves, new for every flight.  Round r has its first two waves at 25 r and 25 r + 5; each place may get
; the wave of one of the next two places, so it does not get much harder or easier.  nxt: what comes after an obstacle.
WAVES = 19                      ; all but the very first
.proc shuffle
        ldx #0
s1      txa
        clc
        adc #1
        sta nxt,x
        inx
        bne s1
        lda #ROUTE_BACK
        sta nxt+ROUTE_END-1
        ldx #WAVES
s2      lda place,x
        sta wave,x
        dex
        bpl s2
        ldx #1
s3      lda RANDOM
        rol                     ; (the two highest bits)
        rol
        rol
        and #3                  ; 0, 3: stays, 1, 2: changes places with that one
        sta t0
        cmp #3
        beq s4
        txa
        clc
        adc t0
        cmp #WAVES+1
        bcs s4
        tay
        lda wave,x
        pha
        lda wave,y
        sta wave,x
        pla
        sta wave,y
s4      inx
        cpx #WAVES
        bcc s3
        ldx #0
s5      ldy place,x             ; from what is before the round
        beq s6
        lda wave,x
        sta nxt-1,y
s6      ldy wave,x              ; the first, the second, and on
        lda wave+1,x
        sta nxt+4,y
        ldy wave+1,x
        lda place+1,x
        clc
        adc #5
        sta nxt+4,y
        inx
        inx
        cpx #WAVES
        bcc s5
        rts
place   dta 0,5,25,30,50,55,75,80,100,105,125,130,150,155,175,180,200,205,225,230
.endp

.proc fly_start                 ; practice = first stage - 1
        lda #0
        sta angle
        sta angle+1
        sta ticks
        sta ticks+1
        sta secs
        sta mins
        sta sub50
        sta spinv
        sta boomt
        sta boost
        sta wild
        sta time8
        sta time8+1
        sta bend1
        sta bend1+1
        sta bend2
        sta bend2+1
        sta bend3
        sta bend3+1
        lda #43
        sta rk
        lda #16
        sta bank
        lda practice
        asl @
        asl @
        adc practice
        cmp #ENDLESS*5
        bne fs1
        lda #0                  ; the first wave
fs1     pha
        jsr shuffle
        pla
        ldx #0
        stx flashq
        stx contd
        jsr run_start
        jmp refill
.endp

; after a crash: on from the same place
.proc go_on
        ldx run_idx
        lda rt_flags,x          ; (a long wall begins at the one before)
        and #32
        beq g1
        dec run_idx
g1      jsr run_start.ahead
        lda #1                  ; no record any more
        sta contd
.endp
.proc refill                    ; all the energy of this level
        jsr energy_max
        sta energy
        lda #0
        sta safe
        sta clean
        rts
.endp
.proc energy_max
        lda #4
        ldx level
        beq e1
        lda #6
e1      rts
.endp

SAFE_T = 60                     ; ticks without another crash
CLEAN_N = 10                    ; so many obstacles without a crash give back one part of the energy
; The ship has hit something.  C = 1: that was the end.
.proc hurt
        lda noenergy
        bne lost
        dec energy
        beq lost
        lda #SAFE_T
        sta safe
        lda #0
        sta clean
        lda #3
        sta flashq
        lda #SFX_CRASH
        jsr sfx_start
        clc
        rts
lost    sec
        rts
.endp
; letter X (0-2) of the bar: two parts each
.proc energy_cell
        lda noenergy
        bne none
        txa
        asl @
        sta t0
        jsr energy_max          ; (X is lost)
        cmp t0
        beq none
        bcc none
        sec
        lda energy
        sbc t0
        beq empty
        bcc empty
        cmp #2
        bcs full
        lda #E_HALF
        rts
full    lda #E_FULL
        rts
empty   lda #E_NONE
        rts
none    lda #0
        rts
.endp

; The record of this kind of flight -> Y = its place in 'bests' (seconds, minutes); a better time is put there.
; Stages for training have none, nor has a flight that went on after a crash.
.proc record
        lda #0
        ldx practice
        cpx #ENDLESS
        bne r1
        lda #2
r1      ldx level
        beq r2
        ora #4
r2      ldx noenergy
        beq r3
        ora #8
r3      tay
        lda contd
        bne done
        lda practice
        beq r4
        cmp #ENDLESS
        bne done
r4      lda bests,y
        cmp secs
        lda bests+1,y
        sbc mins
        bcs done
        lda secs
        sta bests,y
        lda mins
        sta bests+1,y
done    rts
bests   :16 dta 0
.endp

; ang = goal of the next obstacle + angle
.proc goal_angle
        ldx run_idx
        clc
        lda rt_goal_l,x
        adc run_turn
        sta ang
        lda rt_goal_h,x
        adc run_turn+1
        sta ang+1
        clc
        lda ang
        adc angle
        sta ang
        lda ang+1
        adc angle+1
        sta ang+1
        rts
.endp

; ang -> A = size without sign in 1/1024 turns, low byte; C=1: more than 255
.proc angle10
        lda ang+1
        bpl p
        sec
        lda #0
        sbc ang
        sta t0
        lda #0
        sbc ang+1
        jmp s
p       ldx ang
        stx t0
s       asl t0
        rol @
        bcs big
        asl t0
        rol @
big     rts
.endp

; one step of the game
.proc rules_step
        inc ticks
        bne s0
        inc ticks+1
s0      lda safe
        beq s1
        dec safe
s1      lda demo
        beq human
        jsr autopilot
human   lda stick               ; left, right turn the tunnel: .08
        and #4
        beq h1
        sec
        lda angle
        sbc #<835
        sta angle
        lda angle+1
        sbc #>835
        sta angle+1
        lda bank                ; the ship leans
        beq h2
        dec bank
        jmp h2
h1      lda stick
        and #8
        beq level
        clc
        lda angle
        adc #<835
        sta angle
        lda angle+1
        adc #>835
        sta angle+1
        lda bank
        cmp #39
        bcs h2
        inc bank
        jmp h2
level   lda bank
        cmp #19
        beq h2
        bcc l1
        dec bank
        jmp h2
l1      inc bank
h2      lda stick
        and #1
        beq h3
        sec                     ; two steps: from the wall to the middle in half a second
        lda rk
        sbc #2
        bcs h2a
        lda #0
h2a     sta rk
h3      lda stick
        and #2
        beq h4
        clc
        lda rk
        adc #2
        cmp #STEPS
        bcc h3a
        lda #STEPS
h3a     sta rk
h4      inc sub50               ; clock
        lda sub50
        cmp #50
        bne h5
        lda #0
        sta sub50
        inc secs
        lda secs
        cmp #60
        bne h5
        lda #0
        sta secs
        inc mins
h5      lda run_idx             ; the world turns, every five obstacles the other way
        jsr mod10
        lda spinv
        bcs sp1
        cmp #WTURN
        beq sp3
        clc
        adc #4
        jmp sp3
sp1     cmp #256-WTURN
        beq sp3
        sec
        sbc #4
sp3     sta spinv
        ldy #0
        asl @
        bcc sp4
        dey
        clc
sp4
        adc spin
        sta spin
        tya
        adc spin+1
        sta spin+1
        clc                     ; phases of the time
        lda time8
        adc #<438
        sta time8
        lda time8+1
        adc #>438
        sta time8+1
        clc
        lda tw1
        adc #<476
        sta tw1
        lda tw1+1
        adc #>476
        sta tw1+1
        clc
        lda tw2
        adc #<1284
        sta tw2
        lda tw2+1
        adc #>1284
        sta tw2+1
        clc
        lda tw3
        adc #<747
        sta tw3
        lda tw3+1
        adc #>747
        sta tw3+1
        ldx #0
        jsr advance
        php
        lda run_v+1             ; phases of the way: 16, 36, 20 for a unit
        sta t1
        lda run_v
        ldx #4
b1      lsr t1
        ror @
        dex
        bne b1
        sta t0                  ; speed / 16
        clc
        adc bend1
        sta bend1
        lda bend1+1
        adc t1
        sta bend1+1
        lda t1                  ; / 64
        sta t3
        lda t0
        lsr t3
        ror @
        lsr t3
        ror @
        sta t2
        clc
        adc t0
        sta t2
        lda t3
        adc t1
        sta t3                  ; 20
        clc
        lda bend3
        adc t2
        sta bend3
        lda bend3+1
        adc t3
        sta bend3+1
        clc
        lda t2
        adc t0
        sta t2
        lda t3
        adc t1
        sta t3                  ; 36
        clc
        lda bend2
        adc t2
        sta bend2
        lda bend2+1
        adc t3
        sta bend2+1
        plp
        bcs wall_
        ldx run_idx             ; inside of a long wall
        lda rt_flags,x
        and #32
        beq short
        lda nohit
        ora safe
        bne short
        jsr crossing
        bcc short
        jsr hurt
        bcs dead
short
        lda run_left+1          ; bricks, a while before the obstacle
        bne on_
        ldx run_idx
        lda rt_bt,x
        beq on_
        cmp run_left
        bne on_
        lda nohit
        ora safe
        bne on_
        jsr brick_hit
        bcc on_
        jsr hurt
        bcs dead
on_     rts
wall_   lda safe                ; nothing counts just after a crash
        bne f2
        lda nohit
        bne free
        jsr crossing
        bcc good
        jsr hurt
        bcc f2
dead    lda #0                  ; crash
        sta boomt
        lda #3
        sta mode
        lda #SFX_CRASH
        jmp sfx_start
good    inc clean
        lda clean
        cmp #CLEAN_N
        bcc free
        lda #0
        sta clean
        jsr energy_max
        cmp energy
        beq free
        inc energy
free    ldx run_idx
        lda rt_flags,x
        and #4
        beq f0
        lda #3                  ; the lines flash with every wall of a wave
        sta flashq
f0      lda rt_kind,x
        cmp #K_HOLE
        bne f1
        lda #SFX_GATE
        jsr sfx_start
        jmp f2
f1      lda #SFX_PASS
        jsr sfx_start
f2      ldx #0
        jsr run_next
on      rts
.endp

; C = 1: the ship is where a brick of run_idx is
.proc brick_hit
        jsr goal_angle
        ldx run_idx
        clc
        lda ang+1
        adc rt_ba,x
        sta ang+1
        lda #4
        sta part
        ldy rt_bp,x
b1      lda bp_k,y
        cmp #255
        beq next
        sec                     ; within 8 steps of its radius
        sbc rk
        bcs b2
        eor #255
        adc #1
b2      cmp #9
        bcs next
        lda ang                 ; and of its angle (rounded)
        asl @
        lda ang+1
        adc bp_a,y
        bpl b3
        eor #255
        clc
        adc #1
b3      ldx rk
        cmp hit_brick,x
        bcc hit
next    iny
        dec part
        bne b1
        clc
        rts
hit     sec
        rts
.endp

; It flies itself (title, tests): towards the goal as tests/verify.cjs of the prototype does.
.proc autopilot
        lda #0
        sta stick
        jsr goal_angle
        ldx run_idx
        lda rt_kind,x
        cmp #K_HOLE
        bne a1
        ldy rt_gate,x
        jsr nearest
a1      jsr angle10
        bcs turn
        cmp #8
        bcc radius
turn    lda ang+1
        bmi right
        lda #4
        dta $2c
right   lda #8
        sta stick
radius  ldx run_idx
        ldy #43                 ; .83
        lda rt_kind,x
        cmp #K_HOLE
        bne r1
        ldy rt_gate,x
        lda gk,y
        tay
r1      lda run_idx             ; while there is time: a turn through the middle, every other time
        lsr @
        bcc r2
        lda rt_bp,x
        cmp #12                 ; (a brick is there)
        beq r2
        lda run_left+1
        bne r3
        lda run_left
        cmp #42
        bcc r2
r3      ldy #14
r2      tya
        sec
        sbc rk
        bcc in_
        cmp #2
        bcc done
        lda #2
        bne go
in_     cmp #$ff
        beq done
        lda #1
go      ora stick
        sta stick
done    rts
.endp

; Does the ship hit obstacle run_idx in this moment?  C=1: yes.  All turning is 0 at the crossing.
.proc crossing
        ldx run_idx
        ldy rt_kind,x
        sty okind
        lda k_style,y
        cmp #S_NONE
        jeq clear
        cmp #S_GATE
        jeq gate
        jsr goal_angle
        ldy okind
        lda k_half_l,y          ; half width in 1/1024 turns
        sta t0
        lda k_half_h,y
        asl t0
        rol @
        rol t1
        asl t0
        rol @
        rol t1
        sta t0
        lda t1
        and #3
        sta t1                  ; t1.t0
        lda k_style,y
        ldy rk
        cmp #S_WALL
        beq wall
        cmp #S_TOOTH
        beq tooth
        lda hit_blade,y
hub     cmp #255                ; the hub
        jeq hit
add     clc
        adc t0
        sta t0
        bcc a1
        inc t1
a1      jmp each
wall    lda okind
        cmp #K_CLAW             ; the walls of the waves: closed in the middle
        bcc open
        lda hit_solid,y
        jmp hub
open    lda hit_wall,y
        beq clear
        bne add
tooth   lda okind
        cmp #9
        beq tpulse
        lda hit_tooth1,y
        jmp t1_
tpulse  lda hit_tooth9,y
t1_     beq clear
        sta t0
        lda #0
        sta t1
each    ldx okind
        lda k_count,x
        sta part
        sta ocount
        tay
        lda okind
        cmp #K_SPLIT
        beq split
        lda obstacle.sp_h,y     ; first part: half a step on
        lsr @
        pha
        lda obstacle.sp_l,y
        ror @
        clc
        adc ang
        sta ang
        pla
        adc ang+1
        sta ang+1
        ldx ocount
        cpx #1
        bne loop
        lda ang+1               ; maze: one wall opposite the goal
        eor #$80
        sta ang+1
loop    jsr test
        bcs hit
        ldy ocount
        clc
        lda ang
        adc obstacle.sp_l,y
        sta ang
        lda ang+1
        adc obstacle.sp_h,y
        sta ang+1
        dec part
        bne loop
clear   clc
        rts
hit     sec
        rts
split   lda #3                  ; blades at goal +-90 degrees +-.77
        sta part
s1      ldx part
        lda ang
        pha
        lda ang+1
        pha
        clc
        adc sph,x
        sta ang+1
        jsr test
        pla
        sta ang+1
        pla
        sta ang
        bcs hit
        dec part
        bpl s1
        bmi clear
sph     dta $5f,$21,$df,$a1     ; 64+31.4, 64-31.4 ... (in 1/256 turns)
; |ang| < t1.t0 ?
test    jsr angle16
        lda t2
        cmp t0
        lda t3
        sbc t1
        bcs away
        sec
        rts
away    clc
        rts
angle16 lda ang+1               ; |ang| / 64 -> t3.t2
        bpl p
        sec
        lda #0
        sbc ang
        sta t2
        lda #0
        sbc ang+1
        jmp q
p       ldx ang
        stx t2
q       ldx #0
        stx t3
        asl t2
        rol @
        rol t3
        asl t2
        rol @
        rol t3
        sta t2
        rts

gate    jsr goal_angle          ; (slot 16 has turned to its place now)
        jsr gate_fits
        bcc hit
        clc
        rts

.endp


; wall type Y: ang = the middle of the nearest hole instead of the first one
.proc nearest
        lda gcount,y
        cmp #2
        bcc done
loop    lda ang+1
        bmi neg
        sec
        lda ang
        sbc ghalf_l,y
        lda ang+1
        sbc ghalf_h,y
        bcc done
        sec
        lda ang
        sbc gstep_l,y
        sta ang
        lda ang+1
        sbc gstep_h,y
        sta ang+1
        jmp loop
neg     clc
        lda ang
        adc ghalf_l,y
        lda ang+1
        adc ghalf_h,y
        bcs done                ; not below -half
        lda ang
        adc gstep_l,y
        sta ang
        lda ang+1
        adc gstep_h,y
        sta ang+1
        jmp loop
done    rts
.endp

; gate run_idx: ang = middle of the hole.  C=1: the whole ship fits
.proc gate_fits
        ldx run_idx
        ldy rt_gate,x
        sty oslot
        jsr nearest
        ldy oslot
        lda gate_ok_l,y
        sta p0
        lda gate_ok_h,y
        sta p0+1
        ldy rk
        lda (p0),y
        beq no
        cmp #255
        beq yes
        sta t4
        jsr angle10
        bcs no
        cmp t4
        beq yes
        bcs no
yes     sec
        rts
no      clc
        rts
.endp

; ------------------------------------------------------------ camera: bends of the tunnel
WARPBEND = 140
.proc camera
        clc
        lda angle
        adc spin
        sta worlda
        lda angle+1
        adc spin+1
        sta worlda+1
        sec                     ; faster than the stage: 0..255 for 135 %
        ldx run_idx
        lda run_v
        sbc rt_base_l,x
        sta t0
        lda run_v+1
        sbc rt_base_h,x
        bcs b0
        lda #0
        sta t0
b0      ldy #5
b1      lsr @
        ror t0
        dey
        bne b1
        cmp #0                  ; a warp: far more than that
        bne full
        lda rt_ib,x
        setmul
        ldy t0
        sec
        lda (ma),y
        sbc (mc),y
        sta t0
        lda (mb),y
        sbc (md),y
        asl t0
        rol @
        bcs full
        asl t0
        rol @
        bcc b2
full    lda #255
b2      ldy rt_slot,x
        cpy #12                 ; the roller coaster has its own track
        bcc b2_
        lda #0
        beq b3
b2_     cpy #10                 ; a warp and the end of it: smaller bends, to see what comes
        bcc b3
        cmp #WARPBEND
        bcc b3
        lda #WARPBEND
b3      sta boost
        lda #0                  ; carousel and straight part
        sta wild
        sta stight
        ldy run_acc+1
        lda rt_slot,x
        cmp #4
        bne c1
        lda smooth,y
        sta stight
        jmp c9
c1      cmp #5
        bcc c9
        cmp #10
        bcs c9
        cmp #5
        bne c2
        lda smooth,y
        eor #255
        sta stight
        tya                     ; 1.3 * part
        lsr @
        lsr @
        sta t0
        tya
        adc t0
        bcc c3
        lda #255
c3      tay
        lda smooth,y
        jmp c8
c2      cmp #9
        bne c4
        lda smooth,y
        eor #255
        jmp c8
c4      lda #255
c8      sta wild
c9      lda boost               ; soft = what is left for the calm bends
        eor #255
        setmul
        lda stight
        eor #255
        tay
        mulhi
        setmul
        lda wild
        eor #255
        tay
        mulhi
        sta soft
        ldx bend1+1
        lda sin8+64,x           ; cos (sin8 is a table of 256 + 64)
        ldy #96
        jsr smul
        sta xa
        ldx bend2+1
        lda sin8,x
        ldy #44
        jsr smul
        clc
        adc xa
        sta xa                  ; across
        lda bend3+1
        sec
        sbc #28
        tax
        lda sin8,x
        ldy #90
        jsr smul
        sta ya
        ldx angle+1             ; turned with the tunnel
        lda sin8+64,x
        sta xb                  ; cos
        lda sin8,x
        sta yb                  ; sin
        lda xa
        ldx xb
        jsr smul2
        sta bendx
        lda ya
        ldx yb
        jsr smul2
        sta bendy
        sec
        lda bendx
        sbc bendy
        sta bendx
        lda ya
        ldx xb
        jsr smul2
        sta bendy
        lda xa
        ldx yb
        jsr smul2
        clc
        adc bendy
        sta bendy
        lda bendx
        ldy soft
        jsr smul
        sta bendx
        lda bendy
        ldy soft
        jsr smul
        sta bendy
        ldy boost
        beq track
        ldx bend3+1             ; a dive: it drops away below, up and down
        lda sin8,x
        ldy #58
        jsr smul
        clc
        adc #46
        ldy boost
        jsr smul
        clc
        adc bendy
        sta bendy
        ldx bend1+1             ; and from side to side, with a faster swing in it
        lda sin8,x
        ldy #110
        jsr smul
        sta xa
        ldx bend2+1
        lda sin8,x
        ldy #50
        jsr smul
        clc
        adc xa
        ldy boost
        jsr smul
        clc
        adc bendx
        sta bendx
; the track that the course gives: from the last obstacle's bend to the next one's
track   ldx run_idx
        ldy run_acc+1
        lda smooth,y
        sta t3
        eor #$ff
        tay
        lda rt_bx-1,x
        jsr smul
        sta xa
        ldx run_idx
        ldy t3
        lda rt_bx,x
        jsr smul
        clc
        adc xa
        ldy bendx
        ldx #112
        jsr limited
        sta bendx
        ldx run_idx
        lda t3
        eor #$ff
        tay
        lda rt_by-1,x
        jsr smul
        sta xa
        ldx run_idx
        ldy t3
        lda rt_by,x
        jsr smul
        clc
        adc xa
        ldy bendy
        ldx #88
        jsr limited
        sta bendy
        ldx run_idx             ; the loop: the sky turns once around
        lda rt_slot,x
        cmp #13
        lda #0
        bcc noloop
        lda t3
        lsr @
        ldy rt_slot,x
        cpy #14
        bne noloop
        ora #$80
noloop  clc
        adc worlda+1
        sta skyang
        rts
; A + Y (signed), at most +-X
limited stx xb
        sty yb
        clc
        adc yb
        bvc lim1
        bmi lim2                ; too large: (the sign is wrong)
        bpl lim3
lim1    bmi lim4
        cmp xb
        bcc lim5
lim2    lda xb
        rts
lim4    eor #$ff
        clc
        adc #1
        cmp xb
        bcc lim6
lim3    lda xb
lim6    eor #$ff
        clc
        adc #1
lim5    rts
.endp
