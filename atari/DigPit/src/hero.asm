; The hero: movement rules of BaseHumanoid/Hero (Playdate Lua), on the
; collision tags of the level cells.  Positions are the feet (bottom centre)
; in pixels + 1/256.  Speeds per 25 Hz tick are the original's per-frame
; values (it runs at 24 fps): run 3.3, climb 2.1, gravity 0.9, slide 3,
; rope slide 5.

T_SOLID = 1
T_LADDER = 2
T_ROPE  = 3
T_LIFT  = 6
T_LOW   = 15                    ; low wall: pass only sliding
T_DEADLY = 17

ST_GROUND = 0
ST_AIR  = 1
ST_LADDER = 2
ST_ROPE = 3
ST_RSLIDE = 4                   ; sliding down a sloping rope
ST_DEAD = 5

; --- the hero's state: one block, so a Chaser can borrow these routines
; (its own block is swapped in, see objects: Chaser)
hblk
hx0     dta 0                   ; feet position (world pixels)
hx1     dta 0
hy0     dta 0
hy1     dta 0
hanim   dta A_PL_IDLE
hfrm    dta 0                   ; frame (8.8: hfrm, hfrf)
hfrf    dta 0
hflip   dta 0
hxf     dta 0                   ; fractions of hx / hy
hyf     dta 0
hvy0    dta 0                   ; vertical speed 8.8 (signed)
hvy1    dta 0
hstate  dta 0
hslide  dta 0                   ; slide phase (0 = not sliding)
hsdir   dta 0                   ; slide direction 0 right, 1 left
hrdir   dta 0                   ; rope slide direction
hfall   dta 0                   ; ticks in the air (fallTime)
hland   dta 0                   ; landing animation ticks
hhang   dta 0                   ; ropeHang (x 1/16 px, up to 8 px)
hmove   dta 0                   ; moved this tick (animation runs)
hdir    dta 1
hshoot  dta 0                   ; 0, 1 pistol, 2 shotgun
hlift   dta $ff                 ; lift the hero stands on
hspeed  dta 0                   ; walking speed (index into spd_*)
hblk_end
HSIZE    = hblk_end-hblk
hstep   dta 0

; ---------------------------------------------------------------- tags
; tag of the cell holding pixel (t0/t1, t2/t3); 0 outside the level
tag_at
        lda t3
        bmi tag_at_out
        lda t1
        bpl tag_at_xp
        lda #0                  ; left of the level: the first column
        sta q0
        beq tag_at_row
tag_at_xp
        lda t0
        sta q0
        lda t1
        lsr
        ror q0
        lsr
        ror q0
        lsr
        ror q0
        lsr
        ror q0
        lsr
        ror q0
        lda q0
        cmp lvw
        bcc tag_at_row
        ldx lvw                 ; right of the level: the last column
        dex
        stx q0
tag_at_row
        lda t2
        sta q1
        lda t3
        lsr
        ror q1
        lsr
        ror q1
        lsr
        ror q1
        lsr
        ror q1
        lsr
        ror q1
        ldy q1
        cpy lvh
        bcs tag_at_out
        clc
        lda ROWLO,y
        adc q0
        sta p1
        lda ROWHI,y
        adc #>TAGMAP
        sta p1+1
        ldy #0
        lda (p1),y
        rts
tag_at_out
        lda #0
        rts

; probe at hero + (A = signed dx, X = dy up) -> tag; t0..t3 = probe point
probe
        sta q2
        stx q3
        lda #0
        bit q2
        bpl probe_1
        lda #$ff
probe_1 sta q1
        clc
        lda hx0
        adc q2
        sta t0
        lda hx1
        adc q1
        sta t1
        sec
        lda hy0
        sbc q3
        sta t2
        lda hy1
        sbc #0
        sta t3
        jmp tag_at

