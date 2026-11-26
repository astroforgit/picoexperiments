; The stage scrolls toward smaller coordinates. Keep the furthest earned
; checkpoint even if the player loses again in the checkpoint's lead-in.
offer_continue
 lda credits_left
 beq finish_run
 ldx #checkpoint_count-1
find_checkpoint
 cpx checkpoint
 beq checkpoint_found
 lda mark_hi,x
 cmp world+1
 bcc previous_mark
 bne checkpoint_found
 lda mark_lo,x
 cmp world
 bcs checkpoint_found
previous_mark
 dex
 jmp find_checkpoint
checkpoint_found
 stx checkpoint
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
 ldx checkpoint
 lda restart_y_lo,x
 sta world
 lda restart_y_hi,x
 sta world+1
 lda restart_event_lo,x
 sta event
 lda restart_event_hi,x
 sta event+1
 lda #150
 sta iframes
 lda #155
 sta py
 lda #1
 sta mode
 sta latch
menu_done rts

; At the checkpoint the PICO ship enters at y=5+l with l counting down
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
checkpoint dta 0
menu_choice dta 0
seconds_left dta 0
second_length dta 0
vbl_left dta 0
last_vertical dta 3
