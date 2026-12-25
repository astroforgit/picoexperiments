; Praxis Fighter X - native Atari VBXE arcade adaptation
vb=$80
ptr=$82
list=$84
event=$86
world=$88
tmp=$8a
ex=$8c
ey=$8d
spriteid=$8e
slot=$8f
row=$90
wy=$91
count=$93
block=$94
; Scratch values of the steering, aiming and tether arithmetic.
product=$a8
accel16=$aa
coord=$ac
signed_input=$ae
absolute_factor=$af
full_factor=$b0
travel_x=$b1
travel_y=$b2
motion_angle=$b3
angle_x=$b4
angle_y=$b5
link_x=$b6
link_y=$b7
link_fx=$b8
link_fy=$b9
link_steps=$ba
link_length_max=$bb
link_sx=$bc
link_sy=$bd
line_width=$be
line_height=$bf
NEN=20
NB=64
NS=12
PADDL0=$0270       ; OS paddle shadows for joystick port 1

 org $1100
 icl 'briefing.asm'
 icl 'trajectory.asm'
 ert *>$1a00
 org $1a00
 icl 'barrage.asm'
 icl 'gen/player-switch.asm'
title_choice dta 0
title_vertical dta 3
title_highlight
 ldy #$44
 lda #128
 sta (vb),y
 ldx #0
title_swatch
 txa
 pha
 cpx title_choice
 beq title_swatch_selected
 ldx #1
 bne title_swatch_write
title_swatch_selected
 ldx #0
title_swatch_write
 jsr title_ink
 pla
 tax
 inx
 cpx #3
 bcc title_swatch
 rts
title_ink
 ldy #$46
 lda title_red,x
 sta (vb),y
 iny
 lda title_green,x
 sta (vb),y
 iny
 lda title_blue,x
 sta (vb),y
 rts
title_red dta 118,171
title_green dta 255,126
title_blue dta 39,220
 ert *>$2000
 org $2000
 icl 'vbxe-loader.asm'
main
 jsr detect
 bne upload_done
 ; Ignore a cold OS paddle shadow until a released button has been seen.
 lda #0
 sta fire2_ready
 sta $22f
 sta $d400
 sta $2c8
 sta $d01a
 sta $d208        ; 64 kHz base clock
 lda #3
 sta $d20f
 lda #7           ; Sound runs in the deferred vertical blank, so slow
 ldx #>sound_vbi  ; pictures never stretch it.
 ldy #<sound_vbi
 jsr $e45c
 ldy #$5e
 lda #$98
 sta (vb),y
 iny
 lda #$8e
 sta (vb),y
 ldy #$45
 lda #1
 sta (vb),y
 dey
 lda #0
 sta (vb),y
 ldx #0
pal_loop
 ldy #$46
 lda pal,x
 sta (vb),y
 inx
 iny
 lda pal,x
 sta (vb),y
 inx
 iny
 lda pal,x
 sta (vb),y
 inx
 cpx #192
 bne pal_loop
 mwa #$9000 list
 ldx #97
init_bcb
 ldy #20
init_field
 lda cmd,y
 sta (list),y
 dey
 bpl init_field
 adw list #21
 dex
 bne init_bcb
 mwa #$9800 list
 ldx #NS+NB+20
init_second
 ldy #20
init_second_field
 lda cmd,y
 sta (list),y
 dey
 bpl init_second_field
 adw list #21
 dex
 bne init_second
 jsr setup_projectiles
 lda #0
 sta mode
 jsr reset
 jmp render
pilot_keyboard
 lda $d20f             ; SKSTAT bit 2 is low while a key is down.
 and #4
 bne pilot_done
 lda $d209             ; POKEY keyboard matrix codes for the top number row.
 ldx #brief_pilot_count-1
pilot_find_key
 cmp pilot_keys,x
 beq pilot_select
 dex
 bpl pilot_find_key
 rts
pilot_select
 cpx active_pilot
 beq pilot_done
 stx active_pilot
 lda pilot_page_mid,x
 sta pilot_mid_base
 lda pilot_page_hi,x
 sta pilot_hi_base
 ldx #pilot_pose_count-1
pilot_repoint
 ldy pilot_pose,x
 lda pilot_low,x
 sta srclo,y
 lda pilot_mid,x
 ora pilot_mid_base
 sta srcmid,y
 lda pilot_hi_base
 sta srchi,y
 dex
 bpl pilot_repoint
pilot_done rts
pilot_keys dta $1f,$1e,$1a,$18,$1d,$1b,$33
starting_pilot dta 2
active_pilot dta 255
pilot_mid_base dta 0
pilot_hi_base dta 0
fire2_ready dta 0
frame
 lda lastframe
