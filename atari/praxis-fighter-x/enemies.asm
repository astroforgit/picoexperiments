; Encounter positions are signed screen coordinates with four fractional bits.
brake_ptr=$96
scroll_cart
 lda #0
 sta scrolled
 lda world
 ora world+1
 beq scroll_done
 lda world+1
 cmp #6
 bne scroll_regular
 lda world
 cmp #128
 bne scroll_regular
 lda midboss_down
 bne scroll_regular
 lda #192
 sta world
scroll_regular
 lda world+1
 bne scroll_speed
 lda world
 cmp #64
 bne scroll_speed
 lda #192
 sta world
scroll_speed
 lda #85
 ldy world+1
 cpy #6
 bne scroll_rate
 ldy world
 cpy #128
 bcc scroll_rate
 cpy #234
 bcs scroll_rate
 lda #255
scroll_rate
 clc
 adc scroll_frac
 sta scroll_frac
 bcc scroll_done
 lda world
 bne scroll_low
 dec world+1
scroll_low
 dec world
 inc scrolled
scroll_done rts

init_actor
 ldy spawn_profile
 jsr config_actor
 lda #255
 sta parent_slot,x
 lda enx,x
 sta origin_x,x
 mwa #entry_dx_hi ptr
 jsr event_byte
 sta spawn_sign
 mwa #entry_dx ptr
 jsr event_byte
 tay
 clc
 adc enx,x
 sta enx,x
 lda spawn_sign
 adc #0
 sta pos_xhi,x
 mwa #entry_dy_hi ptr
 jsr event_byte
 sta spawn_sign
 mwa #entry_dy ptr
 jsr event_byte
 tay
 clc
 adc #1
 sta eny,x
 sta origin_y,x
 lda spawn_sign
 adc #0
 sta pos_yhi,x
 sta origin_yhi,x
build_children
 stx root_slot
 lda #0
 sta child_index
init_children
 ldx root_slot
 ldy cfg,x
 ldx child_index
 cpx #0
 bne child_config_1
 lda cfg_cx1,y
 sta new_cx
 lda cfg_cy1,y
 sta new_cy
 lda cfg_child1,y
 jmp child_configured
child_config_1
 cpx #1
 bne child_config_2
 lda cfg_cx2,y
 sta new_cx
 lda cfg_cy2,y
 sta new_cy
 lda cfg_child2,y
 jmp child_configured
child_config_2
 cpx #2
 bne child_config_3
 lda cfg_cx3,y
 sta new_cx
 lda cfg_cy3,y
 sta new_cy
 lda cfg_child3,y
 jmp child_configured
child_config_3
 cpx #3
 bne child_config_4
 lda cfg_cx4,y
 sta new_cx
 lda cfg_cy4,y
 sta new_cy
 lda cfg_child4,y
 jmp child_configured
child_config_4
child_configured
 cmp #255
 beq children_done
 tay
 ldx #NEN-1
child_find
 lda ehp,x
 beq child_found
 dex
 bpl child_find
 jmp children_done
child_found
 jsr config_actor
 lda new_cx
 sta local_x,x
 lda new_cy
 sta local_y,x
 lda root_slot
 sta parent_slot,x
 jsr pair_pod
 txa
 ldx root_slot
 ldy child_index
 cpy #0
 bne child_link_1
 sta child1,x
child_link_1
 cpy #1
 bne child_link_2
 sta child2,x
child_link_2
 cpy #2
 bne child_link_3
 sta child3,x
child_link_3
 cpy #3
 bne child_link_4
 sta child4,x
child_link_4
 inc child_index
 lda child_index
 cmp #4
 jcc init_children
children_done
 ldx root_slot
 rts
config_actor
 tya
 sta cfg,x
 lda #0
 jsr clear_program_vars
 sta hp_at_zero,x
 sta inner_hits,x
 sta outer_hits,x
 sta visible,x
 sta hitflash,x
 sta wait_lo,x
 sta wait_hi,x
 sta pos_xhi,x
 sta pos_yhi,x
 sta pos_xfrac,x
 sta pos_yfrac,x
 sta pos_xfine,x
 sta pos_yfine,x
 sta vx_rem,x
 sta vy_rem,x
 sta grow_frac,x
 lda #255
 sta child1,x
 sta child2,x
 sta child3,x
 sta child4,x
 sta mate,x
 sta linked_hull,x
 lda actor_kind,y
 sta etype,x
 lda cfg_hp,y
 sta ehp,x
 lda cfg_hp_hi,y
 sta hp_high,x
 lda cfg_pcl,y
 sta pc_lo,x
 lda cfg_pch,y
 sta pc_hi,x
 lda cfg_vx,y
 sta actor_vx,x
 lda cfg_vy,y
 sta actor_vy,x
 lda cfg_ax,y
 sta var_n9,x
 lda cfg_angle,y
 sta var_ec,x
 lda cfg_offset,y
 sta var_an,x
 lda cfg_tx,y
 sta var_et,x
 lda cfg_ty,y
 sta var_nh,x
 lda cfg_growth,y
 sta var_eG,x
 lda cfg_et_hi,y
 sta var_ethi,x
 lda cfg_nh_hi,y
 sta var_nhhi,x
 lda cfg_refx,y
 sta var_e3,x
 lda cfg_refy,y
 sta var_eL,x
 lda cfg_alt,y
 sta var_alt,x
 lda cfg_protected,y
 sta var_nv,x
 lda cfg_legwait,y
 sta var_av,x
 lda cfg_exit,y
 sta var_exitx,x
 lda cfg_has_target,y
 sta var_target,x
 lda cfg_radiusx,y
 sta hitx,x
 asl
 sta hitw,x
 lda cfg_radiusy,y
 sta hity,x
 asl
 sta hith,x
 lda cfg_gate,y
 beq cfg_gate_ok
 lda #0
 sta pc_hi,x