; floor surface under the feet at column t0/t1 for the cell (t2/t3).
; A = tag of that cell.  C=1: there is a floor, its y in q0/q1.
floor_y
        cmp #T_SOLID
        beq floor_y_top
        cmp #T_LIFT
        beq floor_y_no
        cmp #4
        beq floor_y_s4
        cmp #5
        beq floor_y_s5
        cmp #25
        bcc floor_y_no
        cmp #29
        bcs floor_y_no
        ; 25..28: half slopes (dx / 2)
        tax
        lda t0
        and #31
        lsr
        cpx #25
        beq floor_y_s25
        cpx #26
        beq floor_y_add
        cpx #27
        beq floor_y_s27
        ; 28: 16 - dx/2
        sta q2
        sec
        lda #16
        sbc q2
        jmp floor_y_add
floor_y_s25
        clc
        adc #16
        jmp floor_y_add
floor_y_s27
        sta q2
        sec
        lda #32
        sbc q2
        jmp floor_y_add
floor_y_s4
        lda t0
        and #31
        jmp floor_y_add
floor_y_s5
        lda t0
        and #31
        sta q2
        sec
        lda #32
        sbc q2
floor_y_add
        sta q2
        lda t2
        and #$e0
        clc
        adc q2
        sta q0
        lda t3
        adc #0
        sta q1
        sec
        rts
floor_y_top
        lda #0
        jmp floor_y_add
floor_y_no
        clc
        rts

; is there ground for the feet now?  Looks at the cell holding the feet's
; last pixel row (slopes) and the cell below.  C=1: ground at q0/q1.
ground_check
        jsr lift_ground
        bcc ground_check_nl
        rts
ground_check_nl
        jsr ground_core
        bcs ground_check_r
        ; the feet are 14 px wide: try 7 px left and right of the centre
        lda #-7
        jsr ground_side
        bcs ground_check_r
        lda #7
ground_side
        sta q3
        lda hx0
        pha
        lda hx1
        pha
        lda q3
        bmi ground_side_m
        clc
        adc hx0
        sta hx0
        bcc ground_side_c
        inc hx1
        bne ground_side_c
ground_side_m
        clc
        adc hx0
        sta hx0
        bcs ground_side_c
        dec hx1
ground_side_c
        jsr ground_core
        pla
        sta hx1
        pla
        sta hx0
ground_check_r
        rts

ground_core
        lda #0
        ldx #13
        jsr probe               ; a slope rising into the cell above?
        cmp #4
        bcc ground_check_a
        jsr floor_y
        bcc ground_check_a
        jsr ground_near
        bcs ground_check_ok
ground_check_a
        lda #0
        ldx #1
        jsr probe               ; cell at y-1
        jsr floor_y
        bcc ground_check_b
        ; a slope surface inside this cell: take it if not far above
        jsr ground_near
        bcs ground_check_ok
ground_check_b
        lda #0
        ldx #0
        jsr probe               ; cell at y (below a boundary)
        pha
        jsr floor_y
        pla
        bcs ground_check_f
        ; ladder top: ladder below, no ladder at the feet
        cmp #T_LADDER
        bne ground_check_no
        lda #0
        ldx #1
        jsr probe
        cmp #T_LADDER
        beq ground_check_no
        lda hy0                 ; top of the ladder cell at the feet
        and #$e0
        sta q0
        lda hy1
        sta q1
        sec
        rts
ground_check_f
        jsr ground_near
        bcs ground_check_ok
ground_check_no
        clc
ground_check_ok
        rts

; C=1 if the surface q0/q1 is within 12 px above / 8 px below the feet
ground_near
        sec
        lda hy0
        sbc q0
        sta q2
        lda hy1
        sbc q1
        bmi ground_near_below   ; surface below the feet
        bne ground_near_no
        lda q2
        cmp #13
        bcs ground_near_no
        sec
        rts
ground_near_below
        cmp #$ff
        bne ground_near_no
        lda q2
        cmp #$f8
        bcc ground_near_no
        sec
        rts
