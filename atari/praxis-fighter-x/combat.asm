silence
 .ifdef STOCK_ATARI
 lda #0
 sta $d201
 sta $d203
 sta $d205
 sta $d207
 sta fx_primary
 sta fx_secondary
 sta fx_impact
 sta fx_heavy
 .else
 ldx #7
 lda #0
silence_voice
 sta $d200,x
 sta fx_primary,x
 dex
 bpl silence_voice
 .endif
 rts

reset
 .ifndef STOCK_ATARI
 ldx starting_pilot
 jsr pilot_select
 lda #initial_credits
 sta credits_left
 mwa #5988 wave_scroll
 mwa #0 wave_event
 lda #0
 sta wave_kind_lock
 sta wave_midboss
 jsr barrage_reset
reset_run
 .endif
 ldx #endstate-state-1
 lda #0
reset_loop
 sta state,x
 dex
 cpx #$ff
 bne reset_loop
 ldx #NB-1
clearbul
 sta by,x
 dex
 bpl clearbul
 lda #3
 sta lives
 .ifndef STOCK_ATARI
 jsr reset_cart
 .endif
 mwa #5988 world
 mwa #0 event
 lda #64
 sta px
 lda #100
 sta py
 jmp silence

update
 .ifndef STOCK_ATARI
 lda death_age
 beq live_update
 jmp advance_death
live_update
 lda iframes
 cmp #105
 jcs continue_entry
 .endif
 .ifdef STOCK_ATARI
 lda respawn_time
 beq pilot_ready
 jsr recovery_tick
 jmp gun_idle
pilot_ready
 .endif
 lda chain_timer
 beq chain_idle
 dec chain_timer
 bne chain_idle
 lda #0
 sta chain
chain_idle
 ; Poll held levels every update so overlapping sources charge continuously.
 lda $d20f
 and #8
 beq charging
 .ifdef STOCK_ATARI
 lda $d011
 beq charging
 lda PADDL0
 eor pot_rest
 bmi charging
 lda PADDL0+1
 eor pot_rest+1
 bmi charging
 .else
 lda fire2_ready
 beq bomb_released
 lda PADDL0
 cmp #9
 bcc charging
bomb_released
 .endif
 .ifdef STOCK_ATARI
 lda charge
 cmp #18
 bcc discharge
 lda #blast-fx_table
 sta fx_secondary
 jsr lock_shot
discharge
 lda #0
 sta charge
 beq movement
charging
 lda charge
 cmp #18
 bcs movement
 inc charge
 lda charge
 cmp #18
 bne movement
 lda #charge_chirp-fx_table
 sta fx_secondary
 .else
 jsr release_bomb
 jmp movement
charging
 jsr charge_bomb

 .endif
movement
 lda $d300
 lsr
 bcs not_up
 ldx py
 cpx #4
 bcc not_up
 dec py
 ldx charge
 bne focus_dec_py
 dec py
focus_dec_py
not_up lsr
 bcs not_down
 ldx py
 cpx #122
 bcs not_down
 inc py
 ldx charge
 bne focus_inc_py
 inc py
focus_inc_py
not_down lsr
 bcs not_left
 ldx px
 cpx #14
 bcc not_left
 dec px
 ldx charge
 bne focus_dec_px
 dec px
focus_dec_px
not_left lsr
 bcs not_right
 ldx px
 cpx #114
 bcs not_right
 inc px
 ldx charge
 bne focus_inc_px
 inc px
focus_inc_px
not_right
 lda iframes
 beq can_fire
 dec iframes
can_fire
 .ifndef STOCK_ATARI
 lda $d010
 bne gun_idle
 .endif
 lda cooldown
 bne gun_tick
 lda volley
 and #3
 tax
 lda py
 sta sy,x
 sta sy+4,x
 sta sy+8,x
 lda px
 sta sx,x
 sec
 sbc #3
 sta sx+4,x
 clc
 adc #6
 sta sx+8,x
 inc volley
 lda #6
 sta cooldown
 lda #laser-fx_table
 sta fx_primary
gun_tick
 dec cooldown
gun_idle
 .ifdef STOCK_ATARI
 lda boss_kind
 bne classic_scroll
 jsr schedule_formation
 lda wave_kind
 jne spawn_done
classic_scroll
 .endif
 .ifdef STOCK_ATARI
 ; One terrain pixel per second TV frame.
 lda ticks
 and #1
 bne spawn
 lda world
 ora world+1
 beq spawn
 lda world
 bne world_low
 dec world+1
world_low
 dec world

 .else
 jsr rank_step
 jsr barrage_clock
 jcs spawn_done
 jsr scroll_cart
 .endif
