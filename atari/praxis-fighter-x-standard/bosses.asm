; Count active stage updates only.
stage_clock
 lda boss_kind
 jne boss_phase_tick
 inw stage_time
 ldx #0
 lda $d014
 and #14
 beq check_minute
 inx
check_minute
 lda stage_time+1
 cmp minute_hi,x
 bne stage_clock_done
 lda stage_time
 cmp minute_lo,x
 bne stage_clock_done
 mwa world resume_world
 mwa event resume_event
 ldx level_index
 inx
 stx boss_kind
 jmp boss_intro
stage_clock_done
 rts
minute_lo dta <3000,<3600
minute_hi dta >3000,>3600

; Preserve player, lives and score. Remove old hazards before handing off.
boss_intro
 jsr clear_arena
 jsr begin_boss_phases
 ldx #0
 lda $d014
 and #14
 beq set_boss_health
 inx
set_boss_health
 lda hp_lo,x
 sta boss_hp
 lda hp_hi,x
 sta boss_hp+1
 jsr reset_watch
 mwa #(eventcount-1) event
 lda worldlo+eventcount-1
 sta world
 lda worldhi+eventcount-1
 sta world+1
 lda #1
 sta mode
 jsr silence
 jsr load_boss_art
 jmp begin_count

load_boss_art
 ldx boss_kind
 lda hull_lo,x
 sta hull_copy+1
 lda hull_hi,x
 sta hull_copy+2
 ldy #159
hull_copy
 lda characters+38*8,y
 sta FONT0+38*8,y
 sta FONT0+$400+38*8,y
 dey
 cpy #$ff
 bne hull_copy
 rts
hull_lo dta <(characters+38*8),<(characters+38*8),<gate_art,<ion_art
hull_hi dta >(characters+38*8),>(characters+38*8),>gate_art,>ion_art

; Alternating crests and troughs share one fall speed. The four-lane
; opening travels at most two lanes between consecutive waves.
gate_fire
 lda boss_clock
 and #31
 bne gate_done
 lda boss_clock
 :5 lsr
 tay
 lda gate_gaps,y
 sta gap_lane
 tya
 and #1
 sta gate_reverse
 lda #2
 sta round_dy
 lda #0
 sta round_dx
 ldy #0
gate_lane
 sty spoke
 tya
 sec
 sbc gap_lane
 cmp #4
 bcc gate_skip
 lda gate_curve,y
 ldy gate_reverse
 beq gate_offset
 eor #15
gate_offset
 clc
 adc mount_y
 sta launch_y
 ldy spoke
 lda gate_positions,y
 jsr walker_round
gate_skip
 ldy spoke
 iny
 cpy #20
 bne gate_lane
gate_done
 rts
gate_reverse dta 0
gate_gaps dta 4,6,8,10,12,10,8,6
gate_positions dta 7,13,19,25,31,37,43,49,55,61,67,73,79,85,91,97,103,109,115,121
gap_lane dta 0

; Ion locks the pilot's current column, warns for 48 updates, then fires
; for 12. Side cannons send a stream of paired drifting shots.
ion_fire
 lda boss_clock
 and #127
 cmp #16
 bne ion_arm
 lda px
 lsr
 lsr
 sta beam_column
 lda #1
 sta beam_phase
 bne ion_wings
ion_arm
 cmp #64
 bne ion_off
 lda #2
 sta beam_phase
 bne ion_wings
ion_off
 cmp #76
 bne ion_wings
 lda #0
 sta beam_phase
ion_wings
 lda beam_phase
 cmp #2
 bne ion_volley
 lda px
 lsr
 lsr
 cmp beam_column
 bne ion_volley
 jsr hit
ion_volley
 lda boss_clock
 and #7
 bne ion_done
 ; Slow sine ribbon from port, quick cosine ribbon from starboard.
 lda boss_clock
 :3 lsr
 and #15
 tay
 lda wing_swing,y
 clc
 adc enx,x
 sta ion_mount
 lda #1
 sta round_dy
 lda #0
 sta round_dx
 lda ion_mount
 sec
 sbc #14
 jsr walker_round
 lda #3
 sta round_dy
 lda ion_mount
 clc
 adc #14
 jmp walker_round
ion_done
 rts
ion_mount dta 0

; One column of static ANTIC glyphs, drawn before hulls and projectiles.
draw_beam
 ldx beam_phase
 beq draw_watch
 lda beam_column
 jsr draw_column
draw_watch
 ldx watch_phase
 beq beam_done
 lda watch_column
 cmp beam_column
 bne draw_column
 cpx beam_phase
 bcc beam_done           ; a warning must never paint over a live Ion beam
draw_column
 sta cell
 lda screen_page
 sta cell+1
 ldy #0
beam_row
 lda beam_tiles-1,x
 sta (cell),y
 tya
 clc
 adc #32
 tay
 bne beam_test
 inc cell+1