ground_near_no
        clc
        rts

; set the feet to the surface q0/q1
stand
        lda q0
        sta hy0
        lda q1
        sta hy1
        lda #0
        sta hyf
        sta hvy0
        sta hvy1
        rts

; ---------------------------------------------------------------- walls
; blocked moving right (A=0) / left (A=1)?  C=1 blocked
wall_check
        tax
        lda wall_dx,x
        pha
        ldx #14
        jsr probe
        jsr wall_tag
        pla
        bcs wall_check_x
        ldx #26
        jsr probe
        jsr wall_tag
wall_check_x
        rts
wall_dx dta 14,-14

; C=1 if tag A blocks walking (solid, or low wall unless sliding)
wall_tag
        cmp #T_SOLID
        beq wall_tag_y
        cmp #T_LOW
        bne wall_tag_n
        lda hslide
        bne wall_tag_n
wall_tag_y
        sec
        rts
wall_tag_n
        clc
        rts

; stop at the wall: x to the centre of the current cell (as the original)
wall_snap
        lda hx0
        and #$e0
        ora #16
        sta hx0
        lda #0
        sta hxf
        rts

; ---------------------------------------------------------------- moves
; x += A (signed pixels) + X (fraction, same sign direction: X/256)
move_x
        sta q2
        stx q3
        lda #0
        bit q2
        bpl move_x_p
        lda #$ff
move_x_p
        sta q1
        clc
        lda hxf
        adc q3
        sta hxf
        lda hx0
        adc q2
        sta hx0
        lda hx1
        adc q1
        sta hx1
        rts

; walk / slide one step in direction A (0 right, 1 left), speed X (index
; into the speed tables).  Stops at walls.
step_dir
        pha
        stx hstep
        jsr wall_check
        pla
        bcs step_dir_wall
        ldx hstep
        cmp #0
        bne step_dir_l
        lda spd_r_i,x
        pha
        lda spd_r_f,x
        tax
        pla
        jmp move_x
step_dir_l
        lda spd_l_i,x
        pha
        lda spd_l_f,x
        tax
        pla
        jmp move_x
step_dir_wall
        jsr wall_snap
        sec
        rts
; speeds: 0 run 3.3, 1 slide 3, 2 rope slide 5, 3 climb 2.1
; 4 Chaser 2.8
spd_r_i dta 3,3,5,2,2
spd_r_f dta 77,0,0,26,205
spd_l_i dta -4,-3,-5,-3,-3
spd_l_f dta 256-77,0,0,256-26,256-205

; ---------------------------------------------------------------- tick
hero_tick
        lda #0
        sta hmove
        lda hshoot
        beq hero_tick_ns
        jmp hero_shooting
hero_tick_ns
        lda hstate
        asl
        tax
        lda hero_states+1,x
        pha
        lda hero_states,x
        pha
        rts
hero_states
        dta a(hs_ground-1),a(hs_air-1),a(hs_ladder-1),a(hs_rope-1)
        dta a(hs_rslide-1),a(hs_dead-1)

hs_dead rts

; --- standing / running / sliding on the ground
hs_ground
        lda #0
        sta hfall
        lda hland
        beq hs_ground_0
        dec hland
hs_ground_0
        lda hslide
        beq hs_ground_ns
        jmp hs_slide
hs_ground_ns
        ; fire: shoot when standing
        lda firep
        beq hs_ground_nf
        lda hweapon
        bne hs_ground_sg
        lda hpistol
        beq hs_ground_nf
        lda #1
        bne hs_ground_shoot
hs_ground_sg
        lda hshells
        beq hs_ground_nf
        dec hshells
        lda #2
hs_ground_shoot
        sta hshoot
        tax
        lda shot_anim-1,x
        jsr set_anim
        jmp stand_still