cfg_gate_ok
 lda etype,x
 cmp #11
 bne register_leg
 stx walker_body
register_leg
 cmp #12
 bne registered_part
 lda cfg_legwait,y
 cmp #60
 bcs register_right
 stx walker_left_slot
 jmp registered_part
register_right stx walker_right_slot
registered_part
 lda etype,x
 cmp #17
 bcc config_done
 cmp #21
 bcs config_done
 lda #255
 sta var_t_,x
 lda #27
 sta wait_lo,x
config_done rts

step_actor
 lda parent_slot,x
 cmp #255
 beq independent
 tay
 lda ehp,y
 jeq remove_actor
 jsr orbit_pod
 lda local_x,x
 clc
 adc enx,y
 sta enx,x
 lda local_x,x
 bmi child_negative_x
 lda #0
 beq child_sign_x
child_negative_x lda #255
child_sign_x adc pos_xhi,y
 sta pos_xhi,x
 lda local_y,x
 clc
 adc eny,y
 sta eny,x
 lda local_y,x
 bmi child_negative_y
 lda #0
 beq child_sign_y
child_negative_y lda #255
child_sign_y adc pos_yhi,y
 sta pos_yhi,x
independent
 lda wait_lo,x
 ora wait_hi,x
 beq actor_dispatch
 lda wait_lo,x
 bne actor_wait
 dec wait_hi,x
actor_wait
 dec wait_lo,x
 jmp actor_motion
actor_dispatch
 lda pc_hi,x
 beq actor_motion
 sta ptr+1
 lda pc_lo,x
 sta ptr
 jsr dispatch_ptr
actor_motion
 lda burn_clock
 bne no_burn
 ldy cfg,x
 lda cfg_burn,y
 beq no_burn
 cmp ehp,x
 bcc no_burn
 lda hp_high,x
 bne no_burn
 txa
 tay
 lda #1
 jsr cart_damage
 beq burn_kill
 bcs burn_store
burn_kill jsr cart_kill
 jsr add_score
 lda #0
burn_store
 jsr record_hit
 tya
 tax
 lda ehp,x
 jeq actor_return
no_burn
 lda parent_slot,x
 cmp #255
 jne actor_visibility
 ldy cfg,x
 lda cfg_ground,y
 beq flying_actor
 lda scrolled
 beq flying_actor
 inc eny,x
 bne ground_anchor
 inc pos_yhi,x
ground_anchor
 inc origin_y,x
 bne flying_actor
 inc origin_yhi,x
flying_actor
 lda var_target,x
 jeq no_steering
 lda grow_frac,x
 clc
 adc var_eG,x
 sta grow_frac,x
 bcc no_growth
 inc var_nh,x
 bne no_growth
 inc var_nhhi,x
no_growth
 lda var_et,x
 sta coord
 lda var_ethi,x
 sta coord+1
 lda var_e3,x
 cmp #2
 beq current_x
 cmp #3
 beq player_x
 cmp #4
 beq legs_x
 cmp #1
 bne target_x
 lda origin_x,x
 clc
 adc coord
 sta coord
 lda coord+1
 adc #0
 jmp high_x
legs_x
 lda leg_mid_x
 jmp add_player_x
player_x
 lda px
add_player_x
 clc
 adc coord
 sta coord
 lda coord+1
 adc #0
high_x
 sta coord+1
target_x
 lda coord
 sec
 sbc enx,x
 sta coord
 lda coord+1
 sbc pos_xhi,x
 jsr saturate_delta
 jmp delta_x
current_x
 lda var_ethi,x
 jsr saturate_delta
delta_x
 sta travel_x
 lda var_nh,x
 sta coord
 lda var_nhhi,x
 sta coord+1
 lda var_eL,x
 cmp #2
 beq current_y
 cmp #3
 beq player_y
 cmp #4
 beq legs_y
 cmp #1
 bne target_y
 lda origin_y,x
 clc
 adc coord
 sta coord
 lda coord+1
 adc origin_yhi,x
 jmp high_y
legs_y
 lda leg_mid_y
 jmp add_player_y
player_y
 lda py
add_player_y
 clc
 adc coord
 sta coord
 lda coord+1
 adc #0
high_y
 sta coord+1
target_y
 lda coord
 sec
 sbc eny,x
 sta coord
 lda coord+1
 sbc pos_yhi,x
 jsr saturate_delta
 jmp delta_y
current_y
 lda var_nhhi,x
 jsr saturate_delta
delta_y
 sta travel_y
 ldy cfg,x
 lda cfg_brake,y
 jeq direction_ready
 lda brake_lo,y
 sta brake_ptr
 lda brake_hi,y
 sta brake_ptr+1
 lda actor_vx,x
 eor travel_x
 bmi brake_x_done
 lda actor_vx,x
 jsr abs_a
 tay
 lda (brake_ptr),y
 sta brake_value
 lda travel_x
 jsr abs_a
 cmp brake_value
 bcs brake_x_done
 lda travel_x
 eor #255
 clc
 adc #1
 sta travel_x
