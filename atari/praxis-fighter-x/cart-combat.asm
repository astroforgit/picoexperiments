; Native player secondary weapon. Charge indexes the cart's range/radius curves.
reset_cart
 jsr ground_reset
 lda #0
 sta bomb_age
 sta death_age
 sta splash_clock
 sta active_missiles
 sta bomb_delay
 sta scroll_frac
 sta global_t1
 sta global_tg
 sta global_tn
 sta midboss_down
 lda #64
 sta leg_mid_x
 lda #0
 sta leg_mid_y
 sta walker_phase
 sta walker_frac
 lda #255
 sta lone_pod
 sta walker_left_slot
 sta walker_right_slot
 sta walker_body
 lda #90
 sta walker_distance
 lda #10
 sta global_ag
 sta rank_value
 lda #52
 sta global_aw
 lda #91
 sta rng
 rts

charge_bomb
 lda bomb_delay
 bne charge_done_tick
 lda charge
 cmp #128
 bcs charge_done_tick
 inc charge
 lda charge
 cmp #18
 bne charge_done_tick
 lda #charge_chirp-fx_table
 sta fx_secondary
charge_done_tick rts

release_bomb
 ldy charge
 beq bomb_return
 lda #bomb_launch-fx_table
 sta fx_secondary
 lda px
 sta bomb_x
 lda py
 sec
 sbc #2
 sta bomb_origin
 lda bomb_range,y
 sta bomb_distance
 lda #1
 sta bomb_age
 lda #24
 sta bomb_delay
 lda #0
 sta charge
bomb_return rts

step_bomb
 jsr advance_splash
 lda bomb_delay
 beq bomb_time
 dec bomb_delay
bomb_time
 ldy bomb_age
 beq bomb_return
 cpy #21
 bcc bomb_travel
 lda bomb_origin
 sec
 sbc bomb_distance
 sta bomb_y
 jmp explode_bomb
bomb_travel
 lda bomb_distance
 sta multiply_value
 lda bomb_progress-1,y
 jsr multiply_high
 sta tmp
 lda bomb_origin
 sec
 sbc tmp
 sta bomb_y
 ldy #NEN-1
bomb_contact
 lda visible,y
 beq bomb_contact_next
 lda ehp,y
 beq bomb_contact_next
 lda var_nv,y
 bne bomb_contact_next
 ldx cfg,y
 lda cfg_ground,x
 bne bomb_contact_next
 lda bomb_x
 sec
 sbc enx,y
 jsr abs_a
 cmp hitx,y
 bcs bomb_contact_next
 lda bomb_y
 sec
 sbc eny,y
 jsr abs_a
 cmp hity,y
 bcs bomb_contact_next
 jmp explode_bomb
bomb_contact_next
 dey
 bpl bomb_contact
 inc bomb_age
 rts

; Unsigned 8 x 8 high byte.
multiply_high
 sta multiplier
 lda #0
 ldy #8
multiply_loop
 lsr multiplier
 bcc multiply_shift
 clc
 adc multiply_value
multiply_shift
 ror
 dey
 bne multiply_loop
 rts

explode_bomb
 lda #0
 sta bomb_age
 lda #blast-fx_table
 sta fx_secondary
 lda #1
 sta splash_clock
 lda bomb_x
 sta splash_x
 lda bomb_y
 sta splash_y
 lda world
 sta splash_world
 lda #10
 jsr set_radius
 jsr capture_blast
 lda #22
 jsr set_radius
 jsr capture_blast
 ldx #NB-1
clear_pellets
 lda by,x
 beq next_pellet
 sec
 sbc bomb_y
 jsr abs_a
 cmp #12
 bcs next_pellet
 tay
 lda square_lo,y
 sta pellet_dist
 lda bx,x
 sec
 sbc bomb_x
 jsr abs_a
 cmp #12
 bcs next_pellet
 tay
 lda square_lo,y
 clc
 adc pellet_dist
 bcs next_pellet
 cmp #144
 bcs next_pellet
 lda round_type,x
 cmp #1
 bne clear_pellet_slot
 dec active_missiles
clear_pellet_slot lda #0
 sta by,x
next_pellet
 dex
 bpl clear_pellets
 rts
set_radius
 sta blast_radius
 tay
 lda square_lo,y
 sta radius_squared
 lda square_hi,y
 sta radius_squared+1
 rts
capture_blast
 ldy #NEN-1
blast_scan
 lda visible,y
 beq blast_next
 lda ehp,y
 beq blast_next
 lda bomb_x
 sec
 sbc enx,y
 jsr abs_a
 sec
 sbc hitx,y
 bcs blast_dx
 lda #0
blast_dx
 cmp blast_radius
 bcs blast_next
 tax
 lda square_lo,x
 sta blast_sum
 lda square_hi,x
 sta blast_sum+1
 lda bomb_y
 sec
 sbc eny,y
 jsr abs_a
 sec
 sbc hity,y
 bcs blast_dy
 lda #0
