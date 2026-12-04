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
 inc barrage_volleys
 lda barrage_interval,y
 sta barrage_timer
 lda barrage_counts,y
 sta barrage_left
 lda barrage_stride,y
 sta barrage_stride_value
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
 jsr direction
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
 lda #0
 sta round_fx,y
 sta round_fy,y
 sta barrage_age,y
 lda barrage_heading
 sta barrage_angle,y
 sec
 sbc barrage_stride_value
 sta barrage_heading
 lda barrage_pattern
 ora #128
 sta round_type,y
 dec barrage_left
 bne barrage_next_slot
barrage_step_done rts

; Refresh velocity every eight updates and integrate with the existing 4-bit fractions.
; Each shot keeps its own preset and launch angle across wave transitions.
barrage_move
 and #7
 tay
 lda barrage_age,x
 cmp #248
 jcs barrage_expire
 inc barrage_age,x
 and #7
 jne barrage_integrate
 lda barrage_speeds,y
 sta barrage_speed
 lda barrage_angle,x
 cpy #1
 bne barrage_ring
 sec
 sbc #5
 ldy barrage_age,x
 cpy #64
 bcc barrage_store_angle
 dec barrage_speed
 jmp barrage_store_angle
barrage_ring
 cpy #3
 bne barrage_delay
 ldy barrage_age,x
 cpy #72
 bcc barrage_wobble
 inc barrage_speed
barrage_wobble
 pha
 tya
 lsr
 lsr
 lsr
 and #7
 tay
 pla
 clc
 adc barrage_sine,y
 jmp barrage_velocity
barrage_delay
 cpy #4
 bne barrage_vortex
 ldy barrage_age,x
 cpy #40
 bcs barrage_rush
 ldy #0
 sty barrage_speed
 beq barrage_velocity
barrage_rush
 cpy #80
 bcc barrage_velocity
 inc barrage_speed
 bne barrage_velocity
barrage_vortex
 cpy #5
 bne barrage_velocity
 clc
 adc #6
 ldy barrage_age,x
 cpy #64
 bcc barrage_store_angle
 inc barrage_speed
barrage_store_angle
 sta barrage_angle,x
barrage_velocity
 pha
 lda barrage_speed
 :5 asl
 sta barrage_speed_offset
 pla
 lsr
 lsr
 lsr
 ora barrage_speed_offset
 tay
 lda barrage_cos,y
 sta bdx,x
 tya
 and #31
 clc
 adc #8
 and #31
 ora barrage_speed_offset
 tay
 lda barrage_cos,y
 sta bdy,x
barrage_integrate
 jmp pellet_move
barrage_expire sec
 rts
barrage_profiles dta 10,13,5,12,10,6
barrage_limits dta 14,5,8,5,4,10
barrage_counts dta 4,12,7,12,10,6
barrage_interval dta 9,22,17,22,33,13
barrage_stride dta 64,21,6,21,26,43
barrage_spin dta 5,10,0,2,3,254
barrage_speeds dta 2,2,3,2,3,1
barrage_sine dta 0,2,2,1,0,254,254,255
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
barrage_speed dta 0
barrage_speed_offset dta 0
barrage_angle :NB dta 0
barrage_age :NB dta 0
barrage_cos
 dta 2,2,2,2,1,1,1,0,0,0,255,255,255,254,254,254,254,254,254,254,255,255,255,0,0,0,1,1,1,2,2,2
 dta 10,10,9,8,7,6,4,2,0,254,252,250,249,248,247,246,246,246,247,248,249,250,252,254,0,2,4,6,7,8,9,10
 dta 14,14,13,12,10,8,5,3,0,253,251,248,246,244,243,242,242,242,243,244,246,248,251,253,0,3,5,8,10,12,13,14
 dta 21,21,19,17,15,12,8,4,0,252,248,244,241,239,237,235,235,235,237,239,241,244,248,252,0,4,8,12,15,17,19,21
 dta 29,28,27,24,21,16,11,6,0,250,245,240,235,232,229,228,227,228,229,232,235,240,245,250,0,6,11,16,21,24,27,28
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
 jsr direction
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
