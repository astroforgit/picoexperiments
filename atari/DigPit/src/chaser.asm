; Chaser (the blind beast, "en1"): moves with the hero's own rules - its
; state block is swapped into the hero's for its tick, with a stick made by
; this AI.  It hears the hero moving (not on a rope) within 170 x 150 px,
; goes to where it heard him, otherwise home; bites when close.  Bullets
; ricochet; a shotgun hit knocks it out.  Spikes kill it.

MAXCH   = 3
ch_blk  :MAXCH*HSIZE dta 0       ; saved state blocks
hsave   :HSIZE dta 0             ; the hero's block while a chaser runs
ch_hear :MAXCH dta 0            ; hearing timer
ch_tx0  :MAXCH dta 0            ; target (last heard position)
ch_tx1  :MAXCH dta 0
ch_ty0  :MAXCH dta 0
ch_ty1  :MAXCH dta 0
ch_ko   :MAXCH dta 0            ; knocked out
ch_att  :MAXCH dta 0            ; attack phase
ch_stk  :MAXCH dta 0            ; ticks without moving
ch_bnc  :MAXCH dta 0            ; bounce: ticks left walking the other way
ch_bdir :MAXCH dta 0
ch_lx   :MAXCH dta 0            ; x last tick
nch     dta 0
chs     dta 0                   ; slot being run
aijoy   dta 0
savjoy  dta 0
savjp   dta 0
savfp   dta 0

; hero anim -> en1 anim
ch_map  dta A_EN_IDLE,A_EN_RUN,A_EN_CLIMB,A_EN_HAND,A_EN_FALL,A_EN_IDLE
        dta A_EN_RUN,A_EN_RUN,A_EN_RUN,A_EN_IDLE,A_EN_IDLE,A_EN_DIE,A_EN_IDLE

; level start: chaser X gets a slot and a fresh block at its home
chaser_init
        lda nch
        cmp #MAXCH
        bcs chaser_init_x
        sta o_dir,x
        inc nch
        jsr ch_ptr              ; p1 -> its block
        ldy #HSIZE-1
        lda #0
chaser_init_z
        sta (p1),y
        dey
        bpl chaser_init_z
        ldy #0
        lda o_ox0,x
        sta (p1),y
        iny
        lda o_ox1,x
        sta (p1),y
        iny
        lda o_oy0,x
        sta (p1),y
        iny
        lda o_oy1,x
        sta (p1),y
        ldy #hstate-hblk
        lda #ST_AIR
        sta (p1),y
        ldy #hlift-hblk
        lda #$ff
        sta (p1),y
        ldy #hspeed-hblk
        lda #4
        sta (p1),y
        ldy o_dir,x
        lda #0
        sta ch_hear,y
        sta ch_ko,y
        sta ch_att,y
        sta ch_stk,y
        sta ch_bnc,y
        lda #A_EN_IDLE
        sta o_an,x
chaser_init_x
        rts

; p1 -> block of the chaser in slot o_dir,x
ch_ptr
        lda o_dir,x
        tay
        lda #<ch_blk
        sta p1
        lda #>ch_blk
        sta p1+1
ch_ptr_l
        dey
        bmi ch_ptr_x
        clc
        lda p1
        adc #HSIZE
        sta p1
        bcc ch_ptr_l
        inc p1+1
        bne ch_ptr_l
ch_ptr_x
        rts