clockwait
 cmp $14
 beq clockwait
 lda $14
 sec
 sbc lastframe
 sta elapsed_vbl
 lda $14
 sta lastframe
 jsr wait_blt
 ; Present the completed back buffer at the frame boundary.
 lda back
 beq page0
 lda #$c4
 bne page_select
page0 lda #$c0
page_select
 ldy #$42
 sta (vb),y
 dey
 lda #0
 sta (vb),y
 ldy #$43
 sta (vb),y
 ldy #$40
 lda #1
 sta (vb),y
 lda back
 eor #$40
 sta back
 inc ticks
 lda PADDL0
 cmp #200
 bcc sampled_pad
 sta fire2_ready
sampled_pad
 lda mode
 cmp #1
 jeq playing
 cmp #4
 bne normal_menu
 jsr continue_input
 jmp render
normal_menu
 lda mode
 bne menu_fire_check
 jsr pilot_keyboard
 jsr title_input
menu_fire_check
 lda $d010
 bne released
 lda latch
 jne render
 lda mode
 bne menu_restart_game
 lda title_choice
 beq launch_selected
 cmp #2
 jeq credits_open
 jmp brief_start
menu_restart_game
 jsr reset
launch_selected
 jsr confirm_sound
 lda #1
 sta mode
 sta latch
 jmp render
released
 lda #0
 sta latch
 jmp render
playing
 jsr pilot_keyboard
 lda ticks
 and #7
 bne skip_ripple
 ; Update only the four material-specific entries at the frame boundary.
 lda ticks
 lsr
 and #12
 sta tmp
 asl
 clc
 adc tmp
 tax
 ldy #$44
 lda #17
 sta (vb),y
 .rept 4
 ldy #$46
 lda water_phases,x
 sta (vb),y
 inx
 iny
 lda water_phases,x
 sta (vb),y
 inx
 iny
 lda water_phases,x
 sta (vb),y
 inx
 .endr
skip_ripple
 lda elapsed_vbl
 cmp #3
 bcc budget_ready
 lda #3
budget_ready sta logic_steps
 lda $d014
 and #$0e
 bne run_logic
 lda logic_steps
 clc
 adc pal_remainder
 cmp #5
 bcc store_remainder
 sbc #5
 inc logic_steps
store_remainder sta pal_remainder
run_logic
 jsr update
 lda mode
 cmp #1
 bne render
 dec logic_steps
 bne run_logic
render
 lda #0
 sta listoffset
 mwa #$9000 list
 lda mode
 beq draw_title
 jsr background
 jsr ground_draw
 lda mode
 cmp #1
 beq drawgame
 cmp #2
 beq draw_over
 cmp #3
 beq draw_win
 cmp #4
 bne draw_title
 jsr draw_continue
 jmp flush
draw_title
 lda #0
 sta ex
 sta ey
 ldx #title
 jsr draw
 lda #73
 sta ex
 lda #89
 sta ey
 lda active_pilot
 clc
 adc #digit0+1
 tax
 jsr draw
 lda #97
 sta ex
 lda #91
 sta ey
 ldx jet_phase0+15
 lda ticks
 and #4
 beq title_ship
 ldx jet_phase1+15
title_ship
 jsr centered
 jmp flush
draw_over
 ldx #overmsg
 bne endtext
draw_win
 ldx #winmsg
endtext
 jsr banner
 ldx #startmsg
 lda #74
 jsr banner_y
 jmp flush
drawgame
 jsr actors
 jsr boss_show
flush
 jsr wait_blt
 jsr submit
 jmp frame
submit
 ; End the linked block list and run it while waiting for the next VBL.
 lda list
 bne flush_lo
 dec list+1
flush_lo
 dec list
 ldy #0
 lda (list),y
 and #$f7
 sta (list),y
 ldy #$50
 lda #0
 sta (vb),y
 iny
 lda listoffset
 ora #$e0
 sta (vb),y
 iny
 lda #0
 sta (vb),y
 iny
 lda #1
 sta (vb),y
 rts
wait_blt
 ldy #$53
busy
 lda (vb),y
 bne busy
 rts

 icl 'combat.asm'
 icl 'cart-combat.asm'
 icl 'enemies.asm'
 icl 'terrain-damage.asm'
 icl 'boss-show.asm'
 icl 'gen/behaviour.asm'
background
 mwa world wy
 lda #0
 sta row
bg_part
 lda wy
 and #63
 sta tmp
 lda #64
 sec
 sbc tmp
 sta count
 clc
 adc row
 cmp #129
 bcc bg_height
 lda #128
 sec
 sbc row
 sta count
