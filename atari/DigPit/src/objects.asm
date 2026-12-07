; Level objects: gold boxes, exits, save points, enemies (spider, snake),
; triggers, lifts, triggered walls, pickable items, bullets.
; Object tables ob_* (from tools/assets.py) are indexed by a global object
; number; ob_x/ob_y is the anchor (bottom centre), ob_w/ob_h the box.

O_GONE  = 1                     ; o_st: not drawn, no logic
O_DEAD  = 2                     ;       dead body (last frame, no logic)
O_ON    = 4                     ;       switched on (triggers, lifts, walls)
O_SEEN  = 8                     ;       initialised once

o_st    = $c000+0*256
o_an    = $c000+1*256
o_fr    = $c000+2*256
o_ff    = $c000+3*256
o_fl    = $c000+4*256
o_tm    = $c000+5*256
o_dir   = $c000+6*256
o_dist  = $c000+7*256
o_ph    = $c000+8*256
o_ox0   = $c000+9*256
o_ox1   = $c000+10*256
o_oy0   = $c000+11*256
o_oy1   = $c000+12*256

oi      dta 0                   ; object being processed
oend    dta 0

henergy dta 3
hgold   dta 0                   ; gold boxes taken
hpistol dta 0                   ; have the pistol
hshells dta 0                   ; shotgun shells (0: no shotgun)
hweapon dta 0                   ; 0 pistol, 1 shotgun
rsx0    dta 0                   ; restart point
rsx1    dta 0
rsy0    dta 0
rsy1    dta 0
newlv   dta $ff                 ; level change request (level, enter point)
newep   dta 0

; ---------------------------------------------------------------- setup
obj_level_init
        lda #0
        sta nch
        ldx lvn
        lda lv_o0,x
        sta oi
        lda lv_o1,x
        sta oend
obj_level_init_l
        ldx oi
        cpx oend
        jcs obj_level_init_x
        lda #0
        sta o_fr,x
        sta o_ff,x
        sta o_fl,x
        sta o_tm,x
        sta o_ph,x
        sta o_dist,x
        lda #$ff
        sta o_an,x
        lda ob_t,x
        tay
        lda init_anim,y
        sta o_an,x
        lda o_st,x
        and #O_SEEN
        bne obj_level_init_s
        ; first visit: remember the start, switch on what starts on
        lda ob_x0,x
        sta o_ox0,x
        lda ob_x1,x
        sta o_ox1,x
        lda ob_y0,x
        sta o_oy0,x
        lda ob_y1,x
        sta o_oy1,x
        lda #O_SEEN
        sta o_st,x
        lda ob_t,x
        cmp #OT_TWALL
        bne obj_level_init_t
        lda ob_p2,x
        beq obj_level_init_s
        lda o_st,x
        ora #O_ON
        sta o_st,x
        jmp obj_level_init_s
obj_level_init_t
        cmp #OT_TRIGGER
        bne obj_level_init_i
        lda ob_p2,x
        and #4
        beq obj_level_init_s
        lda o_st,x
        ora #O_ON
        sta o_st,x
        jmp obj_level_init_s
obj_level_init_i
        cmp #OT_ITEM
        bne obj_level_init_s
        lda ob_p3,x             ; hidden until its signal
        beq obj_level_init_s
        lda o_st,x
        ora #O_GONE
        sta o_st,x
obj_level_init_s
        ; lifts start where they started
        lda ob_t,x
        cmp #OT_LIFT
        bne obj_level_init_w
        lda o_ox0,x
        sta ob_x0,x
        lda o_ox1,x
        sta ob_x1,x
        lda o_oy0,x
        sta ob_y0,x
        lda o_oy1,x
        sta ob_y1,x
        lda #60                 ; first move after a pause (as the original)
        sta o_tm,x
        lda #0
        sta o_ph,x
obj_level_init_w
        lda ob_t,x
        cmp #OT_TWALL
        bne obj_level_init_n
        jsr twall_apply
obj_level_init_n
        ldx oi
        jsr obj_init_extra
        ldx oi
        lda o_st,x
        and #O_DEAD
        beq obj_level_init_nx
        jsr obj_dead_frame
obj_level_init_nx
        inc oi
        jmp obj_level_init_l
obj_level_init_x
        lda #16
        sta light
        lda #$ff
        sta lite
        lda #0
        sta htorch
        jsr gold_count
        lda #0
        sta nbul
        lda #$ff
        sta hlift
        rts

; chasers, NPCs and checkpoints: reset at every level start
obj_init_extra
        lda ob_t,x
        cmp #OT_CHASER
        bne obj_init_extra_ch
        jmp chaser_init
obj_init_extra_ch
        cmp #OT_SCHASE
        bne obj_init_extra_n
        jsr chaser_home
        rts
obj_init_extra_n
        cmp #OT_STAIRS
        bne obj_init_extra_e
        jmp stairs_init
obj_init_extra_e
        cmp #OT_DESTR
        bne obj_init_extra_t
        jmp destr_init
obj_init_extra_t
        cmp #OT_EXPL
        bne obj_init_extra_n2
        lda #A_TNT_IDLE
        sta o_an,x
        rts
obj_init_extra_n2
        cmp #OT_NPC
        bne obj_init_extra_c
        lda ob_p0,x             ; a stone door: closed (first frame, held)
        beq obj_init_extra_x
        lda #A_DOOR_OFF
        sta o_an,x
        lda #$80
        sta o_ph,x
obj_init_extra_x
        rts
obj_init_extra_c
        rts

; chaser X back home, hidden and still
chaser_home
        lda o_ox0,x
        sta ob_x0,x
        lda o_ox1,x
        sta ob_x1,x
        lda o_oy0,x
        sta ob_y0,x
        lda o_oy1,x
        sta ob_y1,x
        lda o_st,x
        ora #O_GONE
        and #~O_ON
        sta o_st,x
        lda #1                  ; chasing (the original's default)
        sta o_ph,x
        lda #0
        sta o_v,x
        sta o_mx,x
        sta o_fx,x
        lda ob_skin,x
        sta o_an,x
        rts