brake_x_done
 lda actor_vy,x
 eor travel_y
 bmi brake_y_done
 lda actor_vy,x
 jsr abs_a
 tay
 lda (brake_ptr),y
 sta brake_value
 lda travel_y
 jsr abs_a
 cmp brake_value
 bcs brake_y_done
 lda travel_y
 eor #255
 clc
 adc #1
 sta travel_y
brake_y_done
direction_ready
 jsr direction
 sta motion_angle
no_steering
 lda #0
 sta accel16
 sta accel16+1
 lda var_target,x
 beq drag_x
 lda motion_angle
 ; cosine
 tay
 lda unit_vector,y
 sta signed_input
 ldy cfg,x
 lda cfg_accelx,y
 bne scale_x
 lda var_n9,x
scale_x
 jsr product_signed
 jsr thirty_second
drag_x
 ldy cfg,x
 lda actor_vx,x
 ; horizontal drag
 sta signed_input
 lda cfg_drag,y
 jsr product_signed
 jsr drag_shift
 lda accel16
 sec
 sbc product
 sta accel16
 lda accel16+1
 sbc product+1
 sta accel16+1
 lda vx_rem,x
 clc
 adc accel16
 sta vx_rem,x
 lda actor_vx,x
 adc accel16+1
 sta actor_vx,x
 tay
 lda pos_xfine,x
 clc
 adc vx_rem,x
 sta pos_xfine,x
 lda pos_xfrac,x
 adc step_frac,y
 cmp #16
 and #15
 sta pos_xfrac,x
 lda enx,x
 adc step_int,y
 sta enx,x
 lda pos_xhi,x
 adc step_sign,y
 sta pos_xhi,x
 lda #0
 sta accel16
 sta accel16+1
 lda var_target,x
 beq drag_y
 lda motion_angle
 clc
 adc #64
 tay
 lda unit_vector,y
 sta signed_input
 ldy cfg,x
 lda #0
 bne scale_y
 lda var_n9,x
scale_y
 jsr product_signed
 jsr thirty_second
drag_y
 ldy cfg,x
 lda actor_vy,x
 sec
 sbc cfg_drift,y
 sta signed_input
 lda cfg_drag,y
 jsr product_signed
 jsr drag_shift
 lda accel16
 sec
 sbc product
 sta accel16
 lda accel16+1
 sbc product+1
 sta accel16+1
 lda vy_rem,x
 clc
 adc accel16
 sta vy_rem,x
 lda actor_vy,x
 adc accel16+1
 sta actor_vy,x
 tay
 lda pos_yfine,x
 clc
 adc vy_rem,x
 sta pos_yfine,x
 lda pos_yfrac,x
 adc step_frac,y
 cmp #16
 and #15
 sta pos_yfrac,x
 lda eny,x
 adc step_int,y
 sta eny,x
 lda pos_yhi,x
 adc step_sign,y
 sta pos_yhi,x
actor_visibility
 lda #0
 sta visible,x
 lda pos_xhi,x
 ora pos_yhi,x
 bne outside
 lda enx,x
 ora eny,x
 bmi outside
 inc visible,x
actor_return rts
outside
 lda parent_slot,x
 cmp #255
 bne actor_return
 lda actor_vy,x
 bmi check_top
 lda pos_yhi,x
 bmi check_side
 bne remove_actor
 lda eny,x
 cmp #150
 bcs remove_actor
 bcc check_side
check_top
 lda pos_yhi,x
 bpl check_side
 lda eny,x
 cmp #210
 bcc remove_actor
check_side
 lda actor_vx,x
 bmi check_left
 beq actor_return
 lda pos_xhi,x
 bmi actor_return
 lda enx,x
 cmp #148
 bcs remove_actor
 rts
check_left
 lda pos_xhi,x
 bpl actor_return
 lda enx,x
 cmp #234
 bcs actor_return
remove_actor
 txa
 tay
 jsr cart_despawn
 lda #0
 sta visible,x
 sta ehp,x
 rts

dispatch_ptr jmp (ptr)
saturate_delta
 bmi sat_negative
 bne sat_max
 lda coord
 bpl sat_done
sat_max lda #127
 rts
sat_negative
 cmp #255
 bne sat_min
 lda coord
 bmi sat_done
sat_min lda #129
sat_done rts

walker_step_target
 ldy walker_body
 cpy #255
 jeq walker_no_body
 lda global_t1
 cmp #4
 bcs walker_follows
 lda walker_phase
 tay
 lda foot_sway,y
 bne walker_limit
walker_follows lda px
walker_limit
 ldy walker_body
 sta foot_goal
 lda enx,y
 sec
 sbc #10
 cmp #16
 bcs foot_min_x
 lda #16
foot_min_x cmp foot_goal
 bcc foot_max_x
 sta foot_goal
foot_max_x lda enx,y
 clc
 adc #10
 cmp #112
 bcc foot_max_bound
 lda #112
foot_max_bound cmp foot_goal
 bcs foot_goal_x
 sta foot_goal
foot_goal_x lda foot_goal
 cpx walker_left_slot
 beq step_left
 clc
 adc #21
 jmp walker_target_x
step_left sec
 sbc #20
walker_target_x sta var_et,x
 lda py
 sec
 sbc walker_distance
 bcs foot_goal_y
 lda #0
foot_goal_y sta foot_goal
 lda eny,y
 cmp #28
 bcs foot_min_y
 lda #28
