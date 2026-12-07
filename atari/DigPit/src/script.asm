; Cutscene scripts (compiled from Assets/levels/cutscenes/*.json by
; tools/assets.py).  A segment is started by the signal of the same name;
; each of its actors runs one track in parallel.  While a track of the
; hero ('pl') runs, it supplies the hero's stick.

MAXTR   = 6
tr_on   :MAXTR dta 0
tr_pc0  :MAXTR dta 0
tr_pc1  :MAXTR dta 0
tr_wait :MAXTR dta 0
tr_act  :MAXTR dta 0            ; object, $ff = hero
ti      dta 0
sc_joy  dta 0                   ; stick bits from the hero's track
sc_fire dta 0
sc_hero dta 0                   ; hero tracks running
camobj  dta $ff                 ; camera focus (takeCamFocus)
camtime dta 0

o_v     = $cd00                 ; chaser speed (1/16 px per tick)
o_fx    = $ce00                 ; chaser x fraction (1/16)
o_mx    = $cf00                 ; chaser top speed (1/16)

; start the tracks of segment A (signal id, $ff = onInit) in this level
script_start
        sta t5
        ldx #0
script_start_l
        cpx #NTRACKS
        bcs script_start_x
        lda sc_lv,x
        cmp lvn
        bne script_start_n
        lda sc_sig,x
        cmp t5
        bne script_start_n
        ; free track
        ldy #0
script_start_f
        lda tr_on,y
        beq script_start_g
        iny
        cpy #MAXTR
        bcc script_start_f
        bcs script_start_n
script_start_g
        lda #1
        sta tr_on,y
        lda #0
        sta tr_wait,y
        lda sc_act,x
        sta tr_act,y
        lda sc_lo,x
        sta tr_pc0,y
        lda sc_hi,x
        sta tr_pc1,y
script_start_n
        inx
        bne script_start_l
script_start_x
        rts

script_reset
        ldx #MAXTR-1
        lda #0
script_reset_l
        sta tr_on,x
        dex
        bpl script_reset_l
        sta sc_joy
        sta sc_fire
        sta camtime
        jmp dialog_hide

; run every track until it waits or ends
script_tick
        lda #0
        sta sc_hero
        sta ti
script_tick_l
        ldx ti
        lda tr_on,x
        beq script_tick_n
        lda tr_act,x
        cmp #$ff
        bne script_tick_w
        inc sc_hero
script_tick_w
        lda tr_wait,x
        beq script_tick_run
        dec tr_wait,x
        jmp script_tick_n
script_tick_run
        jsr script_op
        ldx ti
        lda tr_on,x
        beq script_tick_n
        lda tr_wait,x
        beq script_tick_run
script_tick_n
        inc ti
        lda ti
        cmp #MAXTR
        bcc script_tick_l
        lda camtime
        beq script_tick_x
        dec camtime
script_tick_x
        rts

; next byte of track ti -> A
sc_next
        ldx ti
        clc
        lda #<sc_code
        adc tr_pc0,x
        sta p1
        lda #>sc_code
        adc tr_pc1,x
        sta p1+1
        inc tr_pc0,x
        bne sc_next_1
        inc tr_pc1,x
sc_next_1
        ldy #0
        lda (p1),y
        rts

; execute one operation of track ti
script_op
        jsr sc_next
        asl
        tay
        lda sc_ops+1,y
        pha
        lda sc_ops,y
        pha
        rts
sc_ops  dta a(op_end-1),a(op_wait-1),a(op_dialog-1),a(op_hide-1),a(op_left-1)
        dta a(op_right-1),a(op_idle-1),a(op_frame-1),a(op_signal-1),a(op_set-1)
        dta a(op_anim-1),a(op_animloop-1),a(op_none-1),a(op_add-1),a(op_remove-1)
        dta a(op_cam-1),a(op_shoot-1),a(op_weapon-1)

op_end  ldx ti
        lda #0
        sta tr_on,x
        lda tr_act,x
        cmp #$ff
        bne op_none
        lda #0                  ; the hero is free again
        sta sc_joy
op_none rts
op_wait jsr sc_next
        ldx ti
        sta tr_wait,x
        rts
op_dialog
        jsr sc_next
        jmp dialog_show
op_hide jmp dialog_hide
op_left lda #4
        bne op_go
op_right
        lda #8
op_go   ldx ti
        ldy tr_act,x
        cpy #$ff
        bne op_go_x
        sta sc_joy
op_go_x rts
op_idle lda #0
        beq op_go
op_frame
        jmp sc_next             ; (letterbox frame: not drawn)
op_signal
        jsr sc_next
        jmp signal
op_shoot
        lda #1
        sta sc_fire
        rts
op_weapon
        jmp weapon_switch
op_cam  jsr sc_next
        sta camtime
        ldx ti
        lda tr_act,x
        sta camobj
        rts
; set: param (1 active, 2 chasing, 3 maxSpeed, 4 forceAnim), value
op_set  jsr sc_next
        sta t4
        jsr sc_next
        sta t5
        ldx ti
        ldy tr_act,x
        cpy #$ff
        beq op_set_x
        lda t4
        cmp #1
        bne op_set_2
        lda o_st,y
        and #~O_ON
        ldx t5
        beq op_set_1
        ora #O_ON
op_set_1
        sta o_st,y
        rts
op_set_2
        cmp #2
        bne op_set_3
        lda o_ph,y
        and #$fe
        ora t5
        sta o_ph,y
        rts
op_set_3
        cmp #3
        bne op_set_4
        lda t5
        sta o_mx,y
        rts
op_set_4
        lda o_ph,y              ; forced attack
        ora #2
        sta o_ph,y
        lda #0
        sta o_tm,y
op_set_x
        rts
; anim / animLoop on the actor (bit 7 of o_ph: play once and hold)
op_anim
        lda #$80
        bne op_anim_s
op_animloop
        lda #0
op_anim_s
        sta t4
        jsr sc_next
        ldx ti
        ldy tr_act,x
        cpy #$ff
        beq op_anim_x
        sta o_an,y
        lda #0
        sta o_fr,y
        sta o_ff,y
        lda o_ph,y
        and #$7f
        ora t4
        sta o_ph,y
op_anim_x
        rts
op_add  ldx ti
        ldy tr_act,x
        cpy #$ff
        beq op_add_x
        lda o_st,y
        and #~O_GONE
        sta o_st,y
op_add_x
        rts
op_remove
        ldx ti
        ldy tr_act,x
        cpy #$ff
        beq op_add_x
        lda o_st,y
        ora #O_GONE
        and #~O_ON
        sta o_st,y
        rts

; ---------------------------------------------------------------- objects
; checkpoint: the hero touching it sends its signal (once, or again after
; leaving it)
ou_check
        lda sc_hero             ; not while a cutscene moves the hero
        bne ou_check_x
        jsr obj_hit
        ldx oi
        bcc ou_check_out
        lda o_tm,x
        bne ou_check_x          ; still inside
        lda #1
        sta o_tm,x
        lda o_ph,x
        bne ou_check_x          ; used up
        lda o_st,x
        and #O_ON
        bne ou_check_x          ; used up for good
        lda ob_p1,x
        and #1
        sta o_ph,x
        beq ou_check_s
        lda ob_p1,x             ; once, and not again after dying: for good
        and #2
        bne ou_check_s
        lda o_st,x
        ora #O_ON
        sta o_st,x
ou_check_s
        lda ob_p0,x
        jsr signal
        jmp obj_tick_r
ou_check_out
        lda #0
        sta o_tm,x
ou_check_x
        jmp obj_tick_r

; NPC checkpoint: a chaser touching it sends its signal once
ou_npccp
        ldx oi
        lda o_ph,x
        bne ou_npccp_x
        lda ob_x0,x
        sta t0
        lda ob_x1,x
        sta t1
        ldx lvn
        lda lv_o0,x
        sta t6
ou_npccp_l
        ldx t6
        cpx oend
        bcs ou_npccp_x
        lda ob_t,x
        cmp #OT_SCHASE
        bne ou_npccp_n
        lda o_st,x
        and #O_ON
        beq ou_npccp_n
        ; chaser x >= checkpoint x - 16
        sec
        lda ob_x0,x
        sbc t0
        lda ob_x1,x
        sbc t1
        bmi ou_npccp_n
        ldx oi
        lda #1
        sta o_ph,x
        lda ob_p0,x
        jsr signal
        jmp ou_npccp_x
ou_npccp_n
        inc t6
        jmp ou_npccp_l
ou_npccp_x
        jmp obj_tick_r

; scripted animated object (the old man, doors): animation as set by the
; script, played once and held when o_ph bit 7 is set
ou_npc
        ldx oi
        ldy o_an,x
        cpy #$ff
        beq ou_npc_x
        lda o_ph,x
        bpl ou_npc_loop
        lda o_fr,x              ; once: stop on the last frame
        clc
        adc #1
        cmp anim_n,y
        bcs ou_npc_x
ou_npc_loop
        jsr obj_anim
ou_npc_x
        jmp obj_tick_r

; ---------------------------------------------------------------- chaser
; SimpleChaser: runs right after the hero while chasing (fast when far
; behind, a bit slower than the hero when close); otherwise slows down and
; attacks at 30 px, which kills.
ou_schase
        ldx oi
        lda o_st,x
        and #O_ON
        bne ou_schase_on
        jmp ou_schase_draw
ou_schase_on
        lda o_ph,x
        and #2
        beq ou_schase_free
        ; forced attack animation
        lda #2
        jsr chaser_anim
        inc o_tm,x
        lda o_tm,x
        cmp #8
        bne ou_schase_fa
        jsr chaser_bite
ou_schase_fa
        lda o_tm,x
        cmp #16
        jcc ou_schase_x
        lda o_ph,x
        and #$fd
        sta o_ph,x
        jmp ou_schase_x
ou_schase_free
        jsr hero_dx             ; t0/t1 = hero - me
        lda o_ph,x
        and #1
        beq ou_schase_slow
        ; chasing: far behind -> top speed, else 2.6 + random
        lda hstate
        cmp #ST_DEAD
        beq ou_schase_slow
        lda t1
        bmi ou_schase_near
        bne ou_schase_far
        lda t0
        cmp #56
        bcc ou_schase_near
ou_schase_far
        lda o_mx,x
        bne ou_schase_mx
        lda #64                 ; 4 px/tick + random up to 2
ou_schase_mx
        sta t2
        lda RANDOM
        and #31
        clc
        adc t2
        sta o_v,x
        jmp ou_schase_move
ou_schase_near
        lda t0                  ; very close: ease off
        cmp #36
        bcs ou_schase_n2
        lda #0                  ; wait there
        sta o_v,x
        jmp ou_schase_move
ou_schase_n2
        lda RANDOM
        and #7
        clc
        adc #42                 ; 2.6..3.1
        sta o_v,x
        jmp ou_schase_move
ou_schase_slow
        ; slow down; attack when close
        lda o_v,x
        lsr
        lsr
        lsr
        sta t2
        sec
        lda o_v,x
        sbc t2
        cmp #2
        bcs ou_schase_s1
        lda #0
ou_schase_s1
        sta o_v,x
        jsr hero_dx
        jsr abs16
        bne ou_schase_move
        lda t0
        cmp #31
        bcs ou_schase_move
        lda hstate
        cmp #ST_DEAD
        beq ou_schase_move
        lda sc_hero             ; not while a cutscene holds the hero
        bne ou_schase_move
        lda o_ph,x
        ora #2
        sta o_ph,x
        lda #0
        sta o_tm,x
        jsr snd_claws
        jmp ou_schase_x
ou_schase_move
        ldx oi
        lda o_v,x
        beq ou_schase_idle
        clc
        adc o_fx,x
        pha
        and #15
        sta o_fx,x
        pla
        lsr
        lsr
        lsr
        lsr
        jsr obj_move_x
        jsr chaser_ground
        lda #1
        jsr chaser_anim
        jmp ou_schase_x
ou_schase_idle
        jsr chaser_ground
        lda #0
        jsr chaser_anim
ou_schase_x
        jsr obj_anim
ou_schase_draw
        jmp obj_tick_r

; skin animation A (0 idle, 1 run, 2 attack)
chaser_anim
        ldx oi
        clc
        adc ob_skin,x
        jmp obj_set_anim

chaser_bite
        jsr hero_dx
        jsr abs16
        bne chaser_bite_x
        lda t0
        cmp #34
        bcs chaser_bite_x
        lda hstate
        cmp #ST_DEAD
        beq chaser_bite_x
        jsr snd_hurt
        lda #0
        sta henergy
        lda #1
        sta hud_dirty
        jmp hero_die
chaser_bite_x
        ldx oi
        rts

; keep chaser oi on the ground (the hero's ground test at its position)
chaser_ground
        ldx #9
chaser_ground_s
        lda hx0,x               ; save hx0..hy1 (and the bytes after them)
        sta cg_save,x
        dex
        bpl chaser_ground_s
        lda hlift
        sta cg_lift
        ldx oi
        lda ob_x0,x
        sta hx0
        lda ob_x1,x
        sta hx1
        lda ob_y0,x
        sta hy0
        lda ob_y1,x
        sta hy1
        jsr ground_check
        ldx oi
        bcc chaser_ground_f
        lda q0
        sta ob_y0,x
        lda q1
        sta ob_y1,x
        jmp chaser_ground_r
chaser_ground_f
        lda #6                  ; falling
        jsr obj_move_y
chaser_ground_r
        ldx #9
chaser_ground_l
        lda cg_save,x
        sta hx0,x
        dex
        bpl chaser_ground_l
        lda cg_lift
        sta hlift
        ldx oi
        rts
cg_save :10 dta 0
cg_lift dta 0