spawn
 ldy #0
 lda event+1
 cmp #>eventcount
 bne spawn_read
 lda event
 cmp #<eventcount
 jeq spawn_done
spawn_read
 mwa #worldhi ptr
 jsr event_byte
 cmp world+1
 jcc spawn_done
 bne spawn_ready
 mwa #worldlo ptr
 jsr event_byte
 cmp world
 jcc spawn_done
spawn_ready
 .ifndef STOCK_ATARI
 jsr remember_wave
 lda barrage_pending
 jne spawn_done
 lda barrage_slot
 jpl spawn_done
 .endif
 mwa #spawntype ptr
 jsr event_byte
 .ifdef STOCK_ATARI
 cmp #12
 .else
 cmp #13
 .endif
 bcs skip_event
 tay
 ldx #NEN-1
 .ifdef STOCK_ATARI
 ; All enemy slots are available during the classic wave.
 .endif
find_enemy
 lda ehp,x
 beq add_enemy
 dex
 bpl find_enemy
 ; Hold the final boss event until a slot is available.
 cpy #11
 jeq spawn_done
 bne skip_event
add_enemy
 .ifdef STOCK_ATARI
 cpy #11
 bne stock_hull
 lda #0
 sta boss_clock
stock_hull
 .endif
 lda #0
 sta hitflash,x
 lda health,y
 sta ehp,x
 tya
 sta etype,x
 lda enemytype,y
 tay
 lda widths,y
 sta hitw,x
 lsr
 sta hitx,x
 lda heights,y
 sta hith,x
 lsr
 sta hity,x
 mwa #spawnx ptr
 jsr event_byte
 sta enx,x
 .ifdef STOCK_ATARI
 mwa #pattern ptr
 jsr event_byte
 sta epat,x
 lda #2
 sta eny,x
 .else
 jsr init_actor
 .endif
skip_event
 inw event
 jmp spawn
spawn_done
 .ifndef STOCK_ATARI
 jsr walker_midpoint
 .endif
 .ifdef STOCK_ATARI
 lda #NB-1
 sta free_round
 .endif
 ldx #NEN-1
enemy_loop
 lda ehp,x
 jeq enemy_next
 .ifdef STOCK_ATARI
 lda etype,x
 cmp #11
 bne enemy_scroll
 lda eny,x
 cmp #26
 bcs enemy_attack
enemy_scroll
 lda ticks
 and #1
 bne enemy_attack
 inc eny,x
 lda eny,x
 cmp #126
 bcc enemy_attack
 lda #0
 sta ehp,x
 jeq enemy_next
enemy_attack
 ; Fly the smaller craft across the firing lanes. Heavy turrets scroll with terrain.
 lda etype,x
 cmp #1
 bne fire_phase
 lda ticks
 and #3
 bne fire_phase
 lda epat,x
 eor eny,x
 and #16
 beq drift_left
 lda enx,x
 cmp #118
 bcs fire_phase
 inc enx,x
 bne fire_phase
drift_left
 lda enx,x
 cmp #9
 bcc fire_phase
 dec enx,x
fire_phase
 .ifdef STOCK_ATARI
 lda etype,x
 cmp #14
 bne check_ribbon
 jsr barrage_attack
 jmp enemy_contact
check_ribbon
 cmp #12
 bcc check_walker
 jsr formation_attack
 jmp enemy_contact
check_walker
 cmp #11
 bne ordinary_fire
 jsr walker_fire
 jmp enemy_contact
ordinary_fire
 .endif
 txa
 asl
 asl
 clc
 adc ticks
 adc epat,x
 ldy etype,x
 cpy #11
 bne standard_rate
 and #15
 jmp test_rate
standard_rate
 and #31
test_rate
 bne enemy_contact
 .ifdef STOCK_ATARI
 lda py
 sec
 sbc eny,x
 bcc enemy_contact
 cmp #38
 bcc enemy_contact
 .endif
 stx slot
 ldy #0
 jsr emit
 ldy #1
 jsr emit
 ldy #2
 jsr emit

 ldx slot
 .else
 cpx barrage_slot
 bne cartridge_actor
 jsr barrage_step
 jmp actor_contact_ready
cartridge_actor
 jsr step_actor
actor_contact_ready
 lda visible,x
 jeq enemy_next
 .endif