foot_min_y cmp foot_goal
 bcc foot_max_y
 sta foot_goal
foot_max_y lda eny,y
 clc
 adc #38
 cmp #80
 bcc foot_bound_y
 lda #80
foot_bound_y cmp foot_goal
 bcc walker_target_y
 lda foot_goal
walker_target_y sta var_nh,x
 lda #1
 sta var_target,x
 lda #0
 sta var_ethi,x
 sta var_nhhi,x
 sta var_e3,x
 sta var_eL,x
walker_no_body rts

walker_midpoint
 ldy walker_left_slot
 cpy #255
 beq walker_mid_done
 ldx walker_right_slot
 cpx #255
 beq walker_mid_done
 lda enx,x
 clc
 adc enx,y
 ror
 sta leg_mid_x
 lda eny,x
 clc
 adc eny,y
 ror
 sta leg_mid_y
 lda walker_frac
 clc
 adc #218
 sta walker_frac
 bcc walker_mid_done
 inc walker_phase
walker_mid_done rts
walker_left_slot dta 255
walker_right_slot dta 255
walker_body dta 255
walker_phase dta 0
walker_frac dta 0
walker_distance dta 90
foot_goal dta 0
foot_sway dta 64,64,63,63,63,63,62,62,62,61,61,61,61,60,60,60,59,59,59,59,58,58,58,58,57,57,57,57,56,56,56,56,56,55,55,55,55,55,54,54,54,54,54,54,53,53,53,53,53,53,53,53,53,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,52,53,53,53,53,53,53,53,53,53,54,54,54,54,54,54,55,55,55,55,55,56,56,56,56,56,57,57,57,57,58,58,58,58,59,59,59,59,60,60,60,61,61,61,61,62,62,62,63,63,63,63,64,64,64,65,65,65,65,66,66,66,67,67,67,67,68,68,68,69,69,69,69,70,70,70,70,71,71,71,71,72,72,72,72,72,73,73,73,73,73,74,74,74,74,74,74,75,75,75,75,75,75,75,75,75,76,76,76,76,76,76,76,76,76,76,76,76,76,76,76,76,76,76,76,76,76,76,76,75,75,75,75,75,75,75,75,75,74,74,74,74,74,74,73,73,73,73,73,72,72,72,72,72,71,71,71,71,70,70,70,70,69,69,69,69,68,68,68,67,67,67,67,66,66,66,65,65,65,65,64

; Return the PICO-8 angle in turns/256 (positive screen y is negative sine).
direction
 lda travel_x
 jsr abs_a
 sta angle_x
 lda travel_y
 jsr abs_a
 sta angle_y
normalize_angle
 lda angle_x
 ora angle_y
 cmp #16
 bcc lookup_angle
 lda angle_x
 lsr
 adc #0
 sta angle_x
 lda angle_y
 lsr
 adc #0
 sta angle_y
 jmp normalize_angle
lookup_angle
 lda angle_y
 asl
 asl
 asl
 asl
 ora angle_x
 tay
 lda angles_quadrant,y
angle_signs
 ldy travel_x
 bpl angle_right
 eor #255
 clc
 adc #129
angle_right
 ldy travel_y
 bmi angle_done
 eor #255
 clc
 adc #1
angle_done rts
signed_scale
 sta multiply_value
 lda signed_input
 jsr abs_a
 jsr multiply_high
 ldy signed_input
 bpl sign_done
 eor #255
 clc
 adc #1
sign_done rts

aim_mount
 lda px
 sec
 sbc enx,x
 sec
 sbc muzzle_dx
 sta travel_x
 lda py
 sec
 sbc eny,x
 sec
 sbc muzzle_dy
 sta travel_y
 jsr aim_direction
 clc
 adc var_an,x
 clc
 adc aim_bias
 sec
 sbc aim_current
 bmi aim_negative
 cmp aim_rate
 bcc aim_add
 lda aim_rate
 jmp aim_add
aim_negative
 jsr abs_a
 cmp aim_rate
 bcc aim_negate
 lda aim_rate
aim_negate eor #255
 clc
 adc #1
aim_add clc
 adc aim_current
 rts

random_byte
 lda rng
 asl
 bcc random_save
 eor #$1d
random_save sta rng
 rts
jitter_angle
 cmp var_ai,x
 bcs jitter_ready
 lda var_ai,x
jitter_ready
 sta jitter
 beq jitter_done
 asl
 sta multiply_value
 jsr random_byte
 jsr multiply_high
 sec
 sbc jitter
jitter_done rts

spawn_round
 sta round_angle
 lda death_age
 bne round_return
 lda pos_xhi,x
 ora pos_yhi,x
 bne round_return
 lda enx,x
 clc
 adc muzzle_dx
 cmp #128
 bcs round_return
 sta round_x
 lda eny,x
 clc
 adc muzzle_dy
 cmp #80
 bcs round_return
 sta round_y
 ldy cfg,x
 lda cfg_near,y
 beq find_round
 lda px
 sec
 sbc round_x
 jsr abs_a
 cmp #32
 bcs find_round
 tay
 lda py
 sec
 sbc round_y
 jsr abs_a
 cmp close_limit,y
 bcc round_return
find_round
 lda shot_kind
 cmp #2
 beq dynamic_actor
 cmp #3
 jne wagon_fire
dynamic_actor
 jmp spawn_dynamic
ordinary_round
 ldy #NB-1
