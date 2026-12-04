; One fixed emitter runs a single preset per encounter.
spawn_emitter
 ldy next_preset
 jsr select_preset
 iny
 cpy #6
 bcc preset_ready
 ldy #0
preset_ready
 sty next_preset
 ldx #NEN-2
 lda #64
 sta enx,x
 lda #24
 sta eny,x
 lda #14
 sta etype,x
 lda #18
 sta ehp,x
 lda #8
 sta hitw,x
 lda #4
 sta hitx,x
 lda #10
 sta hith,x
 lda #5
 sta hity,x
 sta spiral_pause
 lda #0
 sta hitflash,x
 sta spiral_bursts
 rts
select_preset
 sty active_preset
 lda burst_counts,y
 sta burst_limit
 lda motion_lo,y
 sta motion_read+1
 lda motion_hi,y
 sta motion_read+2
 rts
barrage_attack
 lda #24
 sta eny,x
 jsr formation_mount
fire_preset
 lda spiral_bursts
 cmp burst_limit
 bcs spiral_done
 dec spiral_pause
 bne spiral_done
 ldy active_preset
 lda intervals,y
 sta spiral_pause
 lda offsets_start,y
 sta arm_index
 lda arm_counts,y
 sta arms_left
 lda #SPIRAL
 sta round_dy
 lda spiral_bursts
 ldy active_preset
 cpy #2
 bne spin_preset
 jsr aim_at_pilot
 jmp burst_origin
spin_preset
 cpy #5
 bne burst_origin
 eor #$ff
burst_origin
 sta base_heading
spiral_arm
 ldy arm_index
 lda offsets,y
 clc
 adc base_heading
 and #31
 sta round_dx
 lda enx,x
 jsr walker_round
 inc arm_index
 dec arms_left
 bne spiral_arm
 inc spiral_bursts
spiral_done
 rts
; Lookup a quantized atan2 using the distance to the pilot in both axes.
aim_at_pilot
 lda px
 sec
 sbc enx,x
 bcs aim_x_abs
 eor #$ff
 adc #1
aim_x_abs
 lsr
 lsr
 lsr
 sta aim_column
 lda py
 sec
 sbc launch_y
 bcs aim_y_abs
 eor #$ff
 adc #1
aim_y_abs
 and #$70
 ora aim_column
 tay
 lda fan_angle,y
 sta aim_column
 lda px
 cmp enx,x
 lda aim_column
 bcs aim_right
 eor #$ff
 clc
 adc #17
aim_right
 ldy py
 cpy launch_y
 bcs aim_done
 eor #$ff
 clc
 adc #1
aim_done
 rts
advance_spoke
 lda active_preset
 beq straight_spoke
 lda ticks
 sec
 sbc born_tick,x
 lsr
 lsr
 tay
motion_read
 lda motion_spiral,y
 sta motion_byte
 and #$60
 beq motion_step
 cmp #64
 beq hover_step
 lda ticks
 and #1
 bne motion_hold
 beq motion_step
hover_step
 lda ticks
 and #7
 beq motion_step
motion_hold
 jmp round_position
motion_step
 lda motion_byte
 clc
 adc bdx,x
 and #31
 asl
 asl
 sta heading_base
 lda motion_byte
 and #$80
 ora heading_base
 jmp substep
straight_spoke
 lda bdx,x
 asl
 asl
substep
 sta heading_base
 lda ticks
 and #3
 ora heading_base
 tay
 lda by,x
 clc
 adc spoke_dy,y
 jeq drop_bullet
 cmp #123
 jcs drop_bullet
 sta by,x
 lda bx,x
 clc
 adc spoke_dx,y
 cmp #123
 jcs drop_bullet
 sta bx,x
 jmp round_left
arms_left dta 0
heading_base dta 0
spiral_bursts dta 0
spiral_pause dta 0

 ert *>$7000
 org $6000
active_preset dta 0
next_preset dta 0
burst_limit dta 0
base_heading dta 0
arm_index dta 0
aim_column dta 0
motion_byte dta 0
born_tick :NB dta 0
burst_counts dta 32,9,10,6,5,15
intervals dta 6,22,20,32,42,13
arm_counts dta 4,8,5,12,8,6
offsets_start dta 0,4,12,17,4,29
offsets dta 0,8,16,24
 dta 0,4,8,12,16,20,24,28
 dta 254,255,0,1,2
 dta 0,3,5,8,11,13,16,19,21,24,27,29
 dta 0,5,11,16,21,27
motion_lo dta <motion_spiral,<motion_flower,<motion_fan,<motion_rings,<motion_delay,<motion_vortex
motion_hi dta >motion_spiral,>motion_flower,>motion_fan,>motion_rings,>motion_delay,>motion_vortex
 ert *>$6080