bg_height
 lda wy
 asl
 lda wy+1
 rol
 sta block
 lda wy
 asl
 asl
 rol block
 ldx block
 lda mapblock,x
 ; Bank group * $2000 plus row offset * 128.
 lsr
 ror
 ror
 ror
 and #$e0
 sta cmd+1
 lda mapblock,x
 lsr
 lsr
 lsr
 clc
 adc #2
 sta cmd+2
 lda tmp
 lsr
 ora cmd+1
 sta cmd+1
 lda #0
 ror
 sta cmd
 lda #128
 sta cmd+3
 lda #0
 sta cmd+4
 sta ex
 sta cmd+20
 lda row
 sta ey
 lda #127
 sta cmd+12
 lda count
 sec
 sbc #1
 sta cmd+14
 jsr command
 lda wy
 clc
 adc count
 sta wy
 bcc bg_no_carry
 inc wy+1
bg_no_carry
 lda row
 clc
 adc count
 sta row
 cmp #128
 bcs bg_done
 jmp bg_part
bg_done
 rts

setup_projectiles
 mwa #$9800 list
 lda #0
 sta ex
 sta ey
 ldx #0
setup_one
 stx slot
 cpx #NS
 bcs setup_pellet
 ldy #shot
 cpx #4
 bcc setup_use
 ldy #shot_left
 cpx #8
 bcc setup_use
 ldy #shot_right
setup_use
 tya
 tax
 jmp setup_draw
setup_pellet
 ldx #pellet
setup_draw
 jsr draw
 ldx slot
 inx
 cpx #NS+NB
 bne setup_one
 rts
listoffset dta 0
elapsed_vbl dta 1
logic_steps dta 1
pal_remainder dta 0

banner
 lda #51
banner_y
 sta ey
 lda #128
 sec
 sbc widths,x
 lsr
 sta ex
 jmp draw

actors
 jsr draw_links
 jsr draw_target
 ldx #NEN-1
draw_enemy
 lda ehp,x
 jeq de_next
 lda visible,x
 jeq de_next
 stx slot
 ldy etype,x
 cpy #13
 bcc base_actor
 lda part_sprite-13,y
 jmp enemy_pose
base_actor
 cpy #1
 bne gun_direction
 ldy cfg,x
 lda ticks            ; Alternate the two engine frames.
 and #4
 cmp #4
 lda fighter_skin,y
 beq cartridge_fighter
 adc #0
 bne enemy_pose
cartridge_fighter
 lda actor_vx,x
 cmp #8
 bcc enemy_neutral
 cmp #248
 bcs enemy_neutral
 bmi fighter_other
 lda #fighterpose1
 bne enemy_pose
fighter_other
 lda #fighterpose0
 bne enemy_pose
enemy_neutral
 lda enemytype+1
 bne enemy_pose
gun_direction
 lda px
 sec
 sbc enx,x
 bcc gun_left
 cmp #12
 bcc gun_center
 lda turretpose2,y
 jmp enemy_pose
gun_left
 cmp #244
 bcs gun_center
 lda turretpose0,y
 jmp enemy_pose
gun_center
 lda turretpose1,y
enemy_pose
 tay
 lda hitflash,x
 beq pose_ready
 dec hitflash,x
 lda flash_pose,y
 tay
pose_ready
 lda enx,x
 sta ex
 lda eny,x
 sta ey
 tya
 tax
 jsr clipped_center
 ldx slot
de_next
 dex
 jpl draw_enemy
 jsr submit
 lda #8
 sta listoffset
 ; Projectile commands stay in VRAM. Write only destination and visibility.
 ldx #NS-1
shots_update
 lda shots_low,x
 sta ptr
 lda shots_high,x
 sta ptr+1
 lda sy,x
 beq shots_hide
 sec
 sbc #7
 bcs shots_y_ok
 lda #0
shots_y_ok
 lsr
 ora back
 ldy #7
 sta (ptr),y
 lda #0
 ror
 ora sx,x
 dey
 sta (ptr),y
 lda #$ff
shots_hide
 ldy #15
 sta (ptr),y
 dex
 bpl shots_update
 ldx #NB-1
bullets_update
 lda bullets_low,x
 sta ptr
 lda bullets_high,x
 sta ptr+1
 lda by,x
 beq bullets_hide
 sec
 sbc round_oy,x
 bcs bullets_y_ok
 lda #0
bullets_y_ok
 lsr
 ora back
 ldy #7
 sta (ptr),y
 lda #0
 ror
 sta tmp
 lda bx,x
 sec
 sbc round_ox,x
 bcs pellet_left_ok
 lda #0
pellet_left_ok
 cmp round_rightmost,x
 bcc pellet_right_ok
 lda round_rightmost,x
pellet_right_ok
 ora tmp
 dey
 sta (ptr),y
 lda #$ff