ou_chaser
        ldx oi
        lda o_dir,x
        sta chs
        ; --- hearing (with the real hero's position)
        lda hstate
        cmp #ST_DEAD
        beq ou_chaser_nh
        cmp #ST_ROPE
        beq ou_chaser_nh
        lda joy
        and #15
        beq ou_chaser_nh
        jsr hero_dx
        jsr abs16
        bne ou_chaser_nh
        lda t0
        cmp #170
        bcs ou_chaser_nh
        jsr hero_dy
        jsr abs16
        bne ou_chaser_nh
        lda t0
        cmp #150
        bcs ou_chaser_nh
        ldy chs
        lda #100
        sta ch_hear,y
        lda hx0
        sta ch_tx0,y
        lda hx1
        sta ch_tx1,y
        lda hy0
        sta ch_ty0,y
        lda hy1
        sta ch_ty1,y
ou_chaser_nh
        ; --- swap in
        ldx #HSIZE-1
ou_chaser_s1
        lda hblk,x
        sta hsave,x
        dex
        bpl ou_chaser_s1
        ldx oi
        jsr ch_ptr
        ldy #HSIZE-1
ou_chaser_s2
        lda (p1),y
        sta hblk,y
        dey
        bpl ou_chaser_s2
        lda joy
        sta savjoy
        lda joyp
        sta savjp
        lda firep
        sta savfp
        ; --- decide
        jsr chaser_ai
        lda aijoy
        sta joy
        lda #0
        sta joyp
        sta firep
        jsr hero_tick
        jsr hero_anim
        ; --- swap out
        ldx oi
        jsr ch_ptr
        ldy #HSIZE-1
ou_chaser_s3
        lda hblk,y
        sta (p1),y
        dey
        bpl ou_chaser_s3
        ; object: position, animation
        ldx oi
        lda hx0
        sta ob_x0,x
        lda hx1
        sta ob_x1,x
        lda hy0
        sta ob_y0,x
        lda hy1
        sta ob_y1,x
        lda hflip
        sta o_fl,x
        ldy hanim
        lda ch_map,y
        sta o_an,x
        lda hfrm
        sta o_fr,x
        ldy chs
        lda ch_ko,y
        beq ou_chaser_a
        lda #A_EN_KNOCKOUT
        sta o_an,x
        lda ch_ko,y
        lsr
        lsr
        lsr
        cmp #7
        bcc ou_chaser_k
        lda #7
ou_chaser_k
        eor #7
        sta o_fr,x
        jmp ou_chaser_r
ou_chaser_a
        lda ch_att,y
        beq ou_chaser_r
        lda #A_EN_ATTACK
        sta o_an,x
        lda #10
        sec
        sbc ch_att,y
        lsr
        cmp #7
        bcc ou_chaser_af
        lda #6
ou_chaser_af
        sta o_fr,x
ou_chaser_r
        ; dead on spikes: stays down
        lda hstate
        cmp #ST_DEAD
        bne ou_chaser_rs
        lda o_st,x
        ora #O_DEAD
        sta o_st,x
        lda #A_EN_DIE
        sta o_an,x
        ldy #A_EN_DIE
        lda anim_n,y
        sec
        sbc #1
        sta o_fr,x
ou_chaser_rs
        ; swap the hero back
        ldx #HSIZE-1
ou_chaser_s4
        lda hsave,x
        sta hblk,x
        dex
        bpl ou_chaser_s4
        lda savjoy
        sta joy
        lda savjp
        sta joyp
        lda savfp
        sta firep
        jmp obj_tick_r

; t0/t1 = hy - oy (object oi)
hero_dy
        ldx oi
        sec
        lda hy0
        sbc ob_y0,x
        sta t0
        lda hy1
        sbc ob_y1,x
        sta t1
        rts

; the stick for chaser chs (its block is in the hero's place; the real
; hero's position is in hsave)
chaser_ai
        lda #0
        sta aijoy
        ldy chs
        lda ch_ko,y
        beq chaser_ai_1
        sec
        sbc #1
        sta ch_ko,y
        rts
chaser_ai_1
        lda ch_att,y
        beq chaser_ai_2
        sec
        sbc #1
        sta ch_att,y
        cmp #5
        jne chaser_ai_x
        jmp chaser_bite_hero
chaser_ai_2
        ; target: heard position or home
        lda ch_hear,y
        beq chaser_ai_home
        sec
        sbc #1
        sta ch_hear,y
        lda ch_tx0,y
        sta q0
        lda ch_tx1,y
        sta q1
        lda ch_ty0,y
        sta q2
        lda ch_ty1,y
        sta q3
        ; the real hero close in front: bite
        jsr real_dx
        jsr abs16
        bne chaser_ai_go
        lda t0
        cmp #20
        bcs chaser_ai_go
        jsr real_dy
        jsr abs16
        bne chaser_ai_go
        lda t0
        cmp #10
        bcs chaser_ai_go
        lda hsave+hstate-hblk
        cmp #ST_DEAD
        beq chaser_ai_go
        ldy chs
        lda #10
        sta ch_att,y
        jsr real_dx             ; face the hero
        lda t1
        bmi chaser_ai_fl
        lda #0
        beq chaser_ai_ff
chaser_ai_fl
        lda #1
chaser_ai_ff
        sta hflip
        jmp snd_claws
chaser_ai_home
        ldx oi
        lda o_ox0,x
        sta q0
        lda o_ox1,x
        sta q1
        lda o_oy0,x
        sta q2
        lda o_oy1,x
        sta q3
chaser_ai_go
        ; dy = target y - y
        sec
        lda q2
        sbc hy0
        sta t2
        lda q3
        sbc hy1
        sta t3
        ; vertical first when the target is on another level
        lda t3
        bmi chaser_ai_up
        bne chaser_ai_down
        lda t2
        cmp #13
        bcc chaser_ai_h
chaser_ai_down
        lda hstate
        cmp #ST_LADDER
        beq chaser_ai_d1
        cmp #ST_ROPE
        beq chaser_ai_d1
        lda #0
        ldx #0
        jsr probe
        cmp #T_LADDER
        bne chaser_ai_h
chaser_ai_d1
        lda #2
        sta aijoy
        rts
chaser_ai_up
        cmp #$ff
        bne chaser_ai_u0
        lda t2
        cmp #$f4                ; within 12 px: same level
        bcs chaser_ai_h
chaser_ai_u0
        lda hstate
        cmp #ST_LADDER
        beq chaser_ai_u1
        lda #0
        ldx #8
        jsr probe
        cmp #T_LADDER
        bne chaser_ai_h
chaser_ai_u1
        lda #1
        sta aijoy
chaser_ai_x
        rts
chaser_ai_h
        ; horizontal: towards the target, or the bounce direction
        ldy chs
        lda ch_bnc,y
        beq chaser_ai_h1
        sec
        sbc #1
        sta ch_bnc,y
        lda ch_bdir,y
        jmp chaser_ai_walk
chaser_ai_h1
        sec
        lda q0
        sbc hx0
        sta t0
        lda q1
        sbc hx1
        sta t1
        jsr abs16
        bne chaser_ai_h2
        lda t0
        cmp #6
        bcc chaser_ai_x         ; there
chaser_ai_h2
        lda q1
        cmp hx1
        bne chaser_ai_h3
        lda q0
        cmp hx0
chaser_ai_h3
        lda #8                  ; right
        bcs chaser_ai_walk
        lda #4
chaser_ai_walk
        sta aijoy
        ; stuck (blocked by a wall)?  walk the other way for a while
        ldy chs
        lda hx0
        cmp ch_lx,y
        sta ch_lx,y
        bne chaser_ai_mv
        lda ch_stk,y
        clc
        adc #1
        sta ch_stk,y
        cmp #6
        bcc chaser_ai_x2
        lda #0
        sta ch_stk,y
        lda aijoy
        eor #12
        sta ch_bdir,y
        lda #60
        sta ch_bnc,y
chaser_ai_x2
        rts
chaser_ai_mv
        lda #0
        sta ch_stk,y
        rts

; t0/t1 = real hero x - chaser x, real y - chaser y
real_dx
        sec
        lda hsave
        sbc hx0
        sta t0
        lda hsave+1
        sbc hx1
        sta t1
        rts
real_dy
        sec
        lda hsave+2
        sbc hy0
        sta t0
        lda hsave+3
        sbc hy1
        sta t1
        rts

; the bite lands (phase 5): the real hero is hurt if still close
chaser_bite_hero
        jsr real_dx
        jsr abs16
        bne chaser_bite_hero_x
        lda t0
        cmp #28
        bcs chaser_bite_hero_x
        jsr real_dy
        jsr abs16
        bne chaser_bite_hero_x
        lda t0
        cmp #16
        bcs chaser_bite_hero_x
        ; swap the hero in to hurt him
        ldx #HSIZE-1
chaser_bite_hero_s
        lda hblk,x
        pha
        lda hsave,x
        sta hblk,x
        pla
        sta hsave,x
        dex
        bpl chaser_bite_hero_s
        jsr hero_hit
        ldx #HSIZE-1
chaser_bite_hero_t
        lda hblk,x
        pha
        lda hsave,x
        sta hblk,x
        pla
        sta hsave,x
        dex
        bpl chaser_bite_hero_t
chaser_bite_hero_x
        rts

; a bullet hit chaser X: the shotgun knocks it out, the pistol ricochets
chaser_shot
        ldy bi
        lda b_on,y
        cmp #2
        bne chaser_shot_x
        ldy o_dir,x
        lda #100
        sta ch_ko,y
        lda #0
        sta ch_att,y
        sta ch_hear,y
        jsr snd_enemy_die
chaser_shot_x
        rts