; gold boxes in this level / taken
gold_count
        lda #0
        sta gold_tot
        sta gold_got
        ldx lvn
        lda lv_o0,x
        tax
gold_count_l
        cpx oend
        bcs gold_count_x
        lda ob_t,x
        cmp #OT_LOOT
        bne gold_count_n
        inc gold_tot
        lda o_st,x
        and #O_GONE
        beq gold_count_n
        inc gold_got
gold_count_n
        inx
        bne gold_count_l
gold_count_x
        lda #1
        sta hud_dirty
        rts

; the hero died: replay checkpoints that restart, chasers go home
obj_on_death
        ldx lvn
        lda lv_o0,x
        sta oi
obj_on_death_l
        ldx oi
        cpx oend
        bcs obj_on_death_x
        lda ob_t,x
        cmp #OT_CHECK
        bne obj_on_death_c
        lda ob_p1,x
        and #2
        beq obj_on_death_n
        lda #0
        sta o_ph,x
        sta o_tm,x
        beq obj_on_death_n
obj_on_death_c
        cmp #OT_NPCCP
        bne obj_on_death_s
        lda #0
        sta o_ph,x
        beq obj_on_death_n
obj_on_death_s
        cmp #OT_SCHASE
        bne obj_on_death_n
        jsr chaser_home
obj_on_death_n
        inc oi
        jmp obj_on_death_l
obj_on_death_x
        jmp script_reset

; first animation of each type ($ff none)
init_anim
        dta $ff,A_GOLDBOX,$ff,A_SP_IDLE,A_SN_IDLE,$ff,A_FIRE_IDLE,A_HTRIG_OFF
        dta A_LIFT,$ff,A_IT_TORCH,A_TSTAND_IDLE,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff,$ff

; dead body: last frame of its death animation
obj_dead_frame
        lda ob_t,x
        cmp #OT_SPIDER
        bne obj_dead_frame_s
        lda #A_SP_DIE
        bne obj_dead_frame_a
obj_dead_frame_s
        lda #A_SN_DIE
obj_dead_frame_a
        sta o_an,x
        tay
        lda anim_n,y
        sec
        sbc #1
        sta o_fr,x
        rts

; ---------------------------------------------------------------- per tick
obj_tick
        ldx lvn
        lda lv_o0,x
        sta oi
        lda lv_o1,x
        sta oend
obj_tick_l
        ldx oi
        cpx oend
        bcs obj_tick_x
        lda o_st,x
        and #O_GONE|O_DEAD
        bne obj_tick_n
        lda ob_t,x
        asl
        tay
        lda obj_upd+1,y
        pha
        lda obj_upd,y
        pha
        rts                     ; -> handler, which returns to obj_tick_r
obj_tick_r
obj_tick_n
        inc oi
        jmp obj_tick_l
obj_tick_x
        jmp bul_tick

obj_upd dta a(ou_none-1),a(ou_loot-1),a(ou_exit-1),a(ou_spider-1),a(ou_snake-1)
        dta a(ou_check-1),a(ou_save-1),a(ou_trig-1),a(ou_lift-1),a(ou_none-1)
        dta a(ou_stairs-1),a(ou_item-1),a(ou_tstand-1),a(ou_none-1),a(ou_portal-1)
        dta a(ou_npc-1),a(ou_schase-1),a(ou_chaser-1),a(ou_none-1),a(ou_npccp-1)
        dta a(ou_destr-1),a(ou_tnt-1)

ou_none jmp obj_tick_r

; generic: just animate
ou_anim jsr obj_anim
        jmp obj_tick_r

; --- gold box
ou_loot jsr obj_hit
        bcc ou_loot_x
        ldx oi
        lda o_st,x
        ora #O_GONE
        sta o_st,x
        inc hgold
        inc gold_got
        lda #1
        sta hud_dirty
        jsr snd_pickup
ou_loot_x
        jmp obj_tick_r

; --- exit
ou_exit lda hstate
        cmp #ST_DEAD
        beq ou_exit_x
        jsr obj_hit
        bcc ou_exit_x
        ldx oi
        lda ob_p0,x
        sta newlv
        lda ob_p1,x
        sta newep
ou_exit_x
        jmp obj_tick_r

; --- save point (fireplace): lights up and becomes the restart point
ou_save jsr obj_anim
        jsr obj_hit
        bcc ou_save_x
        ldx oi
        lda ob_x0,x
        sta rsx0
        lda ob_x1,x
        sta rsx1
        lda ob_y0,x
        sta rsy0
        lda ob_y1,x
        sta rsy1
        lda o_an,x
        cmp #A_FIRE_BURN
        beq ou_save_x
        lda #A_FIRE_BURN
        sta o_an,x
        jsr snd_save
ou_save_x
        jmp obj_tick_r

; --- pickable item
ou_item jsr obj_anim
        jsr obj_hit
        bcc ou_item_x
        ldx oi
        lda ob_p0,x
        cmp #2
        bne ou_item_1
        lda #1
        sta hpistol
        lda #0
        sta hweapon
        jmp ou_item_take
ou_item_1
        cmp #1
        bne ou_item_s
        lda #1                  ; torch: carried in the hand
        sta htorch
        jmp ou_item_take
ou_item_s
        cmp #3
        bne ou_item_x
        clc
        lda hshells
        adc ob_p1,x
        sta hshells
        lda #1
        sta hweapon
ou_item_take
        lda o_st,x
        ora #O_GONE
        sta o_st,x
        lda #1
        sta hud_dirty
        jsr snd_pickup
ou_item_x
        jmp obj_tick_r

; --- trigger: UP while touching it
ou_trig ldx oi
        lda ob_p2,x
        and #2
        ora #1
        tay                     ; image: hand / wall trigger, on / off
        lda o_st,x
        and #O_ON
        beq ou_trig_off
        lda trig_on,y
        bne ou_trig_img
ou_trig_off
        lda trig_off,y