beam_test
 lda cell+1
 cmp screen_page
 beq beam_row
 cpy #128
 bne beam_row
beam_done
 rts
beam_tiles dta warning_tile,beam_tile

; Three hits of three damage every six updates at full spread.
boss_hp_pal = 1125
boss_hp_ntsc = 1350
hp_lo dta <boss_hp_pal,<boss_hp_ntsc
hp_hi dta >boss_hp_pal,>boss_hp_ntsc
damage_amount dta 0
stock_damage
 sta damage_amount
 lda etype,y
 cmp #14
 bne damage_normal
 lda spiral_bursts
 cmp burst_limit
 bcs damage_normal
 ; The emitter stays active until its full preset is complete.
 lda ehp,y
 sec
 rts
damage_normal
 lda etype,y
 cmp #11
 beq damage_boss
 lda ehp,y
 sec
 sbc damage_amount
 rts
damage_boss
 lda boss_hp
 sec
 sbc damage_amount
 sta boss_hp
 lda boss_hp+1
 sbc #0
 sta boss_hp+1
 bcc boss_empty
 ora boss_hp
 beq boss_empty
 lda #1
 sec
 rts
boss_empty
 lda #0
 rts

next_level
 jsr clear_arena
 inc level_index
 mwa resume_world world
 mwa resume_event event
 lda #0
 sta stage_time
 sta stage_time+1
 sta wave_kind
 sta wave_tick
 sta boss_kind
 lda #1
 sta mode
 jsr silence
 jmp begin_count

clear_arena
 jsr normal_pellets
 lda #0
 sta watch_phase
 sta beam_phase
 sta frame_ready
 ldx #NEN-1
clear_boss_enemies
 sta ehp,x
 dex
 bpl clear_boss_enemies
 ldx #NB-1
clear_boss_rounds
 sta by,x
 dex
 bpl clear_boss_rounds
 ldx #NS-1
clear_boss_shots
 sta sy,x
 dex
 bpl clear_boss_shots
 rts

; Only a new trigger press can spend the shield.
shield_tick
 lda shield_time
 beq shield_recharge
 dec shield_time
shield_recharge
 lda shield_wait
 ora shield_wait+1
 beq shield_input
 lda shield_wait
 bne shield_dec_low
 dec shield_wait+1
shield_dec_low
 dec shield_wait
 dec shield_fraction
 bne shield_input
 dec shield_seconds
 lda game_hz
 sta shield_fraction
shield_input
 jsr read_fire
 bne shield_pressed
 sta fire_held
 rts
shield_pressed
 lda fire_held
 bne shield_done
 inc fire_held
 lda respawn_time
 bne shield_done
 lda shield_wait
 ora shield_wait+1
 bne shield_done
 lda game_hz
 sta shield_time
 sta shield_fraction
 ldx hull_tier
 lda recharge_seconds,x
 sta shield_seconds
 txa
 asl
 ora tv_index
 tax
 lda recharge_lo,x
 sta shield_wait
 lda recharge_hi,x
 sta shield_wait+1
shield_done
 rts
recharge_lo dta <1500,<1800,<1250,<1500,<1000,<1200
recharge_hi dta >1500,>1800,>1250,>1500,>1000,>1200

; A trigger held through a card must be released before it can spend a shield.
read_fire
 lda $d010
 and #1
 eor #1
 rts

; Compare against a fixed anchor, so slow drift can escape but jitter cannot.
; X remains the firing boss slot. All counters advance only during boss play.
watch_pilot
 lda boss_kind
 beq watch_done
 lda respawn_time
 bne reset_watch
 lda watch_phase
 bne watch_attack
 lda px
 sec
 sbc watch_x
 clc
 adc #4
 cmp #9
 bcs reset_watch
 lda py
 sec
 sbc watch_y
 clc
 adc #4
 cmp #9
 bcs reset_watch
 lda watch_time
 bne watch_dec
 dec watch_time+1
watch_dec
 dec watch_time
 lda watch_time
 ora watch_time+1
 bne watch_done
 lda px
 lsr
 lsr
 sta watch_column
 lda #1
 sta watch_phase
 ldy #25
 lda $d014
 and #14
 beq watch_delay
 ldy #30
watch_delay
 sty watch_frames
watch_done
 rts

reset_watch
 lda px
 sta watch_x
 lda py
 sta watch_y
 lda #0
 sta watch_phase
 lda $d014
 and #14
 beq watch_pal
 mwa #180 watch_time
 rts
watch_pal
 mwa #150 watch_time
 rts

watch_attack
 dec watch_frames
 bne watch_collision
 lda watch_phase
 cmp #2
 beq reset_watch
 inc watch_phase
 ldy #10
 lda $d014
 and #14
 beq watch_live
 ldy #12
watch_live
 sty watch_frames
watch_collision
 lda watch_phase
 cmp #2
 bne watch_done
 lda px
 lsr
 lsr
 cmp watch_column
 bne watch_done
 jmp hit