hs_ground_nf
        ; slide: down + left/right
        lda joy
        and #2
        beq hs_ground_nsl
        lda joy
        and #12
        beq hs_ground_down
        ldx #0
        and #4
        beq hs_ground_sl
        inx
hs_ground_sl
        stx hsdir
        lda #1
        sta hslide
        jmp hs_slide
hs_ground_down
        ; down onto a ladder below
        lda #0
        ldx #0
        jsr probe
        cmp #T_LADDER
        bne hs_ground_nsl
        jmp go_ladder
hs_ground_nsl
        ; up: ladder at the body
        lda joy
        and #1
        beq hs_ground_walk
        lda #0
        ldx #8
        jsr probe
        cmp #T_LADDER
        bne hs_ground_walk
        jmp go_ladder
hs_ground_walk
        lda joy
        and #12
        beq hs_ground_floor
        ldx #0
        and #4
        beq hs_ground_w1
        inx
hs_ground_w1
        stx hflip
        txa
        ldx hspeed
        jsr step_dir
        inc hmove
hs_ground_floor
        jsr ground_check
        bcc hs_ground_fall
        jsr stand
        jsr check_deadly
        lda hmove
        beq hs_ground_idle
        lda #A_PL_RUN
        jmp set_anim
hs_ground_idle
        lda hland
        beq hs_ground_i2
        lda #A_PL_LAND
        jmp set_anim
hs_ground_i2
        lda #A_PL_IDLE
        jmp set_anim
hs_ground_fall
        lda #0
        sta hslide
        sta hvy0
        sta hvy1
        lda #ST_AIR
        sta hstate
        rts

; --- slide phases (slidePhase of the original)
hs_slide
        inc hslide
        lda hslide
        cmp #23
        bcc hs_slide_1
        lda #0
        sta hslide
        jmp hs_ground_floor
hs_slide_1
        lda hsdir
        sta hflip
        lda hslide
        cmp #2
        bcs hs_slide_2
        lda #A_PL_SLIDES
        jsr set_anim
        jmp hs_slide_g
hs_slide_2
        cmp #20
        bcs hs_slide_e
        lda #A_PL_SLIDEL
        jsr set_anim
        lda hsdir
        ldx #1
        jsr step_dir
        ; under a low wall: keep sliding
        lda #0
        ldx #16
        jsr probe
        cmp #T_LOW
        bne hs_slide_g
        lda #16
        sta hslide
        jmp hs_slide_g
hs_slide_e
        lda #A_PL_SLIDEE
        jsr set_anim
hs_slide_g
        inc hmove
        jsr ground_check
        bcc hs_ground_fall
        jmp stand

; --- falling
hs_air
        lda #0
        sta hslide
        inc hfall
        ; gravity 0.9 (230/256), capped at 9 px/tick
        clc
        lda hvy0
        adc #230
        sta hvy0
        lda hvy1
        adc #0
        cmp #9
        bcc hs_air_1
        lda #9
hs_air_1
        sta hvy1
        ; rope hang allowance grows while falling (0.15/tick, max 8)
        lda hhang
        cmp #128
        bcs hs_air_2
        adc #2
        sta hhang
hs_air_2
        ; y += vy, one pixel at a time so no floor is missed
        clc
        lda hyf
        adc hvy0
        sta hyf
        lda hvy1
        adc #0
        sta t6
        beq hs_air_land
hs_air_px
        inc hy0
        bne hs_air_px1
        inc hy1
hs_air_px1
        jsr air_catch
        bcs hs_air_x
        dec t6
        bne hs_air_px
hs_air_land
        jsr air_catch
        bcs hs_air_x
        lda hvy1
        cmp #3
        bcc hs_air_a
        lda #A_PL_FALL
        jsr set_anim
        jmp hs_air_out
hs_air_a
        lda hfall
        cmp #4
        bcc hs_air_out
        lda #A_PL_FALL
        jsr set_anim
hs_air_out
        jmp check_out