enemy_contact
 .ifdef STOCK_ATARI
 lda px
 sec
 sbc enx,x
 clc
 adc #4
 cmp #9
 bcs enemy_next
 lda py
 sec
 sbc eny,x
 clc
 adc #4
 cmp #9
 bcs enemy_next
 .else
 ldy cfg,x
 lda cfg_contact,y
 beq enemy_next
 lda var_nv,x
 bne enemy_next
 lda px
 sec
 sbc enx,x
 sec
 sbc cfg_hitoffx,y
 cmp hitw,x
 bcs enemy_next
 lda py
 sec
 sbc eny,x
 sec
 sbc cfg_hitoffy,y
 cmp hith,x
 bcs enemy_next
 lda enx,x
 ldy eny,x
 .endif
 jsr hit
enemy_next
 dex
 bmi enemies_done
 jmp enemy_loop
enemies_done
 .ifndef STOCK_ATARI
 jsr hit_links
 jsr step_bomb
 .endif
 .ifdef STOCK_ATARI
 lda px
 sec
 sbc #2
 sta round_left+1
 clc
 adc #5
 sta round_right+1
 .else
 lda #0
 sta missile_count
 .endif
 ldx #NB-1
bullet_loop
 lda by,x
 beq bullet_next
 .ifdef STOCK_ATARI
 ldy bdy,x
 cpy #2
 bne variable_speed
 clc
 adc #2
 jmp round_height
variable_speed
 cpy #RIBBON
 bcc normal_speed
 cpy #SPIRAL
 bcc is_ribbon
 jmp advance_spoke
is_ribbon
 jmp advance_ribbon
normal_speed
 tya
 beq advance_round
 ldy boss_kind
 cpy #3
 bne advance_round
bend_round
 lda by,x
 and #63
 tay
 lda bdy,x
 cmp #1
 beq bend_slow_round
 lda fast_step,y
 jmp store_round_step
bend_slow_round
 lda slow_step,y
store_round_step
 sta bdx,x
 lda bdy,x
advance_round
 clc
 adc by,x
round_height
 cmp #123
 bcs drop_bullet
 sta by,x
 lda bx,x
 clc
 adc bdx,x
 cmp #123
 bcs drop_bullet
 sta bx,x
round_left
 cmp #0
 bcc bullet_next
round_right
 cmp #0
 .else
 jsr move_pellet
 bcs drop_bullet
 lda bx,x
 sec
 sbc px
 clc
 adc #2
 cmp #5
 .endif
 bcs bullet_next
 lda by,x
 sec
 sbc py
 clc
 adc #2
 cmp #5
 bcs bullet_next
 .ifndef STOCK_ATARI
 lda bx,x
 ldy by,x
 .endif
 jsr hit
drop_bullet
 lda #0
 sta by,x
bullet_next
 dex
 bpl bullet_loop
 .ifdef STOCK_ATARI
 jsr index_targets
 .endif
 .ifndef STOCK_ATARI
 lda death_age
 beq shots_live
 rts
shots_live
 ; Build a descending chain of visible targets once for all twelve shots.
 ; Recheck HP and protection on each hit, since an earlier shot can change them.
 lda #255
 sta shot_head
 ldx #0
index_visible
 lda visible,x
 beq next_visible
 lda ehp,x
 beq next_visible
 lda shot_head
 sta shot_link,x
 stx shot_head
next_visible
 inx
 cpx #NEN
 bne index_visible
 .endif
 ldx #NS-1
shots_loop
 lda sy,x
 jeq shot_next
 sec
 sbc #6
 jeq kill_shot
 jcc kill_shot
 sta sy,x
 lda sx,x
 clc
 adc shot_dx,x
 cmp #122
 jcs kill_shot
 sta sx,x
 .ifndef STOCK_ATARI
 jsr shoot_missile
 jcs kill_shot
 .endif
 .ifdef STOCK_ATARI
 ldy sy,x
 lda band_offset,y
 tay
 lda band_count,y
 jeq shot_next
 clc
 adc band_start,y
 sta candidate
 .else
 ldy shot_head
 jmi shot_next
 .endif
check_enemy
 .ifdef STOCK_ATARI
 ldy candidate
 lda targets-1,y
 tay
 .endif
 .ifndef STOCK_ATARI
 lda var_nv,y
 bne check_next
 .endif
 lda ehp,y
 beq check_next
 .ifdef STOCK_ATARI
 lda enx,y
 sec
 sbc sx,x
 clc
 adc hitx,y
 cmp hitw,y
 bcs check_next
 lda eny,y
 sec
 sbc sy,x
 clc
 adc hity,y
 cmp hith,y
 bcs check_next
 .else
 sty victim
 lda cfg,y
 tay
 lda sx,x
 sec
 sbc cfg_hitoffx,y
 clc
 adc #2
 ldy victim
 sec
 sbc enx,y
 sta shot_overlap
 lda hitw,y
 clc
 adc #5
 cmp shot_overlap
 bcc check_next
 lda cfg,y
 tay
 lda sy,x
 sec
 sbc cfg_hitoffy,y
 clc
 adc #2
 ldy victim
 sec
 sbc eny,y
 sta shot_overlap
 lda hith,y
 clc
 adc #7
 cmp shot_overlap
 bcc check_next
 .endif
 .ifdef STOCK_ATARI
 lda #3
 jsr stock_damage
 .else
 jsr knockback
 lda #1
 jsr cart_damage
 .endif
 beq defeated
 bcs damage
