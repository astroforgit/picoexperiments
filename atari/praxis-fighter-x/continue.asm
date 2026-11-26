; Save the cursor before the first spawn of a wave. Suppress new anchors
; during the loss animation and until a multipart boss can be replayed safely.
remember_wave
 mwa #event_cfg ptr
 jsr event_byte
 pha
 and #127
 sta spawn_profile
 tay
 pla
 bpl wave_done
 lda lives
 beq wave_done
 lda wave_kind_lock
 cmp #11
 bcs wave_done
 cmp #9
 bne save_wave
 lda midboss_down
 beq wave_done
save_wave
 lda actor_kind,y
 sta wave_kind_lock
 lda midboss_down
 sta wave_midboss
 mwa event wave_event
 mwa world wave_scroll
wave_done rts

offer_continue
 lda credits_left
 beq finish_run
 lda #4
 sta mode
 lda #9
 sta seconds_left
 lda $d014
 and #$0e
 beq pal_timer
 lda #60
 bne timer_rate
pal_timer lda #50
timer_rate
 sta second_length
 sta vbl_left
 lda #0
 sta menu_choice
 lda $d010
 eor #1
 sta latch
 lda $d300
 and #3
 sta last_vertical
 rts

finish_run
 lda #2
 sta mode
 lda #1
 sta latch
 rts

continue_input
 ; Count real TV blanks, including blanks skipped while rendering.
 ldx elapsed_vbl
 beq menu_input
count_menu_time
 dec vbl_left
 bne next_blank
 dec seconds_left
 bmi finish_run
 lda second_length
 sta vbl_left
 lda #menu_tick-fx_table
 sta fx_impact
next_blank
 dex
 bne count_menu_time
menu_input
 lda $d300
 and #3
 tay
 eor last_vertical
 and last_vertical
 beq menu_direction_done
 lda menu_choice
 eor #1
 sta menu_choice
menu_direction_done
 sty last_vertical
 lda $d010
 beq menu_fire
 lda #0
 sta latch
 rts
menu_fire
 lda latch
 bne menu_done
 lda menu_choice
 bne finish_run
 dec credits_left
 jsr reset_run
 mwa wave_event event
 mwa wave_scroll world
 lda wave_midboss
 sta midboss_down
 lda #150
 sta iframes
 lda #155
 sta py
 lda #1
 sta mode
 sta latch
menu_done rts

; On a wave retry the PICO ship enters at y=5+l with l counting down
; from 150. The stage advances during the entry and the gun unlocks at 104.
continue_entry
 dec iframes
 lda iframes
 clc
 adc #5
 sta py
 jmp gun_idle

draw_continue
 lda credits_left
 sec
 sbc #1
 asl
 ora menu_choice
 clc
 adc #continue_panel
 tax
 lda #39
 jsr banner_y
 lda seconds_left
 clc
 adc #continue_digit
 tax
 lda #52
 jmp banner_y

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
