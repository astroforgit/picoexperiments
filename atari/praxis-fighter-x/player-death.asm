; Collision input: A,Y = contact point. X belongs to the collision loop.
player_hit
 sty impact_y
 ldy iframes
 bne death_return
 ldy death_age
 bne death_return
 sec
 sbc px
 sta travel_x
 lda impact_y
 sec
 sbc py
 sta travel_y
 ora travel_x
 beq centred_cross
 jsr direction
 clc
 adc #16
 lsr
 lsr
 lsr
 lsr
 lsr
 tay
 lda impact_dx,y
 clc
 adc px
 sta cross_x
 lda impact_dy,y
 clc
 adc py
 jmp impact_position
centred_cross
 lda px
 sta cross_x
 lda py
impact_position
 sta cross_y
 ldy #1
 lda $d300
 and #8
 beq loss_right
 lda $d300
 and #4
 bne loss_bank
 dey
 jmp loss_bank
loss_right iny
loss_bank sty loss_pose
 ; The original death path decrements the idle shot counter through $ff.
 lda #0
 sta fx_primary
 lda #2
 sta death_age
 lda #0
 sta charge
death_return rts

advance_death
 inc death_age
 lda death_age
 cmp #32
 beq ship_breakup
 bcc death_return
 cmp #death_end
 beq loss_finished
 ; Advance the world once between each of the six original hit-stop pauses.
 cmp #59
 bcs loss_world_tick
 ldy #4
check_loss_tick
 cmp loss_ticks,y
 beq loss_world_tick
 dey
 bpl check_loss_tick
 rts
loss_world_tick jmp gun_idle
loss_finished
 lda #1          ; Silence the loss sweep on the next sound tick.
 sta fx_primary
 lda #0
 sta death_age
 lda lives
 beq death_over
 lda #122
 sta py
 lda #100
 sta iframes
 rts
death_over
 jmp offer_continue
ship_breakup
 dec lives
 lda #0
 sta active_missiles
 ldx #NB-1
clear_hostile
 sta by,x
 dex
 bpl clear_hostile
 rts