ou_trig_img
        sta o_an,x
        lda ob_p2,x
        and #1
        bne ou_trig_x           ; bullet trigger
        lda joyp
        and #1
        beq ou_trig_x
        jsr obj_hit
        bcc ou_trig_x
        jsr trig_flip
ou_trig_x
        jmp obj_tick_r
trig_on  dta 0,A_HTRIG_ON,0,A_RTRIG_ON
trig_off dta 0,A_HTRIG_OFF,0,A_RTRIG_OFF

; switch trigger oi and send its signal
trig_flip
        ldx oi
        lda o_st,x
        eor #O_ON
        sta o_st,x
        jsr snd_trigger
        ldx oi
        lda o_st,x
        and #O_ON
        bne trig_flip_on
        lda ob_p1,x
        bne trig_flip_send
trig_flip_on
        lda ob_p0,x
trig_flip_send
        jmp signal

; ---------------------------------------------------------------- signals
; deliver signal A to the objects of this level
sig_id  dta 0
sig_i   dta 0
signal
        jeq signal_x
        sta sig_id
        jsr script_start
        lda sig_id
        lda oi
        pha
        ldx lvn
        lda lv_o0,x
        sta sig_i
signal_l
        ldx sig_i
        cpx oend
        jcs signal_done
        lda ob_t,x
        cmp #OT_LIFT
        bne signal_w
        lda ob_p0,x
        cmp sig_id
        jne signal_n
        lda o_st,x
        eor #O_ON
        sta o_st,x
        jmp signal_n
signal_w
        cmp #OT_TWALL
        bne signal_it
        lda ob_p0,x
        cmp sig_id
        bne signal_w2
        lda o_st,x
        ora #O_ON
        sta o_st,x
        jsr twall_apply
        jmp signal_n
signal_w2
        lda ob_p1,x
        cmp sig_id
        bne signal_n
        lda o_st,x
        and #~O_ON
        sta o_st,x
        jsr twall_apply
        jmp signal_n
signal_it
        cmp #OT_STAIRS
        bne signal_it2
        lda ob_p0,x
        cmp sig_id
        bne signal_n
        lda o_st,x
        and #O_ON
        bne signal_n
        lda o_st,x
        ora #O_ON
        sta o_st,x
        lda #0
        sta o_fr,x
        lda #$80
        sta o_ph,x
        jsr stairs_cell
        jsr snd_lift
        lda #75
        sta camtime
        lda sig_i
        sta camobj
        jmp signal_n
signal_it2
        cmp #OT_ITEM
        bne signal_n
        lda ob_p2,x
        cmp sig_id
        bne signal_n
        lda o_st,x
        and #~O_GONE
        sta o_st,x
signal_n
        inc sig_i
        jmp signal_l
signal_done
        pla
        sta oi
signal_x
        rts

; triggered wall X: its cells become solid (on) or free (off)
twall_apply
        lda ob_p3,x
        cmp #1
        bne twall_apply_x       ; (zones are not walls)
        stx t6
        ; cell range: x from (ax - w/2) to (ax + w/2 - 1), y from ay-h to ay-1
        lda ob_w,x
        lsr
        sta t4
        sec
        lda ob_x0,x
        sbc t4
        sta t0
        lda ob_x1,x
        sbc #0
        sta t1
        sec
        lda ob_y0,x
        sbc ob_h,x
        sta t2
        lda ob_y1,x
        sbc #0
        sta t3
        jsr twall_cell
        ldx t6
        sec
        lda ob_y0,x
        sbc #1
        sta t2
        lda ob_y1,x
        sbc #0
        sta t3
        jsr twall_cell
twall_apply_x
        ldx t6
        rts
twall_cell
        jsr tag_at
        ldx t6
        lda o_st,x
        and #O_ON
        beq twall_cell_off
        lda #T_SOLID
        bne twall_cell_s
twall_cell_off
        lda #0
twall_cell_s
        ldy #0
        sta (p1),y
        rts

; ---------------------------------------------------------------- stairs
; LiftStairs: rise when their signal comes; the cell becomes a slope
stairs_init
        lda #A_STAIRS
        ldy ob_p1,x
        bne stairs_init_r
        lda #A_STAIRS_L
stairs_init_r
        sta o_an,x
        lda o_st,x
        and #O_ON
        beq stairs_init_x
        tay                     ; risen before: last frame and the slope
        ldy o_an,x
        lda anim_n,y
        sec
        sbc #1
        sta o_fr,x
        lda #$80
        sta o_ph,x
        jmp stairs_cell
stairs_init_x
        rts

; slope (tag 5 rising right, 4 rising left) in the cell of stairs X
stairs_cell
        stx t6
        sec
        lda ob_x0,x
        sbc #16
        sta t0
        lda ob_x1,x
        sbc #0
        sta t1
        sec
        lda ob_y0,x
        sbc #1
        sta t2
        lda ob_y1,x
        sbc #0
        sta t3
        jsr tag_at
        ldx t6
        lda #4
        ldy ob_p1,x
        beq stairs_cell_s
        lda #5
stairs_cell_s
        ldy #0
        sta (p1),y
        rts

ou_stairs
        ldx oi
        lda o_st,x
        and #O_ON
        beq ou_stairs_x
        jmp ou_npc
ou_stairs_x
        jmp obj_tick_r

; ---------------------------------------------------------------- TNT
; shot: burns for 60 ticks, then explodes and breaks the wooden walls
; within 100 px
ou_tnt
        ldx oi
        lda o_ph,x
        beq ou_tnt_x
        cmp #2
        beq ou_tnt_boom
        jsr obj_anim
        ldx oi
        dec o_tm,x
        bne ou_tnt_x
        lda #2
        sta o_ph,x
        lda #A_EXPLODE
        jsr obj_set_anim
        jsr snd_explode
        jsr tnt_break
        jmp obj_tick_r
