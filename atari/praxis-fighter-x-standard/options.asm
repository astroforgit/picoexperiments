music_off dta 0
difficulty dta 0
blink_off dta 0
life_limits dta 50,35,20,10
meter_mode dta 0
credits_open dta 0
menu_held dta $ff

menu_input
 lda $d20f
 and #4
 jne menu_release
 lda $d209
 and #$3f
 cmp menu_held
 jeq menu_done
 sta menu_held
 cmp #$12
 beq toggle_credits
 ldx credits_open
 beq menu_settings
 cmp #$1c
 beq toggle_credits
 rts
toggle_credits
 lda credits_open
 eor #1
 sta credits_open
 beq close_credits
 mwa #credits_dl $230
 mwa #credits_dl $d402
 rts
close_credits
 mwa #title_dl $230
 mwa #title_dl $d402
 lda #1
 sta latch
 rts
menu_settings
 cmp #$25
 beq toggle_music
 cmp #$15
 beq toggle_blink
 cmp #$3a
 beq change_difficulty
 cmp #0
 bne menu_done
 lda meter_mode
 eor #1
 sta meter_mode
 jmp draw_menu
toggle_blink
 lda blink_off
 eor #1
 sta blink_off
 jmp draw_menu
toggle_music
 lda music_off
 eor #1
 sta music_off
 lda #$ff
 sta current_song
 jmp draw_menu
change_difficulty
 inc difficulty
 lda difficulty
 cmp #4
 bcc draw_menu
 lda #0
 sta difficulty
 beq draw_menu
menu_release
 lda #$ff
 sta menu_held
menu_done
 rts

draw_menu
 ldx music_off
 ldy #0
 jsr menu_line
 ldx difficulty
 inx
 inx
 ldy #1
 jsr menu_line
 ldx meter_mode
 txa
 clc
 adc #6
 tax
 ldy #2
 jsr menu_line
 lda blink_off
 clc
 adc #8
 tax
 ldy #3
menu_line
 txa
 clc
 adc #>menu_art
 sta menu_read+2
 lda menu_dest_lo,y
 sta menu_write+1
 lda menu_dest_hi,y
 sta menu_write+2
 ldy #0
menu_read
 lda menu_art,y
menu_write
 sta TITLE,y
 iny
 tya
 and #15
 bne menu_read
 tya
 clc
 adc #16
 tay
 bne menu_read
 rts
menu_dest_lo dta <(TITLE+104*32),<(TITLE+118*32),<(TITLE+132*32),<(TITLE+146*32)
menu_dest_hi dta >(TITLE+104*32),>(TITLE+118*32),>(TITLE+132*32),>(TITLE+146*32)

quiet_music
 lda #0
 sta $d201
 sta $d203
 sta $d205
 sta $d207
 sta $d208
steady_palette
 lda #0
 sta $d01a
 lda #$84
 sta $d019
 lda #$38
 sta $d017
 lda #$0e
 sta $d018
 jmp title_ink

; Two PMG players form a single 16-bit-wide outline around the fighter.
draw_ring
 lda #0
 sta $d002
 sta $d003
 ldx ring_previous
 beq ring_check
 sta ring_previous
 ldy #26
ring_erase
 sta PMRAM+$600,x
 sta PMRAM+$700,x
 inx
 dey
 bne ring_erase
ring_check
 lda mode
 cmp #1
 bne ring_done
 lda shield_time
 beq ring_done
 ldx py
 lda ship_y,x
 sec
 sbc #6
 sta ring_previous
 tax
 ldy #0
ring_copy
 lda ring_left,y
 sta PMRAM+$600,x
 lda ring_right,y
 sta PMRAM+$700,x
 inx
 iny
 cpy #26
 bne ring_copy
 lda #$ba
 sta $d014
 sta $d015
 lda px
 clc
 adc #56
 sta $d002
 clc
 adc #8
 sta $d003
ring_done
 rts
ring_previous dta 0
ring_left dta 3,15,24,48,32,96,64,64,192,128,128,128,128,128,128,128,128,192,64,64,96,32,48,24,15,3
ring_right dta 192,240,24,12,4,6,2,2,3,1,1,1,1,1,1,1,1,3,2,2,6,4,12,24,240,192

; Ten segments referenced to the PAL/NTSC maximum HP, above the hull.
boss_meter
 lda ehp,x
 beq boss_meter_done
 lda cell
 bne meter_above
 lda cell+1
 cmp screen_page
 beq boss_meter_done
meter_above
 lda cell
 sec
 sbc #32
 sta cell
 bcs meter_thresholds
 dec cell+1
meter_thresholds
 stx meter_slot
 ldx #0
 lda $d014
 and #14
 beq meter_count
 ldx #10
meter_count
 ldy column
 lda #10
 sta meter_left
meter_segment
 lda boss_hp+1
 cmp bar_hi,x
 bne meter_compare
 lda boss_hp
 cmp bar_lo,x
meter_compare
 lda #bar_empty
 bcc meter_store
 lda #bar_full
meter_store
 sta (cell),y
 iny
 inx
 dec meter_left
 bne meter_segment
 ldx meter_slot
boss_meter_done
 rts
meter_left dta 0
meter_slot dta 0
bar_hi :10 dta >([#*boss_hp_pal/10]+1)
 :10 dta >([#*boss_hp_ntsc/10]+1)
bar_lo :10 dta <([#*boss_hp_pal/10]+1)
 :10 dta <([#*boss_hp_ntsc/10]+1)

; Replace the numeric lives field with a 32-pixel energy strip.
player_meter
 ldy #12
energy_clear
 lda #0
 sta HUD+32,y
 sta HUD+64,y
 sta HUD+96,y
 sta HUD+128,y
 sta HUD+160,y
 iny
 cpy #22
 bne energy_clear
 ldx difficulty
 lda energy_base,x
 clc
 adc lives
 tax
 lda energy_pixels,x
 sta pixels_left
 ldy #13
energy_byte
 ldx pixels_left
 cpx #4
 bcc energy_final
 txa
 sec
 sbc #4
 sta pixels_left
 ldx #4
 bne energy_partial
energy_final
 lda #0
 sta pixels_left
energy_partial
 lda energy_fill,x
 bne energy_draw
energy_empty
 lda #0
energy_draw
 sta HUD+96,y
 sta HUD+128,y
 lda #$55
 sta HUD+64,y
 sta HUD+160,y
 iny
 cpy #21
 bne energy_byte
 rts
pixels_left dta 0
energy_base dta 0,51,87,108
energy_fill dta $00,$c0,$f0,$fc,$ff