bullets_hide
 ldy #15
 sta (ptr),y
 dex
 bpl bullets_update
 mwa #($9800+(NS+NB)*21) list
 lda death_age
 beq live_ship
 jsr draw_death
 jmp hud
live_ship
 lda py
 bmi hud
 lda iframes
 and #4
 bne hud
 lda px
 sta ex
 lda py
 sta ey
 lda $d300
 and #15
 tay
 lda ticks
 and #4
 beq jet_first
 ldx jet_phase1,y
 jmp jet_ready
jet_first
 ldx jet_phase0,y
jet_ready
 jsr centered
hud
 lda #0
 sta ex
 sta ey
 ldx #panel_left
 jsr draw
 lda #2
 sta ex
 lda #17
 sta ey
 lda lives
 sta count
life_draw
 lda count
 beq hud_done
 ldx #life_icon
 jsr draw
 lda ex
 clc
 adc #6
 sta ex
 dec count
 jmp life_draw
hud_done
 lda #2
 sta ex
 lda #7
 sta ey
 ldy #3
draw_score
 sty slot
 lda score,y
 clc
 adc #digit0
 tax
 jsr draw
 lda ex
 clc
 adc #6
 sta ex
 ldy slot
 dey
 bpl draw_score
 rts

centered
 lda widths,x
 lsr
 sta tmp
 lda ex
 sec
 sbc tmp
 bcs cx_pos
 lda #0
cx_pos sta ex
 clc
 adc widths,x
 cmp #129
 bcc cy_start
 lda #128
 sec
 sbc widths,x
 sta ex
cy_start
 lda heights,x
 lsr
 sta tmp
 lda ey
 sec
 sbc tmp
 bcs cy_pos
 lda #0
cy_pos sta ey
 clc
 adc heights,x
 cmp #129
 bcc draw
 lda #128
 sec
 sbc heights,x
 sta ey
draw
 lda srclo,x
 sta cmd
 lda srcmid,x
 sta cmd+1
 lda srchi,x
 sta cmd+2
 lda widths,x
 sta cmd+3
 sec
 sbc #1
 sta cmd+12
 lda heights,x
 sec
 sbc #1
 sta cmd+14
 lda #1
 sta cmd+20
command
 lda ey
 lsr
 ora back
 sta cmd+7
 lda #0
 ror
 ora ex
 sta cmd+6
 lda cmd+20
 ora #8
 sta cmd+20
 ; Fixed BCB fields are initialized once, only variable fields cross MEMAC.
 ldy #0
 lda cmd
 sta (list),y
 iny
 lda cmd+1
 sta (list),y
 iny
 lda cmd+2
 sta (list),y
 iny
 lda cmd+3
 sta (list),y
 ldy #6
 lda cmd+6
 sta (list),y
 iny
 lda cmd+7
 sta (list),y
 ldy #12
 lda cmd+12
 sta (list),y
 ldy #14
 lda cmd+14
 sta (list),y
 ldy #20
 lda cmd+20
 sta (list),y
 clc
 lda list
 adc #21
 sta list
 bcc command_done
 inc list+1
command_done
 rts

 icl 'player-death.asm'
 icl 'voices.asm'
cmd dta 0,0,0,a(128),1,0,0,0,a(128),1,a(0),0,$ff,0,0,0,0,0
 icl 'combat-state.asm'
 ert *>$9000
 ini disable_basic
 icl 'gen/load.asm'
 org $a000
 icl 'gen/tables.asm'
 ; Draw the loss sequence from the remaining RAM above the cartridge tables.
draw_death
 ldy death_age
 cpy #32
 bcs draw_debris
 ldx loss_pose
 cpy #2
 beq hull_flash
 cpy #4
 beq hull_flash
 lda normal_hull,x
 jmp draw_frozen_hull
hull_flash lda hit_hull,x
draw_frozen_hull
 tax
 lda px
 sta ex
 lda py
 sta ey
 jsr clipped_center
 ldy death_age
 ldx death_art-2,y
 beq draw_death_done
 lda cross_x
 sta ex
 lda cross_y
 jmp death_blit
draw_debris
 ldx death_art-2,y
 lda px
 sta ex
 lda py
death_blit sta ey
 jmp clipped_center
draw_death_done rts
loss_ticks dta 34,37,41,46,52
normal_hull dta 0,3,5
hit_hull dta loss_hull0,loss_hull1,loss_hull2
impact_dx dta 3,2,0,-2,-3,-2,0,2
impact_dy dta 0,-2,-3,-2,0,2,3,2
death_age dta 0
loss_pose dta 0
cross_x dta 0
cross_y dta 0
impact_y dta 0
 icl 'continue.asm'
 icl 'arcade-sound.asm'
 ert *>$c000
 run main