hs_air_x
        rts

; after each pixel of falling: land, grab a ladder or a rope.  C=1 caught
air_catch
        jsr grab_rope
        bcs air_catch_y
        ; falling onto a ladder: hold it
        lda #0
        ldx #1
        jsr probe
        cmp #T_LADDER
        bne air_catch_f
        jsr go_ladder
        sec
        rts
air_catch_f
        jsr ground_check
        bcc air_catch_n
        ; land only when the feet reach the surface
        lda hy1
        cmp q1
        bcc air_catch_n
        bne air_catch_l
        lda hy0
        cmp q0
        bcc air_catch_n
air_catch_l
        jsr stand
        lda hfall
        cmp #6
        bcc air_catch_ns
        lda #3
        sta hland
        jsr snd_land
air_catch_ns
        lda #ST_GROUND
        sta hstate
        sec
        rts
air_catch_n
        clc
air_catch_y
        rts

; rope at the head?  (straight rope: hang 34 px below the rope cell top;
; sloping rope: start sliding).  C=1 caught
grab_rope
        lda #0
        ldx #31
        jsr probe
        cmp #T_ROPE
        beq grab_rope_s
        cmp #7
        bcc grab_rope_n
        cmp #11
        bcs grab_rope_n
        ; sloping rope 7-10: hang if near its line
        jsr rslide_y
        jsr rslide_near
        bcc grab_rope_n
        lda #ST_RSLIDE
        sta hstate
        jsr snd_rope
        sec
        rts
grab_rope_s
        ; feet <= cell top + 35 + hang
        lda t2
        and #$e0
        clc
        adc #35
        sta q0
        lda t3
        adc #0
        sta q1
        lda hhang
        lsr
        lsr
        lsr
        lsr
        clc
        adc q0
        sta q0
        bcc grab_rope_1
        inc q1
grab_rope_1
        lda q1
        cmp hy1
        bcc grab_rope_n
        bne grab_rope_y
        lda q0
        cmp hy0
        bcc grab_rope_n
grab_rope_y
        ; hang at cell top + 34
        lda t2
        and #$e0
        clc
        adc #34
        sta hy0
        lda t3
        adc #0
        sta hy1
        lda #0
        sta hyf
        sta hvy0
        sta hvy1
        sta hhang
        lda #ST_ROPE
        sta hstate
        jsr snd_rope
        sec
        rts
grab_rope_n
        clc
        rts

; sloping rope cell (tag A, probe t0..t3): hang line y for the feet -> q0/q1
; 7/8 go down to the right, 10/9 down to the left; 8 and 9 are the lower
; halves (+15).  feet = cell top + 43 + offs +/- (x - cell centre) / 2
rslide_y
        tax
        lda t0
        and #31
        sec
        sbc #16                 ; dx from the centre (-16..15)
        cmp #$80
        ror                     ; /2 signed
        cpx #9
        bcc rslide_y_1
        eor #$ff                ; down to the left: -dx/2
        clc
        adc #1
rslide_y_1
        clc
        adc #43
        cpx #8
        beq rslide_y_lo
        cpx #9
        bne rslide_y_2
rslide_y_lo
        clc
        adc #15
rslide_y_2
        sta q2
        lda t2
        and #$e0
        clc
        adc q2
        sta q0
        lda t3
        adc #0
        sta q1
        txa
        ldx #0
        cmp #9
        bcc rslide_y_d
        inx
rslide_y_d
        stx hrdir
        rts

; C=1 if |feet - q0/q1| < hang/3 + 5
rslide_near
        sec
        lda hy0
        sbc q0
        sta q2
        lda hy1
        sbc q1
        bpl rslide_near_p
        lda #0
        sec
        sbc q2
        sta q2
rslide_near_p
        lda hhang
        lsr
        lsr
        lsr
        lsr
        lsr                     ; hang/32 ~ (px)/2  (close to /3)
        clc
        adc #5
        cmp q2
        beq rslide_near_n
        bcc rslide_near_n
        sec
        rts
