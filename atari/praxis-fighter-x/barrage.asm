credits_left dta 0
wave_event dta a(0)
wave_scroll dta a(5988)
wave_kind_lock dta 0
wave_midboss dta 0
spawn_profile dta 0
menu_choice dta 0
seconds_left dta 0
second_length dta 0
vbl_left dta 0
last_vertical dta 3

; The event cursor stays parked until the heavy retreats or is destroyed.
barrage_reset
 lda #0
 sta wagon_shots
 sta barrage_wait
 sta barrage_next
 sta barrage_event
 sta barrage_event+1
 lda #5
 sta waves_to_barrage
 lda #1
 sta barrage_pending
 lda #255
 sta barrage_slot
 rts
barrage_retry
 lda barrage_slot
 bmi barrage_retry_done
 lda barrage_pattern
 sta barrage_next
 lda #1
 sta barrage_pending
 lda #255
 sta barrage_slot
barrage_retry_done rts

barrage_anchor
 lda event
 cmp barrage_event
 bne barrage_new_anchor
 lda event+1
 cmp barrage_event+1
 beq barrage_anchor_done
barrage_new_anchor
 mwa event barrage_event
 dec waves_to_barrage
 bne barrage_anchor_done
 lda #5
 sta waves_to_barrage
 jsr barrage_spawn
barrage_anchor_done rts

barrage_clock
 lda barrage_pending
 beq barrage_status
 jsr barrage_spawn
 lda barrage_pending
 bne barrage_hold
barrage_status
 ldx barrage_slot
 bmi barrage_resume
 lda ehp,x
 beq barrage_release
barrage_hold
 lda #0
 sta scrolled
 sec
 rts
barrage_release
 lda #255
 sta barrage_slot
barrage_resume clc
 rts

barrage_spawn
 ; Include approaching and offscreen ships, since they can still fly back in.
 ldx #NEN-1
barrage_airspace
 lda ehp,x
 beq barrage_airspace_next
 ldy cfg,x
 lda cfg_ground,y
 beq barrage_defer
barrage_airspace_next
 dex
 bpl barrage_airspace
 ldx #NEN-1
barrage_free
 lda ehp,x
 beq barrage_found
 dex
 bpl barrage_free
barrage_defer
 ; Keep a lingering formation from parking the campaign indefinitely.
 inc barrage_wait
 lda barrage_wait
 cmp #180
 bcc barrage_queue
 lda #0
 sta barrage_pending
 sta barrage_wait
 lda #1
 sta waves_to_barrage
 rts
barrage_queue
 lda #1
 sta barrage_pending
 rts
barrage_found
 stx barrage_slot
 ldy barrage_next
 sty barrage_pattern
 lda barrage_profiles,y
 tay
 jsr config_actor
 lda #255
 sta parent_slot,x
 lda #64
 sta enx,x
 lda #4
 sta eny,x
 lda #45
 sta ehp,x
 lda #1
 sta visible,x
 sta barrage_drift
 lda #0
 sta barrage_pending
 sta barrage_phase
 sta barrage_retreat
 sta barrage_wait
 sta barrage_volleys
 lda #3
 sta barrage_timer
 inc barrage_next
 lda barrage_next
 cmp #6
 bcc barrage_spawn_done
 lda #0
 sta barrage_next
barrage_spawn_done rts

barrage_step
 lda eny,x
 cmp #22
 bcs barrage_attack
 clc
 adc #6
 sta eny,x
 rts
barrage_attack
 lda barrage_retreat
 bne barrage_depart
 lda enx,x
 clc
 adc barrage_drift
 sta enx,x
 cmp #32
 beq barrage_turn_right
 cmp #96
 bne barrage_fire_clock
 lda #255
 bne barrage_turn
barrage_turn_right
 lda #1
barrage_turn
 sta barrage_drift
barrage_fire_clock
 dec barrage_timer
 jne barrage_step_done
 ldy barrage_pattern
 lda barrage_volleys
 cmp barrage_limits,y
 bcc barrage_volley
 inc barrage_retreat
barrage_depart
 lda enx,x
 clc
 adc #9
 sta enx,x
 cmp #146
 bcc barrage_flying
 lda #0
 sta ehp,x
 sta visible,x
 lda #255
 sta barrage_slot