round_search
 lda by,y
 beq round_found
 dey
 bpl round_search
round_return rts
round_found
 sty round_index
 jsr round_art
 ldy round_index
 lda round_y
 bne round_not_zero
 lda #1
round_not_zero
 sta by,y
 lda round_x
 sta bx,y
 lda #128             ; Start mid-pixel so mirrored shots stay mirrored.
 sta round_fx,y
 sta round_fy,y
 lda #3
 sta missile_hp,y
 lda shot_kind
 sta round_type,y
 lda shot_speed
 bpl round_forward
 lda round_angle
 eor #128
 sta round_angle
 lda shot_speed
 jsr abs_a
round_forward
 sta round_speed
 jsr round_velocity
 lda shot_kind
 cmp #1
 bne round_ready
 ; Missiles steer in sixteenths of a pixel and inherit their launcher's motion.
 stx emitter_slot
 ldx round_index
 ldy #4
round_missile
 asl missile_vx_rem,x
 rol bdx,x
 asl missile_vy_rem,x
 rol bdy,x
 dey
 bne round_missile
 lda #8
 sta round_fx,x
 sta round_fy,x
 lda #0
 sta barrage_angle,x
 sta barrage_age,x
 ldy emitter_slot
 lda bdx,x
 clc
 adc actor_vx,y
 sta bdx,x
 lda bdy,x
 clc
 adc actor_vy,y
 sta bdy,x
 ldx emitter_slot
round_ready rts

move_pellet
 lda round_type,x
 jmi barrage_move
 cmp #1
 jne pellet_move
 ; Movement visits slots high to low, the original missile hit priority.
 ldy missile_count
 txa
 sta missile_slots,y
 inc missile_count
 ; The cart adds 0.1 vertical acceleration then damps both axes by 0.99.
 lda bdx,x
 sta signed_input
 lda #41
 jsr product_signed
 jsr missile_shift
 lda missile_vx_rem,x
 sec
 sbc product
 sta missile_vx_rem,x
 lda bdx,x
 sbc product+1
 sta bdx,x
 lda bdy,x
 sta signed_input
 lda #41
 jsr product_signed
 jsr missile_shift
 lda #163
 sec
 sbc product
 sta tmp
 lda #1
 sbc product+1
 sta tmp+1
 lda missile_vy_rem,x
 clc
 adc tmp
 sta missile_vy_rem,x
 lda bdy,x
 adc tmp+1
 bvc missile_velocity
 lda #127
missile_velocity sta bdy,x
 lda barrage_angle,x
 clc
 adc missile_vx_rem,x
 sta barrage_angle,x
 ldy bdx,x
 lda round_fx,x
 adc step_frac,y
 cmp #16
 and #15
 sta round_fx,x
 lda bx,x
 adc step_int,y
 sta bx,x
 bmi pellet_drop
 lda barrage_age,x
 clc
 adc missile_vy_rem,x
 sta barrage_age,x
 ldy bdy,x
 lda round_fy,x
 adc step_frac,y
 cmp #16
 and #15
 sta round_fy,x
 lda by,x
 adc step_int,y
 jmp pellet_height
pellet_move
 lda round_fx,x
 clc
 adc missile_vx_rem,x
 sta round_fx,x
 lda bx,x
 adc bdx,x
 sta bx,x
 bmi pellet_drop
 lda round_fy,x
 clc
 adc missile_vy_rem,x
 sta round_fy,x
 lda by,x
 adc bdy,x
pellet_height
 sta by,x
 bmi pellet_drop
 beq pellet_drop
 clc
 rts
pellet_drop sec
 rts

cart_damage
 sta harm
 sty original_victim
 lda linked_hull,y
 tay
 cpy #255
 beq damage_original
 lda ehp,y
 beq damage_original
 lda harm
 jsr damage_single
 beq linked_kill
 bcs linked_store
linked_kill
 jsr cart_kill
 jsr add_score
 lda #0
linked_store jsr record_hit
damage_original
 ldy original_victim
 lda harm
damage_single
 sta harm
 sty damage_slot
 lda cfg,y
 tay
 lda cfg_damageable,y
 cmp #0
 beq indestructible
 ldy damage_slot
 lda var_nv,y
 bne immune_hull
 lda hp_at_zero,y
 bne zero_low
 lda ehp,y
 jmp subtract_damage
zero_low lda #0
subtract_damage sec
 sbc harm
 sta damage_low
 lda hp_high,y
 sbc #0
 bcc fatal_damage
 sta hp_high,y
 beq low_health
 lda #0
 sta hp_at_zero,y
 lda damage_low
 bne hull_survives
 lda #1
 sta hp_at_zero,y
hull_survives sec
 rts
indestructible ldy damage_slot
immune_hull lda ehp,y
 sec
 rts
low_health lda #0
 sta hp_at_zero,y
 lda damage_low
 sec
 rts
fatal_damage lda #0
 rts
cart_kill
 cpy barrage_slot
 bne cartridge_kill
 lda #255
 sta barrage_slot
cartridge_kill
 stx saved_shot
 ; Small fighters come in streams, so each adds less pressure than a heavier kill.
 ldx #2
 lda etype,y
 cmp #1
 beq rank_gain
 ldx #5
rank_gain
 txa
 clc
 adc rank_value
 sta rank_value
 lda etype,y
 cmp #9
 bne cart_kill_boss
 inc midboss_down
