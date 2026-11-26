; Y-sorted collision records address individual placements in the scroll map.
; The same scanner draws destroyed groups and applies the two blast radii.
ground_reset
 lda #0
 ldx #0
ground_reset_loop
 sta ground_damage,x
 sta ground_damage+ground_count-256,x
 inx
 bne ground_reset_loop
 rts
ground_draw
 lda #0
 sta ground_action
 beq ground_start
ground_blast
 sta ground_action
ground_start
 ; world / 64, independent of the incoming carry.
 lda world
 asl
 lda world+1
 rol
 sta tmp
 lda world
 asl
 asl
 rol tmp
 ldy tmp
 lda ground_first_lo,y
 tax
 lda ground_first_hi,y
 sta ground_page
 jsr ground_addresses
ground_loop
 lda ground_page
 cmp #>ground_count
 bne ground_read
 cpx #<ground_count
 jcs ground_end
ground_read
ground_y_low lda ground_ylo,x
 sec
 sbc world
 sta ground_top
ground_y_high lda ground_yhi,x
 sbc world+1
 bmi ground_previous
 jne ground_end
 lda ground_top
 jmi ground_end
ground_previous
ground_sprite ldy ground_art,x
 sty ground_id
ground_state lda ground_damage,x
ground_max cmp ground_health,x
 jcs draw_wreck
 lda ground_action
 jeq ground_next
ground_left lda ground_x,x
 sta ground_position
 lda bomb_x
 sec
 sbc ground_position
 bmi ground_abs_x
 cmp widths,y
 bcc ground_zero_x
 sbc widths,y
 adc #0
 jmp ground_dx
ground_abs_x jsr abs_a
 jmp ground_dx
ground_zero_x lda #0
ground_dx
 cmp blast_radius
 jcs ground_next
 tay
 lda square_lo,y
 sta blast_sum
 lda square_hi,y
 sta blast_sum+1
 ldy ground_id
 lda bomb_y
 sec
 sbc ground_top
 bmi ground_abs_y
 cmp heights,y
 bcc ground_zero_y
 sbc heights,y
 adc #0
 jmp ground_dy
ground_abs_y jsr abs_a
 jmp ground_dy
ground_zero_y lda #0
ground_dy
 cmp blast_radius
 jcs ground_next
 tay
 lda square_lo,y
 clc
 adc blast_sum
 sta tmp
 lda square_hi,y
 adc blast_sum+1
 cmp radius_squared+1
 bcc ground_hit
 bne ground_next
 lda tmp
 cmp radius_squared
 jcs ground_next
ground_hit
ground_old lda ground_damage,x
 clc
 adc #10
ground_save sta ground_damage,x
 jmp ground_next
draw_wreck
 lda ground_action
 bne ground_next
 stx ground_index
ground_draw_x lda ground_x,x
 sta ex
 ldx ground_id
 lda widths,x
 lsr
 clc
 adc ex
 sta ex
 lda heights,x
 lsr
 clc
 adc ground_top
 sta ey
 jsr clipped_center
 ldx ground_index
ground_next
 inx
 jne ground_loop
 inc ground_page
 jsr ground_addresses
 jmp ground_loop
ground_end rts
ground_addresses
 lda #>ground_ylo
 clc
 adc ground_page
 sta ground_y_low+2
 lda #>ground_yhi
 clc
 adc ground_page
 sta ground_y_high+2
 lda #>ground_x
 clc
 adc ground_page
 sta ground_left+2
 lda #>ground_x
 clc
 adc ground_page
 sta ground_draw_x+2
 lda #>ground_art
 clc
 adc ground_page
 sta ground_sprite+2
 lda #>ground_damage
 clc
 adc ground_page
 sta ground_state+2
 lda #>ground_damage
 clc
 adc ground_page
 sta ground_old+2
 lda #>ground_damage
 clc
 adc ground_page
 sta ground_save+2
 lda #>ground_health
 clc
 adc ground_page
 sta ground_max+2
 rts
ground_page dta 0
ground_action dta 0
ground_top dta 0
ground_position dta 0
ground_index dta 0
ground_id dta 0
ground_damage :ground_count dta 0