ou_tnt_boom
        ; the explosion plays once, then the TNT is gone
        ldy o_an,x
        lda o_fr,x
        clc
        adc #1
        cmp anim_n,y
        bcc ou_tnt_a
        lda o_st,x
        ora #O_GONE
        sta o_st,x
        jmp obj_tick_r
ou_tnt_a
        jsr obj_anim
ou_tnt_x
        jmp obj_tick_r

tnt_break
        ldx lvn
        lda lv_o0,x
        sta t6
tnt_break_l
        ldx t6
        cpx oend
        bcs tnt_break_x
        lda ob_t,x
        cmp #OT_DESTR
        bne tnt_break_n
        ; |x - tnt x| < 100
        ldy oi
        sec
        lda ob_x0,x
        sbc ob_x0,y
        sta t0
        lda ob_x1,x
        sbc ob_x1,y
        sta t1
        jsr abs16
        bne tnt_break_n
        lda t0
        cmp #100
        bcs tnt_break_n
        ldx t6
        lda o_st,x
        ora #O_ON
        sta o_st,x
        lda #$80
        sta o_ph,x
        lda #0
        sta o_fr,x
        sta o_ff,x
        jsr destr_cells
tnt_break_n
        inc t6
        jmp tnt_break_l
tnt_break_x
        rts

; wooden wall: solid until broken (O_ON)
destr_init
        lda #A_WOOD
        sta o_an,x
        lda o_st,x
        and #O_ON
        beq destr_init_w
        ldy #A_WOOD             ; broken before: last frame
        lda anim_n,y
        sec
        sbc #1
        sta o_fr,x
        lda #$80
        sta o_ph,x
destr_init_w
        jmp destr_cells