rslide_near_n
        clc
        rts

; --- hanging on a rope
hs_rope
        lda #0
        sta hfall
        lda joy
        and #2
        beq hs_rope_1
        ; down: let go
        jsr drop
        clc                     ; 3 px below the grab line
        lda hy0
        adc #3
        sta hy0
        bcc hs_rope_0
        inc hy1
hs_rope_0
        rts
hs_rope_1
        lda joy
        and #12
        beq hs_rope_still
        ldx #0
        and #4
        beq hs_rope_2
        inx
hs_rope_2
        stx hflip
        txa
        ldx #0
        jsr step_dir
        inc hmove
hs_rope_still
        ; still under a rope?
        lda #0
        ldx #31
        jsr probe
        cmp #T_ROPE
        beq hs_rope_ok
        jmp drop
hs_rope_ok
        lda #A_PL_HAND
        jmp set_anim

; let go: fall from here
drop
        lda #ST_AIR
        sta hstate
        lda #0
        sta hvy0
        sta hvy1
        sta hhang
        rts

; --- sliding down a sloping rope
hs_rslide
        lda #0
        sta hfall
        lda hrdir
        sta hflip
        ldx #2
        jsr step_dir
        bcs hs_rslide_off
        jsr rslide_probe
        bcc hs_rslide_off
        jsr rslide_y
        lda q0
        sta hy0
        lda q1
        sta hy1
        lda #0
        sta hyf
        inc hmove
        lda #A_PL_HAND
        jmp set_anim
hs_rslide_off
        jmp drop

; sloping rope cell near the head (y-31, then 8 px lower / higher)?
; C=1: A = tag, t0..t3 = the probe point
rslide_probe
        ldx #31
        jsr rslide_try
        bcs rslide_probe_x
        ldx #23
        jsr rslide_try
        bcs rslide_probe_x
        ldx #39
rslide_try
        lda #0
        jsr probe
        cmp #7
        bcc rslide_try_n
        cmp #11
        bcs rslide_try_n
        sec
        rts
rslide_try_n
        clc
rslide_probe_x
        rts

; --- ladder
go_ladder
        lda #ST_LADDER
        sta hstate
        lda #0
        sta hvy0
        sta hvy1
        sta hslide
        rts

hs_ladder
        lda #0
        sta hfall
        ; centre on the ladder slowly
        lda hx0
        and #31
        sec
        sbc #16
        beq hs_ladder_c
        bmi hs_ladder_cr
        dec hx0
        lda hx0
        cmp #$ff
        bne hs_ladder_c
        dec hx1
        jmp hs_ladder_c
hs_ladder_cr
        inc hx0
        bne hs_ladder_c
        inc hx1
hs_ladder_c
        lda joy
        and #1
        beq hs_ladder_dn
        ; up: while the ladder continues above the feet
        sec
        lda hyf
        sbc #26
        sta hyf
        lda hy0
        sbc #2
        sta hy0
        bcs hs_ladder_u1
        dec hy1
hs_ladder_u1
        inc hmove
        lda #0
        ldx #1
        jsr probe
        cmp #T_LADDER
        jeq hs_ladder_anim
        ; out at the top: stand on the ladder's top
        lda hy0
        clc
        adc #31
        and #$e0
        sta hy0
        bcc hs_ladder_u2
        inc hy1
hs_ladder_u2
        lda #0
        sta hyf
        lda #ST_GROUND
        sta hstate
        jmp hs_ladder_anim
hs_ladder_dn
        lda joy
        and #2
        beq hs_ladder_side
        clc
        lda hyf
        adc #26
        sta hyf
        lda hy0
        adc #2
        sta hy0
        bcc hs_ladder_d1
        inc hy1