cart_kill_boss
 cmp #11
 bne killed_part
 lda #3
 sta mode
 lda #1
 sta latch
killed_part
 lda parent_slot,y
 cmp #255
 beq clear_children
 tax
 inc var_ot,x
 tya
 cmp child1,x
 bne unlink_part1
 lda #255
 sta child1,x
 tya
unlink_part1
 cmp child2,x
 bne unlink_part2
 lda #255
 sta child2,x
 tya
unlink_part2
 cmp child3,x
 bne unlink_part3
 lda #255
 sta child3,x
 tya
unlink_part3
 cmp child4,x
 bne unlink_part4
 lda #255
 sta child4,x
 tya
unlink_part4
 lda etype,y
 cmp #17
 bcc clear_children
 cmp #21
 bcs clear_children
 inc global_t1
 cmp #19
 bcs kill_arm
 inc global_tn
 jmp check_core
kill_arm inc global_tg
check_core
 lda global_t1
 cmp #4
 bne clear_children
 lda #78
 sta walker_distance
 lda #7
 sta global_ag
 lda #34
 sta global_aw
 lda #154
 sta var_n9,x
 lda #0
 sta var_nv,x
 sta wait_lo,x
 sta wait_hi,x
 lda #<walker_final_phase
 sta pc_lo,x
 lda #>walker_final_phase
 sta pc_hi,x
clear_children
 jsr unlink_pods
 tya
 ldx #NEN-1
clear_child
 cmp parent_slot,x
 bne clear_child_next
 pha
 lda #0
 sta ehp,x
 sta visible,x
 stx dead_child
 sty dead_parent
 txa
 tay
 jsr unlink_pods
 ldy dead_parent
 ldx dead_child
 pla
clear_child_next
 dex
 bpl clear_child
 ldx saved_shot
 rts

close_limit dta 32,32,32,32,32,32,32,32,31,31,31,31,30,30,29,29,28,28,27,26,25,25,24,23,22,20,19,18,16,14,12,8
visible :NEN dta 0
cfg :NEN dta 0
parent_slot :NEN dta 0
hp_high :NEN dta 0
pc_lo :NEN dta 0
pc_hi :NEN dta 0
wait_lo :NEN dta 0
wait_hi :NEN dta 0
actor_vx :NEN dta 0
actor_vy :NEN dta 0
vx_rem :NEN dta 0
vy_rem :NEN dta 0
pos_xfrac :NEN dta 0
pos_yfrac :NEN dta 0
pos_xhi :NEN dta 0
pos_yhi :NEN dta 0
origin_x :NEN dta 0
origin_y :NEN dta 0
origin_yhi :NEN dta 0
grow_frac :NEN dta 0
local_x :NEN dta 0
local_y :NEN dta 0
child1 :NEN dta 0
child2 :NEN dta 0
child3 :NEN dta 0
child4 :NEN dta 0
; Shot velocity is signed 8.8 pixels, with the low bytes in missile_v*_rem.
; Missiles instead use sixteenths of a pixel plus the same remainder.
bdy :NB dta 0
round_fx = $0500        ; Free RAM below page six, like the missile arrays there.
round_fy = round_fx+NB
round_type :NB dta 0
scroll_frac dta 0
scrolled dta 0
midboss_down dta 0
rng dta 0
root_slot dta 0
child_index dta 0
new_cx dta 0
new_cy dta 0
brake_scale dta 0
brake_limit dta 0
brake_value dta 0
acceleration dta 0
drag_factor dta 0
leg_mid_x dta 0
leg_mid_y dta 0
muzzle_dx dta 0
muzzle_dy dta 0
aim_rate dta 0
aim_current dta 0
aim_bias dta 0
jitter dta 0
shot_kind dta 0
shot_speed dta 0
base_angle dta 0
round_x dta 0
round_y dta 0
round_angle dta 0
round_index dta 0
script_owner dta 0
harm dta 0
damage_low dta 0
global_t1 dta 0
global_tg dta 0
global_tn dta 0
global_ag dta 10
global_aw dta 52

spawn_sign dta 0
saved_shot dta 0

; Signed Q7 component times an unsigned coefficient, full 16-bit product.
product_signed
 beq product_zero     ; Callers load the factor last, so Z reflects it.
 sta full_factor
 lda signed_input
 beq product_zero
 bpl factor_positive
 eor #255
 clc
 adc #1
factor_positive
 sta absolute_factor
 clc
 adc full_factor
 tay
 bcs large_product
 lda quarter_lo,y
 sta product
 lda quarter_hi,y
 jmp diff_product
large_product
 lda quarter_lo+256,y
 sta product
 lda quarter_hi+256,y
diff_product
 sta product+1
 lda absolute_factor
 sec
 sbc full_factor
 bcs positive_difference
 eor #255
 clc
 adc #1
positive_difference
 tay
 lda product
 sec
 sbc quarter_lo,y
 sta product
 lda product+1
 sbc quarter_hi,y
 sta product+1
 lda signed_input
 bpl full_done
 lda #0
 sec
 sbc product
 sta product
 lda #0
 sbc product+1
 sta product+1
full_done rts
product_zero
 sta product
 sta product+1
 rts