blast_dy
 cmp blast_radius
 bcs blast_next
 tax
 lda square_lo,x
 clc
 adc blast_sum
 sta tmp
 lda square_hi,x
 adc blast_sum+1
 cmp radius_squared+1
 bcc blast_hit
 bne blast_next
 lda tmp
 cmp radius_squared
 bcs blast_next
blast_hit
 lda blast_radius
 cmp #10
 bne queue_outer
 lda #1
 sta inner_hits,y
queue_outer
 lda #1
 sta outer_hits,y
blast_next
 dey
 jpl blast_scan
 rts

advance_splash
 lda splash_clock
 beq splash_done
 inc splash_clock
 cmp #9
 beq splash_inner
 cmp #13
 bne splash_done
 lda #0
 sta splash_clock
 lda #22
 bne splash_radius
splash_inner lda #10
splash_radius
 jsr set_radius
 lda bomb_x
 pha
 lda bomb_y
 pha
 lda splash_x
 sta bomb_x
 lda splash_world
 sec
 sbc world
 clc
 adc splash_y
 sta bomb_y
 lda #1
 jsr ground_blast
 pla
 sta bomb_y
 pla
 sta bomb_x
 ldy #NEN-1
apply_splash
 lda blast_radius
 cmp #10
 bne apply_outer
 lda inner_hits,y
 beq splash_next
 lda #0
 sta inner_hits,y
 jmp splash_damage
apply_outer
 lda outer_hits,y
 beq splash_next
 lda #0
 sta outer_hits,y
splash_damage
 lda ehp,y
 beq splash_next
 lda #10
 jsr cart_damage
 beq splash_kill
 bcs splash_store
splash_kill
 jsr cart_kill
 jsr add_score
 lda #0
splash_store
 jsr record_hit
splash_next
 dey
 bpl apply_splash
splash_done rts

splash_clock dta 0
splash_x dta 0
splash_y dta 0
splash_world dta 0
blast_radius dta 0
radius_squared dta a(0)
pellet_dist dta 0
inner_hits :NEN dta 0
outer_hits :NEN dta 0
abs_a
 bpl abs_done
 eor #255
 clc
 adc #1
abs_done rts

draw_target
 ldy charge
 beq draw_bomb
 lda px
 sta ex
 lda py
 sec
 sbc #2
 sec
 sbc bomb_range,y
 sta ey
 ldx ring_frame,y
 jsr clipped_center
draw_bomb
 ldy splash_clock
 beq draw_flight
 ldx blast_frame,y
 lda splash_x
 sta ex
 lda splash_world
 sec
 sbc world
 clc
 adc splash_y
 sta ey
 jsr clipped_center
draw_flight
 ldy bomb_age
 beq done_target
 ldx bomb_art_by_age,y
 lda bomb_x
 sta ex
 lda bomb_y
 sta ey
 jmp clipped_center
done_target rts

; Clip the sprite source and destination together at the playfield edges.
clipped_center
 lda widths,x
 sta cmd+3
 sta clip_w
 lsr
 sta tmp
 lda ex
 sec
 sbc tmp
 sta ex
 lda heights,x
 sta clip_h
 lsr
 sta tmp
 lda ey
 sec
 sbc tmp
 sta ey
 lda srclo,x
 sta cmd
 lda srcmid,x
 sta cmd+1
 lda srchi,x
 sta cmd+2
 lda ex
 bpl clip_bottom_top
 clc
 adc clip_w
 beq done_target
 bmi done_target
 sta clip_w
 lda ex
 jsr abs_a
 jsr clip_advance
 lda #0
 sta ex
clip_bottom_top
 lda ey
 bpl clip_right
 clc
 adc clip_h
 beq done_target
 bmi done_target
 sta clip_h
 ldy ey
clip_rows
 lda cmd+3
 jsr clip_advance
 iny
 bne clip_rows
 sty ey
clip_right
 lda #128
 sec
 sbc ex
 cmp clip_w
 bcs clip_bottom
 sta clip_w
clip_bottom
 lda #128
 sec
 sbc ey
 cmp clip_h
 bcs clip_ready
 sta clip_h
clip_ready
 ldx clip_w
 dex
 stx cmd+12
 ldx clip_h
 dex
 stx cmd+14
 lda #1
 sta cmd+20
 jmp command
clip_advance
 clc
 adc cmd
 sta cmd
 bcc clip_advanced
 inc cmd+1
 bne clip_advanced
 inc cmd+2
clip_advanced rts

bomb_age dta 0
bomb_delay dta 0
bomb_distance dta 0
bomb_origin dta 0
bomb_y dta 0
bomb_x dta 0
multiply_value dta 0
multiplier dta 0
blast_sum dta a(0)
clip_w dta 0
clip_h dta 0
square_lo :25 dta <(#*#)
square_hi :25 dta >(#*#)

