; The cartridge clock pauses during both authored encounters.
schedule_formation
 inc wave_tick
 lda $d014
 and #14
 beq wave_pal
 lda #240
 bne wave_limit
wave_pal
 lda #250
wave_limit
 cmp wave_tick
 bne formation_done
 lda #0
 sta wave_tick
 ldx #NEN-1
clear_wave_hulls
 sta ehp,x
 dex
 bpl clear_wave_hulls
 ldx #NB-1
clear_wave_rounds
 sta by,x
 dex
 bpl clear_wave_rounds
 jsr normal_pellets
 inc wave_kind
 lda wave_kind
 cmp #3
 bcc authored_wave
 lda #0
 sta wave_kind
 rts
authored_wave
 cmp #2
 jeq spawn_emitter
 lda #1
 sta trace_wait
 lda #4
 sta trace_wait+1
 jsr prepare_trace_font
 ldx #NEN-1
formation_spawn
 lda sine_hulls-(NEN-3),x
 sta etype,x
 lda #18
 sta ehp,x
 lda #0
 sta hitflash,x
 lda #8
 sta hitw,x
 lda #4
 sta hitx,x
 lda #10
 sta hith,x
 lda #5
 sta hity,x
 lda #5
 sta eny,x
 dex
 cpx #NEN-3
 bne formation_spawn
formation_done
 rts
sine_hulls dta 0,12,13
wave_kind dta 0
wave_tick dta 0
trace_wait dta 1,6

; Translate the whole curve half a phase step per update. Both muzzles
; follow its top edge, so the moving wall is visible before it reaches the pilot.
formation_attack
 lda #5
 sta eny,x
 lda wave_tick
 lsr
 clc
 adc #7
 cpx #NEN-1
 bne gun_phase
 clc
 adc #40
gun_phase
 and #127
 tay
 lda trace_path,y
 sta enx,x
 dec trace_wait-(NEN-2),x
 bne formation_done
 lda #6
 sta trace_wait-(NEN-2),x
 ; Stagger breaks in the two streams so the player can cross a curve.
 lda wave_tick
 cpx #NEN-1
 bne trace_break
 clc
 adc #32
trace_break
 and #63
 cmp #38
 jcs formation_done
 jsr formation_mount
 lda etype,x
 sec
 sbc #12-RIBBON
 sta round_dy
 lda enx,x
 jmp walker_round

formation_mount
 lda #0
 sta round_dx
 lda eny,x
 clc
 adc #2
 sta launch_y
 rts

draw_formation
 ldy enx,x
 lda scout_left,y
 sta column
 ldy eny,x
 lda scout_row_lo,y
 sta cell
 lda scout_row_hi,y
 ora screen_page
 sta cell+1
 ldy column
 lda etype,x
 cmp #12
 bne nautilus_draw
 lda #harp_tile0
 sta (cell),y
 iny
 lda #harp_tile1
 bne formation_right
nautilus_draw
 lda #nautilus_tile0
 sta (cell),y
 iny
 lda #nautilus_tile1
formation_right
 sta (cell),y
 jmp next_enemy

clear_playfield
 ldx #7
 lda #0
 ldy back
 jne clear_second
clear_first
 .rept 48
 sta SCREEN0+#*8,x
 .endr
 dex
 jpl clear_first
 rts
clear_second
 .rept 48
 sta SCREEN0+$400+#*8,x
 .endr
 dex
 jpl clear_second
 rts

advance_ribbon
 inc by,x
 lda by,x
 cmp #123
 jcs drop_bullet
 lda wave_tick
 lsr
 clc
 adc by,x
 ldy bdy,x
 cpy #RIBBON
 beq sweep_phase
 clc
 adc #40
sweep_phase
 and #127
 sta bdx,x
 tay
 lda trace_path,y
 sta bx,x
 jmp round_left

round_position
 lda bx,x
 jmp round_left