round_art
 stx emitter_slot
 lda bullets_low,y
 sta ptr
 lda bullets_high,y
 sta ptr+1
 ldy shot_kind
 ldx round_images,y
 ldy #0
 lda srclo,x
 sta (ptr),y
 iny
 lda srcmid,x
 sta (ptr),y
 iny
 lda srchi,x
 sta (ptr),y
 iny
 lda widths,x
 sta (ptr),y
 sec
 sbc #1
 ldy #12
 sta (ptr),y
 lda heights,x
 sec
 sbc #1
 ldy #14
 sta (ptr),y
 ldy round_index
 lda heights,x
 lsr
 sta round_oy,y
 lda widths,x
 lsr
 sta round_ox,y
 lda #128
 sec
 sbc widths,x
 sta round_rightmost,y
 ldx emitter_slot
 rts
emitter_slot dta 0


spawn_dynamic
 stx dynamic_owner
 ldx #NEN-1
find_dynamic
 lda ehp,x
 beq init_dynamic
 dex
 bpl find_dynamic
 ldx dynamic_owner
 rts
init_dynamic
 ldy #escort_cfg
 lda shot_kind
 cmp #3
 beq configure_dynamic
 ldy #orbital_cfg
configure_dynamic
 jsr config_actor
 lda #255
 sta parent_slot,x
 lda round_x
 sta enx,x
 sta origin_x,x
 lda round_y
 sta eny,x
 sta origin_y,x
 lda #0
 sta origin_yhi,x
 sta orbit_phase,x
 lda shot_kind
 cmp #3
 bne dynamic_velocity
 lda #64
 sta origin_x,x
 sta origin_y,x
 jmp dynamic_children
dynamic_velocity
 lda round_angle
 tay
 lda unit_vector,y
 sta signed_input
 lda shot_speed
 asl
 jsr signed_scale
 ldy dynamic_owner
 clc
 adc actor_vx,y
 sta actor_vx,x
 lda round_angle
 clc
 adc #64
 tay
 lda unit_vector,y
 sta signed_input
 lda shot_speed
 asl
 jsr signed_scale
 ldy dynamic_owner
 clc
 adc actor_vy,y
 sta actor_vy,x
dynamic_children
 jsr build_children
 ldx dynamic_owner
 rts

orbit_pod
 lda etype,y
 cmp #23
 bne orbit_done
 lda child1,y
 stx current_pod
 cmp current_pod
 bne orbit_second
 lda orbit_phase,y
 clc
 adc #8
 sta orbit_phase,y
 jmp orbit_angle
orbit_second
 lda orbit_phase,y
 eor #128
orbit_angle
 tay
 lda unit_vector,y
 jsr orbit_scale
 sta local_x,x
 tya
 clc
 adc #64
 tay
 lda unit_vector,y
 jsr orbit_scale
 sta local_y,x
 ldy parent_slot,x
orbit_done rts
orbit_scale
 .rept 3
 cmp #128
 ror
 .endr
 rts

pair_pod
 ldy cfg,x
 lda cfg_pair,y
 beq pair_done
 ldy lone_pod
 cpy #255
 beq pair_first
 lda ehp,y
 beq pair_first
 tya
 sta mate,x
 txa
 sta mate,y
 stx pair_new
 ldx parent_slot,y
 ldy pair_new
 lda parent_slot,y
 sta linked_hull,x
 tay
 txa
 sta linked_hull,y
 ldx pair_new
 lda #255
 sta lone_pod
 rts
pair_first stx lone_pod
pair_done rts

unlink_pods
 sty unlink_slot
 lda linked_hull,y
 cmp #255
 beq unlink_node
 tax
 lda #255
 sta linked_hull,x
 sta linked_hull,y
unlink_node
 lda mate,y
 cmp #255
 beq unlink_pending
 tax
 lda #255
 sta mate,x
 sta mate,y
unlink_pending
 cpy lone_pod
 bne unlink_done
 lda #255
 sta lone_pod
unlink_done rts
cart_despawn
 stx despawn_slot
 jsr unlink_pods
 ldy despawn_slot
 ldx #NEN-1
drop_parts
 tya
 cmp parent_slot,x
 bne drop_next
 lda #0
 sta ehp,x
 sta visible,x
 txa
 tay
 jsr unlink_pods
 ldx unlink_slot
 ldy despawn_slot
drop_next dex
 bpl drop_parts
 ldx despawn_slot
 rts

; Sample the live segment between paired pods every four pixels. Use the
; same points for contact and the reduced-effects dotted beam.
draw_links
 lda #1
 bne links_start
hit_links
 lda #0
links_start
 sta link_draw
 ldx #NEN-1
link_scan
 lda ehp,x
 jeq link_next
 lda etype,x
 cmp #21
 jne link_next
 lda visible,x
 jeq link_next
 ldy mate,x
 cpy #255
 jeq link_next
 stx link_slot
 cpy link_slot
 jcc link_next
 lda visible,y
 jeq link_next
 lda link_draw
 bne link_near
 ; A tether that hangs wholly above the ship cannot touch it.
 lda py
 sec
 sbc #3
 bcc link_near
 cmp eny,x
 bcc link_near
 cmp eny,y
 jcs link_next
link_near
 lda enx,x
 sta link_x
 sec
 sbc enx,y
 jsr abs_a
 sta line_width
 lda eny,x
 sta link_y
 sec
 sbc eny,y
 jsr abs_a
 sta line_height
 lda #1
 sta link_sx
 sta link_sy
 lda enx,y
 cmp link_x
 bcs positive_link_x
 dec link_sx
 dec link_sx
positive_link_x
 lda eny,y
 cmp link_y
 bcs positive_link_y
 dec link_sy
 dec link_sy