barrage_flying rts
barrage_volley
 lda #heavy_zap-fx_table
 sta fx_impact
 inc barrage_volleys
 lda barrage_interval,y
 sta barrage_timer
 lda barrage_counts,y
 sta barrage_left
 lda barrage_stride,y
 sta barrage_stride_value
 lda barrage_stride_frac,y
 sta barrage_stride_low
 lda #128
 sta barrage_heading_low
 lda barrage_phase
 cpy #2
 bne barrage_origin
 lda px
 sec
 sbc enx,x
 sta travel_x
 lda py
 sec
 sbc eny,x
 sta travel_y
 jsr aim_direction
 clc
 adc #18
barrage_origin
 sta barrage_heading
 lda enx,x
 sta round_x
 lda eny,x
 sta round_y
 ldy barrage_pattern
 lda barrage_phase
 sec
 sbc barrage_spin,y
 sta barrage_phase
 lda #0
 sta shot_kind
 ldy #NB-1
barrage_search
 lda by,y
 beq barrage_emit
barrage_next_slot
 dey
 bpl barrage_search
 rts
barrage_emit
 sty round_index
 jsr round_art
 ldy round_index
 lda round_x
 sta bx,y
 lda round_y
 sta by,y
 lda #128
 sta round_fx,y
 sta round_fy,y
 lda #0
 sta barrage_age,y
 lda barrage_heading
 sta barrage_angle,y
 ; The fractional stride closes rings whose shot count does not divide 256.
 lda barrage_heading_low
 sec
 sbc barrage_stride_low
 sta barrage_heading_low
 lda barrage_heading
 sbc barrage_stride_value
 sta barrage_heading
 lda barrage_pattern
 ora #128
 sta round_type,y
 dec barrage_left
 bne barrage_next_slot
barrage_step_done rts

; A launch angle and speed give the first velocity. Curved shots then rotate that
; vector a sixteenth of a radian every four updates, which needs no multiply.
; Only the delayed burst works its speed out again, once every eight updates.
barrage_move
 and #7
 tay
 lda barrage_age,x
 cmp #248
 bcs barrage_expire
 inc barrage_age,x
 cmp #0
 beq barrage_launch
 cpy #4
 beq barrage_delay
 and #3
 bne barrage_integrate
 lda barrage_curve,y
 beq barrage_integrate
 bpl barrage_curl_up     ; 1 turns up through the angles, 254 down, 128 sways.
 cmp #128
 bne barrage_curl_down
 lda barrage_age,x
 clc
 adc #31
 and #64
 beq barrage_curl_up
barrage_curl_down
 lda #255
 dta $2c              ; Skip the next load.
barrage_curl_up
 lda #0
 jsr turn_shot
 ; Then ease towards the final speed, a sixteenth at a time.
 lda barrage_age,x
 cmp barrage_ease_from,y
 bcc barrage_integrate
 cmp barrage_ease_to,y
 bcs barrage_integrate
 lda barrage_ease,y
 jsr scale_shot
barrage_integrate
 jmp pellet_move
barrage_delay
 cmp #89
 bcs barrage_integrate
 and #7
 bne barrage_integrate
 lda barrage_age,x
 lsr
 lsr
 lsr
 tay
 lda barrage_burst,y
 bne barrage_set_speed
barrage_launch
 lda barrage_speeds,y
barrage_set_speed
 sta round_speed
 lda barrage_angle,x
 sta round_angle
 stx round_index
 jsr round_velocity
 jmp pellet_move
barrage_expire sec
 rts