hs_ladder_d1
        inc hmove
        ; reached a floor?
        lda #0
        ldx #0
        jsr probe
        cmp #T_SOLID
        bne hs_ladder_d2
        lda hy0
        and #$e0
        sta hy0
        lda #0
        sta hyf
        lda #ST_GROUND
        sta hstate
        jmp hs_ladder_anim
hs_ladder_d2
        ; ladder ends with nothing below: fall
        cmp #T_LADDER
        beq hs_ladder_anim
        lda #0
        ldx #1
        jsr probe
        cmp #T_LADDER
        beq hs_ladder_anim
        jmp drop
hs_ladder_side
        lda joy
        and #12
        beq hs_ladder_anim
        ; step off sideways
        ldx #0
        and #4
        beq hs_ladder_s1
        inx
hs_ladder_s1
        stx hflip
        txa
        ldx #0
        jsr step_dir
        inc hmove
        lda #0
        ldx #1
        jsr probe
        cmp #T_LADDER
        beq hs_ladder_anim
        lda #0
        ldx #16
        jsr probe
        cmp #T_LADDER
        beq hs_ladder_anim
        lda #ST_GROUND
        sta hstate
        jmp hs_ground_floor
hs_ladder_anim
        lda #A_PL_CLIMB
        jmp set_anim

; ---------------------------------------------------------------- misc
; deadly cell at the feet or body (tag 17)
check_deadly
        lda #0
        ldx #8
        jsr probe
        cmp #T_DEADLY
        bne check_deadly_x
        jmp hero_die
check_deadly_x
        rts

; fell out of the level: the feet's row is past the last row + 1
check_out
        lda hy1
        bmi check_out_x
        sta q1
        lda hy0
        lsr q1
        ror
        lsr q1
        ror
        lsr q1
        ror
        lsr q1
        ror
        lsr q1
        ror
        sec
        sbc #2
        cmp lvh
        bcc check_out_x
        jmp hero_die
check_out_x
        rts

hero_die
        lda #ST_DEAD
        sta hstate
        lda #A_PL_DIE
        jmp set_anim

; animation A (restart when it changes)
set_anim
        cmp hanim
        beq set_anim_x
        sta hanim
        lda #0
        sta hfrm
        sta hfrf
set_anim_x
        rts

; frame advance at 15 fps; climbing and rope walking pause when still
hero_anim
        lda hshoot
        bne hero_anim_x
        lda hanim
        cmp #A_PL_CLIMB
        beq hero_anim_m
        cmp #A_PL_HAND
        bne hero_anim_go
hero_anim_m
        lda hmove
        beq hero_anim_x
hero_anim_go
        clc
        lda hfrf
        adc #154
        sta hfrf
        bcc hero_anim_x
        inc hfrm
        ldx hanim
        lda hfrm
        cmp anim_n,x
        bcc hero_anim_x
        lda hanim
        cmp #A_PL_DIE           ; does not loop
        beq hero_anim_last
        lda #0
        sta hfrm
hero_anim_x     rts
hero_anim_last
        dec hfrm
        rts

; --- shooting: the animation plays once, the bullet leaves on its frame
shot_anim dta A_PL_SHOTP,A_PL_SHOTS
shot_frm  dta 5,7
hero_shooting
        ldx hshoot
        lda hfrm
        pha
        jsr hero_anim_go
        pla
        cmp hfrm
        beq hero_shooting_x
        ldx hshoot
        lda hfrm
        cmp shot_frm-1,x
        bne hero_shooting_e
        txa
        jsr bul_fire
hero_shooting_e
        ldx hanim
        lda hfrm
        clc
        adc #1
        cmp anim_n,x
        bcc hero_shooting_x
        lda #0
        sta hshoot
        lda #A_PL_IDLE
        jsr set_anim
hero_shooting_x
        rts
stand_still
        jsr ground_check
        bcc stand_still_x
        jmp stand
stand_still_x
        rts