; its column of cells (the anchor's column, the two cells above the
; anchor's row): solid, or free when broken
destr_cells
        stx t5
        lda #1
        sta t4
destr_cells_l
        ldx t5
        lda ob_x0,x
        sta t0
        lda ob_x1,x
        sta t1
        lda t4
        asl
        asl
        asl
        asl
        asl                     ; 32 or 64 px up
        sta t2
        sec
        lda ob_y0,x
        sbc t2
        sta t2
        lda ob_y1,x
        sbc #0
        sta t3
        jsr tag_at
        ldx t5
        lda o_st,x
        and #O_ON
        bne destr_cells_free
        lda #T_SOLID
        bne destr_cells_s
destr_cells_free
        lda #0
destr_cells_s
        ldy #0
        sta (p1),y
        inc t4
        lda t4
        cmp #3
        bcc destr_cells_l
        ldx t5
        rts

ou_destr
        ldx oi
        lda o_st,x
        and #O_ON
        beq ou_destr_x
        jmp ou_npc
ou_destr_x
        jmp obj_tick_r

; ---------------------------------------------------------------- light
; light 0..16: the dark portals fade it across their width as the hero
; walks through; a carried torch and burning stands near the hero light
; him up.  The level palette is dimmed to match.
light   dta 16                  ; level light
lite    dta $ff                 ; light shown (palette)
htorch  dta 0                   ; carrying a torch
nearfire dta 0                  ; a burning stand is close (this tick)

; torch stand: lit by touching it with a torch
ou_tstand
        jsr obj_anim
        ldx oi
        lda o_st,x
        and #O_ON
        bne ou_tstand_lit
        lda htorch
        beq ou_tstand_x
        jsr obj_hit
        bcc ou_tstand_x
        ldx oi
        lda o_st,x
        ora #O_ON
        sta o_st,x
        lda #A_TSTAND_BURN
        jsr obj_set_anim
        jsr snd_fire
        jmp obj_tick_r
ou_tstand_lit
        lda #A_TSTAND_BURN
        jsr obj_set_anim
        ; near (|dx| < 112, |dy| < 96): light
        jsr hero_dx
        jsr abs16
        bne ou_tstand_x
        lda t0
        cmp #112
        bcs ou_tstand_x
        ldx oi
        sec
        lda hy0
        sbc ob_y0,x
        sta t0
        lda hy1
        sbc ob_y1,x
        sta t1
        jsr abs16
        bne ou_tstand_x
        lda t0
        cmp #96
        bcs ou_tstand_x
        inc nearfire
ou_tstand_x
        jmp obj_tick_r

; dark portal: light = fraction of its width the hero has crossed
ou_portal
        ldx oi
        lda ob_w,x
        lsr
        sta t4
        ; dx = hx - (ax - w/2), 0 <= dx < w
        sec
        lda ob_x0,x
        sbc t4
        sta t2
        lda ob_x1,x
        sbc #0
        sta t3
        sec
        lda hx0
        sbc t2
        sta t0
        lda hx1
        sbc t3
        bne ou_portal_x
        lda t0
        cmp ob_w,x
        bcs ou_portal_x
        ; vertically near: ay - h - 40 <= hy <= ay + 8
        sec
        lda hy0
        sbc ob_y0,x
        sta t2
        lda hy1
        sbc ob_y1,x
        bpl ou_portal_dn
        cmp #$ff
        bne ou_portal_x
        lda t2
        clc
        adc ob_h,x
        bcs ou_portal_in
        cmp #$d8                ; -40
        bcc ou_portal_x
        bcs ou_portal_in
ou_portal_dn
        bne ou_portal_x
        lda t2
        cmp #9
        bcs ou_portal_x
ou_portal_in
        ; q = dx * 16 / w
        lda t0
        sta t2
        lda #0
        sta t3
        ldy #4
ou_portal_m
        asl t2
        rol t3
        dey
        bne ou_portal_m
        ldy #0
ou_portal_d
        sec
        lda t2
        sbc ob_w,x
        sta t4
        lda t3
        sbc #0
        bcc ou_portal_q
        sta t3
        lda t4
        sta t2
        iny
        bne ou_portal_d
ou_portal_q
        tya                     ; 0..16 across
        ldy ob_p0,x
        beq ou_portal_up
        eor #$ff                ; to the right: darker
        sec
        adc #16
ou_portal_up
        cmp ob_p1,x             ; not below the minimum
        bcs ou_portal_s
        lda ob_p1,x
ou_portal_s
        sta light
ou_portal_x
        jmp obj_tick_r

; set the palette for the light the hero sees (after the objects' tick)
light_update
        lda light
        ldx htorch
        beq light_update_f
        cmp #11
        bcs light_update_f
        lda #11
light_update_f
        ldx nearfire
        beq light_update_n
        cmp #14
        bcs light_update_n
        lda #14
light_update_n
        ldx #0
        stx nearfire
        cmp lite
        beq light_update_x
        sta lite
        ; colours: dim_<palette> + light * NDIM*3
        sta t0
        ldx lvn
        ldy lv_pal,x
        lda dim_lo,y
        sta p1
        lda dim_hi,y
        sta p1+1
        ldx t0
        beq light_update_c
light_update_m
        clc
        lda p1
        adc #NDIM*3
        sta p1
        bcc light_update_m1
        inc p1+1
light_update_m1
        dex
        bne light_update_m
light_update_c
        lda #1
        ldy #VB_PSEL
        sta (VB),y
        ldx #0
        stx t1
light_update_l
        lda dim_idx,x
        ldy #VB_CSEL
        sta (VB),y
        ldy t1
        lda (p1),y
        ldy #VB_CR
        sta (VB),y
        inc t1
        ldy t1
        lda (p1),y
        ldy #VB_CG
        sta (VB),y
        inc t1
        ldy t1
        lda (p1),y
        ldy #VB_CB
        sta (VB),y
        inc t1
        inx
        cpx #NDIM
        bcc light_update_l
light_update_x
        rts

; ---------------------------------------------------------------- lift
; moves between its start and start + (Hdist, -Vdist) (or + Vdist when it
; starts at the bottom... as the original: atBottom moves up), 3 px/tick,
; waiting 60 ticks at each end while switched on
ou_lift
        ldx oi
        lda o_st,x
        and #O_ON
        jeq ou_lift_x
        lda o_tm,x
        beq ou_lift_mv
        dec o_tm,x
        jne ou_lift_x
        jsr snd_lift
        ldx oi
ou_lift_mv
        ; target: phase 0 -> away, 1 -> back to the start
        lda #0
        sta lift_dx
        sta lift_dy
        lda ob_p1,x             ; horizontal distance
        beq ou_lift_v
        jsr lift_off_x          ; t0 = |x - start|
        lda o_ph,x
        bne ou_lift_hb
        lda t0
        cmp ob_p1,x
        bcs ou_lift_v
        lda #3                  ; away: right, or left when atRight
        jsr lift_hsign
        jmp ou_lift_v
ou_lift_hb
        lda t0
        beq ou_lift_v
        lda #-3
        jsr lift_hsign
ou_lift_v
        lda ob_p2,x
        beq ou_lift_go
        jsr lift_off_y
        lda o_ph,x
        bne ou_lift_vb
        lda t0
        cmp ob_p2,x
        bcs ou_lift_go
        lda #-3                 ; away: up, or down when not atBottom
        jsr lift_vsign
        jmp ou_lift_go
ou_lift_vb
        lda t0
        beq ou_lift_go
        lda #3
        jsr lift_vsign
ou_lift_go
        lda lift_dx
        ora lift_dy
        bne ou_lift_move
        ; arrived: wait, then go the other way
        lda o_ph,x
        eor #1
        sta o_ph,x
        lda #60
        sta o_tm,x
        jmp ou_lift_x
ou_lift_move
        lda lift_dx
        jsr obj_move_x
        lda lift_dy
        jsr obj_move_y
        ; carry the hero
        cpx hlift
        bne ou_lift_x
        lda lift_dx
        ldx #0
        jsr move_x
        lda lift_dy
        sta t0
        lda #0
        bit t0
        bpl ou_lift_hy
        lda #$ff
ou_lift_hy
        sta t1
        clc
        lda hy0
        adc t0
        sta hy0
        lda hy1
        adc t1
        sta hy1
ou_lift_x
        jmp obj_tick_r
lift_dx dta 0
lift_dy dta 0
; A = +/-3 for "away"; flipped when the lift starts at the right
lift_hsign
        ldy ob_p3,x
        sta lift_dx
        tya
        and #2
        beq lift_hsign_x
        lda #0
        sec
        sbc lift_dx
        sta lift_dx
lift_hsign_x
        rts
; A = -3 for "away" (up); flipped when the lift does not start at the bottom
lift_vsign
        sta lift_dy
        lda ob_p3,x
        and #1
        bne lift_vsign_x
        lda #0
        sec
        sbc lift_dy
        sta lift_dy
lift_vsign_x
        rts
; t0 = |x - start x| (low byte), |y - start y|
lift_off_x
        sec
        lda ob_x0,x
        sbc o_ox0,x
        jmp lift_abs
lift_off_y
        sec
        lda ob_y0,x
        sbc o_oy0,x
lift_abs
        bpl lift_abs_p
        eor #$ff
        clc
        adc #1
lift_abs_p
        sta t0
        rts

; is the hero standing on a lift?  C=1: ground q0/q1 (lift top)
lift_ground
        lda #$ff
        sta hlift
        ldx lvn
        lda lv_o0,x
        sta t4
        lda lv_o1,x
        sta t5
lift_ground_l
        ldx t4
        cpx t5
        bcs lift_ground_no
        lda ob_t,x
        cmp #OT_LIFT
        bne lift_ground_n
        ; |hx - ax| < 18
        sec
        lda hx0
        sbc ob_x0,x
        sta t0
        lda hx1
        sbc ob_x1,x
        sta t1
        jsr abs16
        bne lift_ground_n
        lda t0
        cmp #24
        bcs lift_ground_n
        ; top = ay - 8; feet within -6..+10 of it
        sec
        lda ob_y0,x
        sbc #8
        sta q0
        lda ob_y1,x
        sbc #0
        sta q1
        sec
        lda hy0
        sbc q0
        sta t0
        lda hy1
        sbc q1
        bmi lift_ground_a
        bne lift_ground_n
        lda t0
        cmp #7
        bcs lift_ground_n
        bcc lift_ground_y
lift_ground_a
        cmp #$ff
        bne lift_ground_n
        lda t0
        cmp #$f6
        bcc lift_ground_n
lift_ground_y
        stx hlift
        sec
        rts
lift_ground_n
        inc t4
        jmp lift_ground_l
lift_ground_no
        clc
        rts

; t0/t1 = |t0/t1| ; A = high byte, Z set if < 256
abs16
        lda t1
        bpl abs16_p
        sec
        lda #0
        sbc t0
        sta t0
        lda #0
        sbc t1
        sta t1
abs16_p
        lda t1
        rts

; ---------------------------------------------------------------- spider
; walks in its zone; comes for the hero on its level; bites (9 ticks, hit
; at 3); shot: dies; a slide knocks it on its back for 52 ticks
SP_ZX0  = ob_p0
ou_spider
        ldx oi
        lda o_ph,x
        beq ou_spider_1
        ; on its back
        inc o_ph,x
        lda o_ph,x
        ldy #A_SP_ONTOPS
        cmp #7
        bcc ou_spider_ph
        ldy #A_SP_ONTOPL
        cmp #41
        bcc ou_spider_ph
        ldy #A_SP_ONTOPE
        cmp #52
        bcc ou_spider_ph
        lda #0
        sta o_ph,x
        ldy #A_SP_IDLE
ou_spider_ph
        tya
        jsr obj_set_anim
        jsr obj_anim
        jmp obj_tick_r
ou_spider_1
        jsr enemy_attack
        jcs ou_spider_a
        ; hero on my level and in my zone?
        jsr hero_near_y
        bcc ou_spider_wander
        jsr hero_in_zone
        bcc ou_spider_wander
        jsr hero_dx
        jsr abs16
        bne ou_spider_go
        lda t0
        cmp #15
        bcs ou_spider_go
        ; close: sliding into it knocks it over, else bite
        lda hslide
        cmp #3
        bcc ou_spider_bite
        cmp #20
        bcs ou_spider_bite
        ldx oi
        lda #1
        sta o_ph,x
        jsr snd_spider_flip
        jmp obj_tick_r
ou_spider_bite
        jsr enemy_bite
        jmp obj_tick_r
ou_spider_go
        ; walk towards the hero
        ldx oi
        lda hx1
        cmp ob_x1,x
        bne ou_spider_g1
        lda hx0
        cmp ob_x0,x
ou_spider_g1
        lda #0
        bcs ou_spider_g2
        lda #1
ou_spider_g2
        sta o_dir,x
        jsr spider_walk
        jmp obj_tick_r
ou_spider_wander
        ldx oi
        lda o_dist,x
        beq ou_spider_w1
        dec o_dist,x
        jsr spider_walk
        jmp obj_tick_r
ou_spider_w1
        lda RANDOM
        cmp #3
        bcs ou_spider_idle
        lda RANDOM
        and #1
        sta o_dir,x
        lda RANDOM
        and #63
        adc #20
        sta o_dist,x
ou_spider_idle
        lda #A_SP_IDLE
        jsr obj_set_anim
ou_spider_a
        jsr obj_anim
        jmp obj_tick_r

; 2 px/tick in o_dir, kept inside the zone
spider_walk
        ldx oi
        lda o_dir,x
        sta o_fl,x
        bne spider_walk_l
        ; right: x + 2 < zx1 - 10
        sec
        lda ob_p2,x
        sbc #12
        sta t0
        lda ob_p3,x
        sbc #0
        sta t1
        lda ob_x0,x
        cmp t0
        lda ob_x1,x
        sbc t1
        bcs spider_walk_turn
        lda #2
        bne spider_walk_m
spider_walk_l
        clc
        lda ob_p0,x
        adc #12
        sta t0
        lda ob_p1,x
        adc #0
        sta t1
        lda t0
        cmp ob_x0,x
        lda t1
        sbc ob_x1,x
        bcs spider_walk_turn
        lda #-2
spider_walk_m
        jsr obj_move_x
        lda #A_SP_WALK
        jsr obj_set_anim
        jmp obj_anim
spider_walk_turn
        lda o_dir,x
        eor #1
        sta o_dir,x
        lda #0
        sta o_dist,x
        lda #A_SP_IDLE
        jsr obj_set_anim
        jmp obj_anim

; ---------------------------------------------------------------- snake
ou_snake
        jsr enemy_attack
        bcs ou_snake_x
        jsr hero_near_y
        bcc ou_snake_i
        jsr hero_dx
        jsr abs16
        bne ou_snake_i
        lda t0
        cmp #15
        bcs ou_snake_i
        jsr enemy_bite
        jmp obj_tick_r
ou_snake_i
        ldx oi
        lda #A_SN_IDLE
        jsr obj_set_anim
        jsr obj_anim
ou_snake_x
        jmp obj_tick_r

; --- shared enemy logic
; attack in progress?  (o_tm counts 9..1; the bite lands at 3)  C=1 busy
enemy_attack
        ldx oi
        lda o_tm,x
        beq enemy_attack_no
        dec o_tm,x
        lda o_tm,x
        cmp #3
        bne enemy_attack_a
        ; still close in front?
        jsr hero_near_y
        bcc enemy_attack_a
        jsr hero_dx
        jsr abs16
        bne enemy_attack_a
        lda t0
        cmp #20
        bcs enemy_attack_a
        jsr hero_hit
enemy_attack_a
        jsr obj_anim
        sec
        rts
enemy_attack_no
        clc
        rts

; start a bite facing the hero
enemy_bite
        ldx oi
        lda #9
        sta o_tm,x
        jsr hero_dx             ; hero left of me -> face left
        lda t1
        bmi enemy_bite_l
        lda #0
        beq enemy_bite_f
enemy_bite_l
        lda #1
enemy_bite_f
        sta o_fl,x
        sta o_dir,x
        lda ob_t,x
        cmp #OT_SPIDER
        bne enemy_bite_s
        lda #A_SP_ATTACK
        bne enemy_bite_a
enemy_bite_s
        lda #A_SN_ATTACK
enemy_bite_a
        jsr obj_set_anim
        jmp snd_claws

; enemy X shot: dies (the shotgun blows a spider apart)
enemy_kill
        lda o_st,x
        ora #O_DEAD
        sta o_st,x
        stx t6
        jsr snd_enemy_die
        ldx t6
        jmp obj_dead_frame

; |hy - oy| < 5 and the hero alive?  C=1
hero_near_y
        lda hstate
        cmp #ST_DEAD
        beq hero_near_y_n
        ldx oi
        sec
        lda hy0
        sbc ob_y0,x
        sta t0
        lda hy1
        sbc ob_y1,x
        sta t1
        jsr abs16
        bne hero_near_y_n
        lda t0
        cmp #5
        bcs hero_near_y_n
        sec
        rts
hero_near_y_n
        clc
        rts

; hero x inside this object's zone (p0p1 .. p2p3)?  C=1
hero_in_zone
        ldx oi
        lda hx0
        cmp ob_p0,x
        lda hx1
        sbc ob_p1,x
        bcc hero_in_zone_n
        lda ob_p2,x
        cmp hx0
        lda ob_p3,x
        sbc hx1
        bcc hero_in_zone_n
        sec
        rts
hero_in_zone_n
        clc
        rts

; t0/t1 = hx - ox (signed)
hero_dx
        ldx oi
        sec
        lda hx0
        sbc ob_x0,x
        sta t0
        lda hx1
        sbc ob_x1,x
        sta t1
        rts

; the hero is bitten
hero_hit
        lda hstate
        cmp #ST_DEAD
        beq hero_hit_x
        jsr snd_hurt
        lda #1
        sta hud_dirty
        dec henergy
        bne hero_hit_x
        jmp hero_die
hero_hit_x
        rts

; ---------------------------------------------------------------- helpers
; hero box (hx-14..hx+14, hy-31..hy) overlaps object oi's box?  C=1
obj_hit
        lda hstate
        cmp #ST_DEAD
        beq obj_hit_n
        ldx oi
        ; |hx - ax| < 14 + w/2
        jsr hero_dx
        jsr abs16
        bne obj_hit_n
        lda ob_w,x
        lsr
        clc
        adc #14
        cmp t0
        bcc obj_hit_n
        beq obj_hit_n
        ; -h < hy - ay < 31
        sec
        lda hy0
        sbc ob_y0,x
        sta t0
        lda hy1
        sbc ob_y1,x
        sta t1
        bmi obj_hit_neg
        bne obj_hit_n
        lda t0
        cmp #31
        bcs obj_hit_n
        sec
        rts
obj_hit_neg
        cmp #$ff
        bne obj_hit_n
        lda #0
        sec
        sbc t0                  ; -(hy-ay)
        cmp ob_h,x
        bcs obj_hit_n
        sec
        rts
obj_hit_n
        clc
        rts

; animation A for object oi (restarts when it changes)
obj_set_anim
        ldx oi
        cmp o_an,x
        beq obj_set_anim_x
        sta o_an,x
        lda #0
        sta o_fr,x
        sta o_ff,x
obj_set_anim_x
        rts

; advance object oi's animation at 15 fps (loops; death anims hold)
obj_anim
        ldx oi
        ldy o_an,x
        cpy #$ff
        beq obj_anim_x
        clc
        lda o_ff,x
        adc #154
        sta o_ff,x
        bcc obj_anim_x
        inc o_fr,x
        lda o_fr,x
        cmp anim_n,y
        bcc obj_anim_x
        lda #0
        sta o_fr,x
obj_anim_x
        rts

; x += A (signed), y += A (signed) for object X
obj_move_x
        sta lift_sgn
        clc
        adc ob_x0,x
        sta ob_x0,x
        lda ob_x1,x
        adc #0
        sta ob_x1,x
        lda lift_sgn
        bpl obj_move_x_x
        dec ob_x1,x
obj_move_x_x
        rts
obj_move_y
        sta lift_sgn
        clc
        adc ob_y0,x
        sta ob_y0,x
        lda ob_y1,x
        adc #0
        sta ob_y1,x
        lda lift_sgn
        bpl obj_move_y_x
        dec ob_y1,x
obj_move_y_x
        rts
lift_sgn dta 0

; ---------------------------------------------------------------- drawing
obj_draw
        ldx lvn
        lda lv_o0,x
        sta oi
        lda lv_o1,x
        sta oend
obj_draw_l
        ldx oi
        cpx oend
        jcs obj_draw_x
        lda o_st,x
        and #O_GONE
        bne obj_draw_n
        lda o_an,x
        cmp #$ff
        beq obj_draw_n
        ; near the view?  |ax - camx - 160| < 224, |ay - camy - 108| < 160
        sec
        lda ob_x0,x
        sbc camx0
        sta sx0
        lda ob_x1,x
        sbc camx1
        sta sx1
        sec
        lda sx0
        sbc #160
        sta t0
        lda sx1
        sbc #0
        sta t1
        jsr abs16
        bne obj_draw_n
        lda t0
        cmp #224
        bcs obj_draw_n
        sec
        lda ob_y0,x
        sbc camy0
        sta sy0
        lda ob_y1,x
        sbc camy1
        sta sy1
        sec
        lda sy0
        sbc #108
        sta t0
        lda sy1
        sbc #0
        sta t1
        jsr abs16
        bne obj_draw_n
        lda t0
        cmp #170
        bcs obj_draw_n
        ldx oi
        ldy o_an,x
        clc
        lda anim_lo,y
        adc o_fr,x
        sta img0
        lda anim_hi,y
        adc #0
        sta img1
        lda o_fl,x
        sta flip
        jsr img_screen
obj_draw_n
        inc oi
        jmp obj_draw_l
obj_draw_x
        jmp bul_draw

; ---------------------------------------------------------------- bullets
MAXBUL    = 3
nbul    dta 0
b_x0    :MAXBUL dta 0
b_x1    :MAXBUL dta 0
b_y0    :MAXBUL dta 0
b_y1    :MAXBUL dta 0
b_dir   :MAXBUL dta 0             ; 0 right, 1 left
b_on    :MAXBUL dta 0             ; 0 free, 1 pistol, 2 shotgun
bi      dta 0

; fire from the hero (A = 1 pistol, 2 shotgun)
bul_fire
        ldy #MAXBUL-1
bul_fire_l
        ldx b_on,y
        beq bul_fire_f
        dey
        bpl bul_fire_l
        rts
bul_fire_f
        sta b_on,y
        lda hflip
        sta b_dir,y
        lda hx0
        sta b_x0,y
        lda hx1
        sta b_x1,y
        sec
        lda hy0
        sbc #20
        sta b_y0,y
        lda hy1
        sbc #0
        sta b_y1,y
        jmp snd_shot

bul_tick
        lda #0
        sta bi
bul_tick_l
        ldy bi
        lda b_on,y
        beq bul_tick_n
        ; pistol 30 px/tick, shotgun 20: two steps
        ldx #15
        cmp #1
        beq bul_tick_s
        ldx #10
bul_tick_s
        stx t5
        lda #2
        sta t4
bul_tick_st
        ldy bi
        lda b_dir,y
        bne bul_tick_left
        clc
        lda b_x0,y
        adc t5
        sta b_x0,y
        bcc bul_tick_c
        lda b_x1,y
        adc #0
        sta b_x1,y
        jmp bul_tick_c
bul_tick_left
        sec
        lda b_x0,y
        sbc t5
        sta b_x0,y
        bcs bul_tick_c
        lda b_x1,y
        sbc #0
        sta b_x1,y
bul_tick_c
        jsr bul_check
        ldy bi
        lda b_on,y
        beq bul_tick_n
        dec t4
        bne bul_tick_st
bul_tick_n
        inc bi
        lda bi
        cmp #MAXBUL
        bcc bul_tick_l
        rts

; bullet bi: walls, off screen, enemies, bullet triggers
bul_check
        ldy bi
        lda b_x0,y
        sta t0
        lda b_x1,y
        sta t1
        lda b_y0,y
        sta t2
        lda b_y1,y
        sta t3
        jsr tag_at
        cmp #T_SOLID
        jeq bul_check_off
        cmp #4
        jeq bul_check_off
        cmp #5
        jeq bul_check_off
        ; off the view?
        ldy bi
        sec
        lda b_x0,y
        sbc camx0
        sta t0
        lda b_x1,y
        sbc camx1
        bmi bul_check_off
        cmp #2
        bcs bul_check_off
        ; objects
        ldx lvn
        lda lv_o0,x
        sta t6
bul_check_o
        ldx t6
        cpx oend
        bcs bul_check_x
        lda o_st,x
        and #O_GONE|O_DEAD
        bne bul_check_on
        lda ob_t,x
        cmp #OT_SPIDER
        beq bul_check_e
        cmp #OT_SNAKE
        beq bul_check_e
        cmp #OT_CHASER
        beq bul_check_e
        cmp #OT_EXPL
        beq bul_check_e
        cmp #OT_TRIGGER
        bne bul_check_on
        lda ob_p2,x
        and #1
        beq bul_check_on
bul_check_e
        jsr bul_hits
        bcc bul_check_on
        ldx t6
        lda ob_t,x
        cmp #OT_TRIGGER
        bne bul_check_k
        stx oi
        jsr trig_flip
        jmp bul_check_off
bul_check_k
        cmp #OT_EXPL
        bne bul_check_k1
        lda o_ph,x              ; TNT: lit
        bne bul_check_off
        lda #1
        sta o_ph,x
        lda #60
        sta o_tm,x
        lda #A_TNT_FIRED
        sta o_an,x
        jmp bul_check_off
bul_check_k1
        cmp #OT_CHASER
        bne bul_check_k2
        jsr chaser_shot
        jmp bul_check_off
bul_check_k2
        jsr enemy_kill
bul_check_off
        ldy bi
        lda #0
        sta b_on,y
bul_check_x
        rts
bul_check_on
        inc t6
        jmp bul_check_o

; bullet bi inside the box of object X?  C=1
bul_hits
        ldy bi
        sec
        lda b_x0,y
        sbc ob_x0,x
        sta t0
        lda b_x1,y
        sbc ob_x1,x
        sta t1
        jsr abs16
        bne bul_hits_n
        lda ob_w,x
        lsr
        clc
        adc #6
        cmp t0
        bcc bul_hits_n
        ; ay - h <= by <= ay
        ldy bi
        sec
        lda ob_y0,x
        sbc b_y0,y
        sta t0
        lda ob_y1,x
        sbc b_y1,y
        bne bul_hits_n
        lda t0
        cmp ob_h,x
        bcs bul_hits_n
        sec
        rts
bul_hits_n
        clc
        rts

bul_draw
        lda #0
        sta bi
bul_draw_l
        ldy bi
        lda b_on,y
        beq bul_draw_n
        ldx #A_BUL_P
        cmp #1
        beq bul_draw_a
        ldx #A_BUL_S
bul_draw_a
        lda anim_lo,x
        sta img0
        lda anim_hi,x
        sta img1
        lda b_dir,y
        sta flip
        sec
        lda b_x0,y
        sbc camx0
        sta sx0
        lda b_x1,y
        sbc camx1
        sta sx1
        clc                     ; the image's anchor is its bottom
        lda b_y0,y
        adc #2
        sta sy0
        lda b_y1,y
        adc #0
        sta sy1
        sec
        lda sy0
        sbc camy0
        sta sy0
        lda sy1
        sbc camy1
        sta sy1
        jsr img_screen
bul_draw_n
        inc bi
        lda bi
        cmp #MAXBUL
        bcc bul_draw_l
        rts