barrage_profiles dta 10,13,5,12,10,6
barrage_limits dta 14,5,8,5,4,10
barrage_counts dta 4,12,7,12,10,6
barrage_interval dta 9,22,17,22,33,13
barrage_stride dta 64,21,6,21,25,42
barrage_stride_frac dta 0,85,0,85,154,171
barrage_spin dta 5,10,0,2,3,254
; Sixteenths of a pixel per update at launch.
barrage_speeds dta 14,14,21,14,14,10
barrage_curve dta 0,254,0,128,0,1
barrage_ease dta 0,255,0,0,0,0
barrage_ease_from dta 0,64,0,72,0,64
barrage_ease_to dta 0,84,0,100,0,88
barrage_slot dta 255
barrage_next dta 0
barrage_pattern dta 0
barrage_pending dta 0
barrage_event dta a(0)
barrage_phase dta 0
barrage_volleys dta 0
barrage_timer dta 0
barrage_retreat dta 0
barrage_drift dta 1
waves_to_barrage dta 5
barrage_wait dta 0
wagon_shots dta 0
barrage_left dta 0
barrage_stride_value dta 0
barrage_heading dta 0
barrage_heading_low dta 0
barrage_stride_low dta 0
; Guided missiles have no preset and keep their position remainders here.
barrage_angle :NB dta 0
barrage_age :NB dta 0
round_ox :NB dta 0
round_oy :NB dta 0
round_rightmost :NB dta 0

; Batteries A and B occasionally trade one shell for the studio's aimed fan.
wagon_fire
 lda etype,x
 cmp #2
 beq wagon_check
 cmp #3
 bne wagon_normal
wagon_check
 lda shot_kind
 bne wagon_normal
 lda barrage_slot
 bpl wagon_normal
 inc wagon_shots
 lda wagon_shots
 and #7
 bne wagon_normal
 lda px
 sec
 sbc round_x
 sta travel_x
 lda py
 sec
 sbc round_y
 sta travel_y
 jsr aim_direction
 sta round_angle
 lda shot_speed
 pha
 lda #13
 sta shot_speed
 jsr ordinary_round
 lda round_angle
 sec
 sbc #18
 sta round_angle
 jsr ordinary_round
 lda round_angle
 clc
 adc #36
 sta round_angle
 jsr ordinary_round
 pla
 sta shot_speed
 rts
wagon_normal
 jmp ordinary_round

; Finer bearing for guns: divide the short side by the long one to six bits.
; Steering keeps the coarse table above so that flight paths are unchanged.
aim_direction
 lda travel_x
 jsr abs_a
 sta angle_x
 lda travel_y
 jsr abs_a
 sta angle_y
 cmp angle_x
 bcc aim_shallow
 ldy angle_x
 sta angle_x
 tya
aim_shallow
 php
 ldy #0
 sty aim_ratio
 ldy #6
aim_divide
 asl
 cmp angle_x
 bcc aim_bit
 sbc angle_x
aim_bit
 rol aim_ratio
 dey
 bne aim_divide
 lda aim_ratio
 clc
 adc #1
 lsr
 tay
 lda aim_octant,y
 plp
 jcc angle_signs
 eor #255
 adc #64              ; Carry is set: 64 minus the octant angle.
 jmp angle_signs
aim_ratio dta 0

; Store round_angle at round_speed (sixteenths) as a signed 8.8 pixel velocity.
round_velocity
 ldy round_angle
 lda unit_vector,y
 jsr round_component
 sta bdx,y
 lda product
 sta missile_vx_rem,y
 lda round_angle
 clc
 adc #64
 tay
 lda unit_vector,y
 jsr round_component
 sta bdy,y
 lda product
 sta missile_vy_rem,y
 rts
round_component
 sta signed_input
 lda round_speed
 jsr product_signed
 jsr drag_shift
 ldy round_index
 lda product+1
 rts
round_speed dta 0

; Rotate shot X by a sixteenth of a radian. A is 0 to add to the angle, 255 to subtract.
; The second step uses the updated first component, so the speed holds steady.
turn_shot
 sty turn_saved
 sta turn_sign
 lda bdy,x
 ldy missile_vy_rem,x
 jsr signed_sixteenth
 adc missile_vx_rem,x
 sta missile_vx_rem,x
 lda step_sign,y
 adc bdx,x
 sta bdx,x
 lda turn_sign
 eor #255
 sta turn_sign
 lda bdx,x
 ldy missile_vx_rem,x
 jsr signed_sixteenth
 adc missile_vy_rem,x
 sta missile_vy_rem,x
 lda step_sign,y
 adc bdy,x
 sta bdy,x
 ldy turn_saved
 rts
