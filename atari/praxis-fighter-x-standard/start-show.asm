; SpeedMaza RMT uses $6b..$7c. Its fixed-address image is included below.
; Run the tune at 50 Hz in either TV standard.
music_frame
 lda music_off
 jne quiet_music
 jsr score_frame
 lda blink_off
 jne steady_palette
 lda score_ctrl+2
 and #$0f
 tax
 lda star_pulse,x
 sta $d019
 lda hull_pulse,x
 sta $d017
 ; Flash Speed Maza's road colour on the attack of tracker voice 3.
 ldy #0
 lda mode
 cmp #1
 bne set_backdrop
 cpx #5
 bcc set_backdrop
 lda previous_volume
 cmp #5
 bcs set_backdrop
 ldy #$6e
set_backdrop
 stx previous_volume
 sty $d01a
 lda #$0e
 cpy #0
 beq set_round_colour
 lda #$02              ; keep incoming rounds visible on bright violet
set_round_colour
 sta $d018
 jmp title_ink
previous_volume dta 0
module_hi dta $50,$57,$57,$57
song_line dta 0,0,$28,$25
current_song dta $ff
sixth dta 0
star_pulse dta $82,$82,$82,$82,$84,$84,$84,$84,$86,$86,$86,$86,$88,$88,$88,$88
hull_pulse dta $36,$36,$36,$36,$38,$38,$38,$38,$38,$38,$3a,$3a,$3a,$3a,$3a,$3a

; Advance every envelope, but mix at most one effect. Later slots have
; priority (ship loss, impact, special, gun). The laser lasts two ticks.
mix_combat_sound
 lda #0
 sta mix_effect
 ldx #0
mix_envelope
 ldy fx_primary,x
 beq mix_next
 lda fx_table+1,y
 beq mix_save
 sty mix_effect
 iny
 iny
 tya
 cpx #0
 bne mix_save
 cmp #laser-fx_table+4
 bne mix_save
 lda #0
mix_save
 sta fx_primary,x
mix_next
 inx
 inx
 cpx #8
 bne mix_envelope
 ldy mix_effect
 beq mix_done
 lda music_off
 beq mix_tracker
 ldx #0
 beq mix_control_channel
mix_tracker
 ; The four music volume shadows are contiguous. Never displace a note
 ; above volume 2 or write a silence marker into a music channel.
 lda #3
 sta mix_limit
 ldx #3
mix_find
 lda score_ctrl,x
 and #15
 cmp mix_limit
 bcs mix_skip
 stx mix_channel
 sta mix_limit
 beq mix_play
mix_skip
 dex
 bpl mix_find
 lda mix_limit
 cmp #3
 beq mix_done
mix_play
 lda mix_channel
 asl
 tax
mix_control_channel
 lda fx_table,y
 sta $d200,x
 lda fx_table+1,y
 cpy #laser-fx_table
 beq mix_laser
 cpy #laser-fx_table+2
 bne mix_control
 lda #$a2
 bne mix_control
mix_laser
 lda #$a4
mix_control
 sta $d201,x
mix_done
 rts
mix_limit dta 0
mix_channel dta 0
mix_effect dta 0

begin_loss
 lda #3
 bne start_card
begin_cheer
 lda #2
 bne start_card
begin_count
 lda #1
start_card
 sta counting
 jsr ship_off
 jsr $4c09
 lda #$ff
 sta current_song
 lda #0
 sta cs_frame
 ldx #45
 lda $d014
 and #14
 beq count_rate
 ldx #54
count_rate
 stx remaining
 ; Normal-width horizontally scrolled mode E fetches a 48-byte line.
 lda #$22
 sta $d400
 lda counting
 cmp #3
 bne check_cheer_card
 mwa #loss_dl $230
 mwa #loss_dl $d402
 lda #0
 sta counting
 rts
check_cheer_card
 cmp #2
 bne entrance_card
 mwa #cheer_dl $230
 mwa #cheer_dl $d402
 rts
entrance_card
 lda boss_kind
 beq fight_card
 mwa #boss_dl $230
 mwa #boss_dl $d402
 jmp card_sound
fight_card
 mwa #fight_dl $230
 mwa #fight_dl $d402
card_sound
 lda #30
 sta beep_time
 rts

count_frame
 jsr card_colours
 lda counting
 cmp #2
 bne card_beep
 lda music_off
 bne card_timer
 jsr score_frame
 jmp card_timer
card_beep
 lda beep_time
 beq beep_quiet
 dec beep_time
 lda #$28
 sta $d206
 lda beep_time
 lsr
 clc
 adc #4
 cmp #13
 bcc beep_volume
 lda #12
beep_volume
 ora #$a0
beep_quiet
 sta $d207
card_timer
 dec remaining
 bne count_done
 ldy counting
 lda #0
 sta counting
 sta $d404
 sta $d207
 jsr restore_display
 cpy #2
 bne launch_after_card
 lda boss_kind
 cmp #3
 jcc next_level
 jmp repaint_restored
launch_after_card
 lda #1
 sta mode
 jsr read_fire
 sta fire_held
 jsr repaint_restored
count_done
 rts

jitter dta 3,4,3,2
counting dta 0
cs_frame dta 0
remaining dta 0
beep_time dta 0

card_colours
 inc cs_frame
 lda music_off
 ora blink_off
 beq animated_card
 lda #4
 sta $d016
 lda #8
 sta $d017
 lda #14
 sta $d018
 lda #0
 sta $d01a
 lda #3
 jmp card_scroll
animated_card
 lda cs_frame
 asl
 asl
 asl
 asl
 and #$e0
 tax
 lda cs_frame
 and #2
 beq bright_card
 txa
 ora #4
 sta $d016
 txa
 ora #8
 sta $d017
 txa
 ora #14
 sta $d018
 lda #0
 beq card_backdrop
bright_card
 txa
 ora #8
 sta $d016
 txa
 ora #4
 sta $d017
 lda #0
 sta $d018
 txa
 ora #14
card_backdrop
 sta $d01a
 lda cs_frame
 lsr
 and #3
 tax
 lda jitter,x
card_scroll
 sta $d404
 rts

restore_display
 lda #$39
 sta $d400
 ldx #8
restore_palette
 lda $2c0,x
 sta $d012,x
 dex
 bpl restore_palette
 rts