defeated
 .ifndef STOCK_ATARI
 jsr cart_kill
 .endif
 lda etype,y
 cmp #11
 bne regular_kill
 lda #3
 sta mode
 lda #1
 sta latch
regular_kill
 jsr add_score
 lda #0
damage
 jsr record_hit
 jmp kill_shot
check_next
 .ifdef STOCK_ATARI
 dec candidate
 lda candidate
 and #15
 bne check_enemy
 .else
 lda shot_link,y
 tay
 jpl check_enemy
 .endif
 jmp shot_next
kill_shot
 lda #0
 sta sy,x
shot_next
 dex
 jpl shots_loop
 rts

 .ifdef STOCK_ATARI
; Charge attack picks the closest horizontal alignment ahead of the fighter.
lock_shot
 ldx #NEN-1
 ldy #$ff
 lda #25
 sta tmp
lock_scan
 lda ehp,x
 beq lock_next
 lda eny,x
 cmp py
 bcs lock_next
 lda enx,x
 sec
 sbc px
 bcs lock_abs
 eor #$ff
 clc
 adc #1
lock_abs
 cmp tmp
 bcs lock_next
 sta tmp
 txa
 tay
lock_next
 dex
 bpl lock_scan
 cpy #$ff
 beq lock_done
 lda #12
 jsr stock_damage
 beq lock_kill
 bcs lock_damage
lock_kill
 lda etype,y
 cmp #11
 bne lock_score
 lda #3
 sta mode
 lda #1
 sta latch
lock_score
 jsr add_score
 lda #0
lock_damage
 .endif
record_hit
 sta ehp,y
 beq explosion
 lda fx_impact
 bne hit_art
 lda #impact-fx_table
 bne start_impact
explosion
 .ifdef STOCK_ATARI
 lda #burst-fx_table
 .else
 jsr kill_sound
 jmp hit_art
 .endif
start_impact
 sta fx_impact
hit_art
 lda #3
 sta hitflash,y
lock_done rts
add_score
 lda #120
 sta chain_timer
 lda chain
 cmp #9
 bcs chain_full
 inc chain
chain_full
 lda chain
 clc
 adc score
 sta score
 lda score
 cmp #10
 bcc score_done
 sec
 sbc #10
 sta score
 inc score+1
 lda score+1
 cmp #10
 bcc score_done
 lda #0
 sta score+1
 inc score+2
 lda score+2
 cmp #10
 bcc score_done
 lda #0
 sta score+2
 .ifndef STOCK_ATARI
 inc score+3
 lda score+3
 cmp #10
 bcc score_done
 lda #0
 sta score+3
 .endif
score_done rts

hit
 .ifndef STOCK_ATARI
 jmp player_hit
 .else
 lda mode
 cmp #1
 bne hit_done
 lda respawn_time
 ora shield_time
 bne hit_done
 lda iframes
 bne hit_done
 lda #ship_loss-fx_table
 sta fx_heavy
 lda meter_mode
 beq start_recovery
 lda #100
 sta iframes
 dec lives
 bne hit_done
 lda #2
 sta mode
 lda #1
 sta latch
hit_done rts
start_recovery
 dec lives
 lda #8
 sta respawn_time
 rts
emit
 lda deltax,y
 sta tmp
 lda epat,x
 and #1
 beq emit_find
 lda px
 sec
 sbc enx,x
 bcc aim_left
 cmp #13
 bcc emit_find
 inc tmp
 bcs emit_find
aim_left
 cmp #244
 bcs emit_find
 dec tmp
emit_find
 ldy free_round
 bmi emit_done
emit_slot
 lda by,y
 beq emit_new
 dey
 bpl emit_slot
 sty free_round
emit_done
 rts
emit_new
 lda eny,x
 sta by,y
 lda enx,x
 sta bx,y
 lda tmp
 sta bdx,y
 lda #3
 sta bdy,y
 dey
 sty free_round
 rts
 .endif
event_byte
 clc
 lda ptr
 adc event
 sta ptr
 lda ptr+1
 adc event+1
 sta ptr+1
 ldy #0
 lda (ptr),y
 rts