positive_link_y
 lda line_width
 cmp line_height
 bcs link_length
 lda line_height
link_length
 sta link_steps
 sta link_length_max
 lsr
 sta link_fx
 sta link_fy
link_pixel
 lda link_steps
 and #3
 bne link_advance
 lda link_draw
 beq test_link
 lda list+1
 cmp #$96
 bcs link_finished
 lda link_x
 sta ex
 lda link_y
 sta ey
 ldx #beam_dot
 jsr draw
 jmp link_advance
test_link
 lda link_x
 sec
 sbc px
 jsr abs_a
 cmp #3
 bcs link_advance
 lda link_y
 sec
 sbc py
 jsr abs_a
 cmp #3
 bcs link_advance
 lda link_x
 ldy link_y
 jsr hit
 jmp link_finished
link_advance
 lda link_fx
 clc
 adc line_width
 cmp link_length_max
 bcc link_no_x
 sbc link_length_max
 pha
 lda link_x
 clc
 adc link_sx
 sta link_x
 pla
link_no_x sta link_fx
 lda link_fy
 clc
 adc line_height
 cmp link_length_max
 bcc link_no_y
 sbc link_length_max
 pha
 lda link_y
 clc
 adc link_sy
 sta link_y
 pla
link_no_y sta link_fy
 dec link_steps
 jpl link_pixel
link_finished ldx link_slot
link_next dex
 jpl link_scan
 rts
mate :NEN dta 255
orbit_phase :NEN dta 0
dynamic_owner dta 0
current_pod dta 0
lone_pod dta 255
despawn_slot dta 0
unlink_slot dta 0
link_draw dta 0
link_slot dta 0
dead_child dta 0
dead_parent dta 0
rank_value dta 10
rank_decay dta 0
rank_step
 inc burn_clock
 lda burn_clock
 cmp #10
 bcc rank_clock_done
 lda #0
 sta burn_clock
rank_clock_done
 ; Difficulty floats between a floor and a ceiling that both rise along the stage.
 lda world+1          ; 23 at launch, 0 at the walker.
 eor #255
 sec
 adc #81
 cmp rank_value
 bcs rank_below
 sta rank_value
rank_below
 lda chain_timer
 bne rank_idle
 inc rank_decay
 lda rank_decay
 cmp #8
 bcc rank_idle
 lda #0
 sta rank_decay
 dec rank_value
rank_idle
 lda #33
 sec
 sbc world+1
 cmp rank_value
 bcc rank_ready
 sta rank_value
rank_ready rts

drag_shift
 lda product+1
 .rept 3
 cmp #128
 ror
 ror product
 .endr
 sta product+1
 rts
; accel16 = product / 32, rounded down: shift left three and keep the upper bytes.
thirty_second
 lda product+1
 asl
 lda #0
 adc #255
 eor #255
 .rept 3
 asl product
 rol product+1
 rol
 .endr
 sta accel16+1
 lda product+1
 sta accel16
 rts
pos_xfine :NEN dta 0
pos_yfine :NEN dta 0

missile_shift
 jsr drag_shift
 cmp #128
 ror product+1
 ror product
 rts
shoot_missile
 lda missile_count
 beq missile_miss
 ldy #0
missile_test
 sty missile_cursor
 lda missile_slots,y
 tay
 lda by,y
 beq missile_next
 lda bx,y
 sec
 sbc sx,x
 clc
 adc #3
 cmp #7
 bcs missile_next
 lda by,y
 sec
 sbc sy,x
 clc
 adc #4
 cmp #9
 bcs missile_next
 lda missile_hp,y
 sec
 sbc #1
 sta missile_hp,y
 bne missile_taken
 sta by,y
missile_taken sec
 rts
missile_next
 ldy missile_cursor
 iny
 cpy missile_count
 bcc missile_test
missile_miss clc
 rts
missile_slots = $0600   ; Page six is free once the game runs.
missile_count dta 0
missile_cursor dta 0
missile_hp = missile_slots+NB
missile_vx_rem = missile_hp+NB
missile_vy_rem = missile_vx_rem+NB
victim dta 0
shot_overlap dta 0
pair_new dta 0
original_victim dta 0
linked_hull :NEN dta 255
burn_clock dta 0
knockback
 sty push_victim
 lda cfg,y
 tay
 lda cfg_push,y
 bne apply_push
 ldy push_victim
 lda parent_slot,y
 cmp #255
 beq push_done
 sta push_target
 tay
 lda cfg,y
 tay
 lda cfg_push,y
 beq push_done
 jmp quantize_push
apply_push
 ldy push_victim
 sty push_target
quantize_push
 ; Q8 recoil enters the same Q12 velocity accumulator as steering.
 sta push_amount
 lsr
 lsr
 lsr
 lsr
 sta tmp
 lda push_amount
 asl
 asl
 asl
 asl
 sta push_amount
 ldy push_target
 lda vy_rem,y
 sec
 sbc push_amount
 sta vy_rem,y
 lda actor_vy,y
 sbc tmp
 sta actor_vy,y
push_done
 ldy push_victim
 rts
push_target dta 0
push_amount dta 0
push_victim dta 0
damage_slot dta 0
turn_sign dta 0
turn_saved dta 0
; Speeds of the delayed burst, one every eight updates.
barrage_burst dta 14,10,6,3,2,6,12,17,21,24,27,29
hp_at_zero :NEN dta 0
