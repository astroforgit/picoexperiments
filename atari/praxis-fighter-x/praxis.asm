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
NEN=12
NB=48
NS=12
PADDL0=$0270       ; OS paddle shadows for joystick port 1

 org $2000
detect
 lda #0
 sta vb
 lda #$d6
 sta vb+1
 ldy #$40
 lda (vb),y
 cmp #$10
 beq detected
 inc vb+1
 lda (vb),y
 cmp #$10
detected
 rts
disable_basic
 lda $d301
 ora #2
 sta $d301
 rts
upload
 jsr detect
 bne upload_done
 ldy #$5e
 lda #$98
 sta (vb),y
 iny
 lda banknum
 ora #$80
 sta (vb),y
 mwa #$a000 ptr
 mwa #$9000 list
 ldx #16
 ldy #0
upload_byte
 lda (ptr),y
 sta (list),y
 iny
 bne upload_byte
 inc ptr+1
 inc list+1
 dex
 bne upload_byte
 ldy #$5f
 lda #0
 sta (vb),y
upload_done
 rts
banknum dta 0

main
 jsr detect
 bne upload_done
 lda $d014
 and #14
 beq is_pal
 lda #60
 sta tvhz
is_pal
 ; As in Celeste, calibrate each line independently for either button polarity.
 lda PADDL0
 sta pot_rest
 lda PADDL0+1
 sta pot_rest+1
 lda #0
 sta $22f
 sta $d400
 sta $2c8
 sta $d01a
 sta $d208
 lda #3
 sta $d20f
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
 ldx #84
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
 ldx #NS+NB+14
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
frame
 lda lastframe
clockwait
 cmp $14
 beq clockwait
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
 lda mode
 cmp #1
 beq playing
 lda $d010
 bne released
 lda latch
 jne render
 jsr reset
 lda #1
 sta mode
 sta latch
 jmp render
released
 lda #0
 sta latch
 jmp render
playing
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
 jsr update
 jsr music_tick
render
 lda #0
 sta listoffset
 mwa #$9000 list
 jsr background
 lda mode
 cmp #1
 beq drawgame
 cmp #2
 beq draw_over
 cmp #3
 beq draw_win
 jsr silence
 lda #0
 sta ex
 sta ey
 ldx #title
 jsr draw
 ldx #startmsg
 lda #114
 jsr banner_y
 jmp flush
draw_over
 jsr silence
 ldx #overmsg
 bne endtext
draw_win
 jsr silence
 ldx #winmsg
endtext
 jsr banner
 ldx #startmsg
 lda #74
 jsr banner_y
 jmp flush
drawgame
 jsr actors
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

silence
 lda #0
 sta $d201
 sta $d203
 sta $d205
 sta $d207
 rts

reset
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
 mwa #5988 world
 mwa #0 event
 lda #64
 sta px
 lda #100
 sta py
 lda #13
 jmp music_start

update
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
 lda $d011
 beq charging
 lda PADDL0
 eor pot_rest
 bmi charging
 lda PADDL0+1
 eor pot_rest+1
 bmi charging
 lda charge
 cmp #18
 bcc discharge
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
 lda $d010
 bne gun_idle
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
 lda #16
 sta $d200
 lda #$a4
 sta $d201
gun_tick
 dec cooldown
gun_idle
 lda cooldown
 cmp #3
 bcs sound_on
 lda #0
 sta $d201
sound_on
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
 ldx #2
music_cue
 lda world
 cmp cuelo,x
 bne next_cue
 lda world+1
 cmp cuehi,x
 bne next_cue
 lda cuetrack,x
 jsr music_start
 jmp spawn
next_cue
 dex
 bpl music_cue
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
 mwa #spawntype ptr
 jsr event_byte
 cmp #12
 bcs skip_event
 tay
 ldx #NEN-1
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
 stx slot_boss
 cpy #11
 bne spawn_health
 lda #59
 jsr music_start
 ldy #11
 ldx slot_boss
spawn_health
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
 mwa #pattern ptr
 jsr event_byte
 sta epat,x
 lda #2
 sta eny,x
skip_event
 inw event
 jmp spawn
spawn_done
 ldx #NEN-1
enemy_loop
 lda ehp,x
 jeq enemy_next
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
 beq enemy_next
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
 stx slot
 ldy #0
 jsr emit
 ldy #1
 jsr emit
 ldy #2
 jsr emit
 ldx slot
enemy_contact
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
 jsr hit
enemy_next
 dex
 bmi enemies_done
 jmp enemy_loop
enemies_done
 ldx #NB-1
bullet_loop
 lda by,x
 beq bullet_next
 clc
 adc #2
 cmp #123
 bcs drop_bullet
 sta by,x
 lda bx,x
 clc
 adc bdx,x
 cmp #123
 bcs drop_bullet
 sta bx,x
 sec
 sbc px
 clc
 adc #2
 cmp #5
 bcs bullet_next
 lda by,x
 sec
 sbc py
 clc
 adc #2
 cmp #5
 bcs bullet_next
 jsr hit
drop_bullet
 lda #0
 sta by,x
bullet_next
 dex
 bpl bullet_loop
 ldx #NS-1
shots_loop
 lda sy,x
 beq shot_next
 sec
 sbc #6
 beq kill_shot
 bcc kill_shot
 sta sy,x
 lda sx,x
 clc
 adc shot_dx,x
 cmp #122
 bcs kill_shot
 sta sx,x
 ldy #NEN-1
check_enemy
 lda ehp,y
 beq check_next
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
 lda ehp,y
 sec
 sbc #3
 beq defeated
 bcs damage
defeated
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
 dey
 bpl check_enemy
 jmp shot_next
kill_shot
 lda #0
 sta sy,x
shot_next
 dex
 bpl shots_loop
 rts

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
 lda ehp,y
 sec
 sbc #12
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
record_hit
 sta ehp,y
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
score_done rts

hit
 lda iframes
 bne hit_done
 lda #100
 sta iframes
 dec lives
 bne hit_done
 lda #2
 sta mode
 lda #1
 sta latch
hit_done rts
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
 ldy #NB-1
emit_slot
 lda by,y
 beq emit_new
 dey
 bpl emit_slot
 rts
emit_new
 lda eny,x
 sta by,y
 lda enx,x
 sta bx,y
 lda tmp
 sta bdx,y
 rts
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
 ldx #NEN-1
draw_enemy
 lda ehp,x
 beq de_next
 stx slot
 ldy etype,x
 lda etype,x
 cmp #1
 bne gun_direction
 lda eny,x
 eor epat,x
 and #16
 beq enemy_neutral
 lda ticks
 and #16
 beq fighter_other
 lda #fighterpose0
 bne enemy_pose
fighter_other
 lda #fighterpose1
 bne enemy_pose
enemy_neutral
 lda enemytype,y
 jmp enemy_pose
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
 jsr centered
 ldx slot
de_next
 dex
 bpl draw_enemy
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
 sbc #2
 bcs bullets_y_ok
 lda #0
bullets_y_ok
 lsr
 ora back
 ldy #7
 sta (ptr),y
 lda #0
 ror
 ora bx,x
 dey
 sta (ptr),y
 lda #$ff
bullets_hide
 ldy #15
 sta (ptr),y
 dex
 bpl bullets_update
 mwa #($9800+(NS+NB)*21) list
 lda iframes
 and #4
 bne hud
 lda px
 sta ex
 lda py
 sta ey
 ldx #3
 lda $d300
 and #4
 bne bank_right
 ldx #0
bank_right
 lda $d300
 and #8
 bne ship_draw
 ldx #5
ship_draw
 lda ticks
 and #4
 beq jet_ready
 txa
 clc
 adc #6
 tax
jet_ready
 jsr centered
hud
 lda #0
 sta ex
 sta ey
 ldx #panel_left
 jsr draw
 lda #120
 sta ex
 ldx #panel_right
 jsr draw
 lda lives
 sta count
 lda #1
 sta ex
life_draw
 lda count
 beq hud_done
 asl
 asl
 asl
 sta tmp
 lda #126
 sec
 sbc tmp
 sta ey
 ldx #life_icon
 jsr draw
 dec count
 jmp life_draw
hud_done
 lda #2
 sta ex
 lda #38
 sta ey
 ldy #2
draw_score
 sty slot
 lda score,y
 clc
 adc #digit0
 tax
 jsr draw
 lda ey
 clc
 adc #6
 sta ey
 ldy slot
 dey
 bpl draw_score
 lda chain
 clc
 adc #digit0
 tax
 lda #123
 sta ex
 lda #54
 sta ey
 jsr draw
 lda charge
 beq charge_done
 lsr
 lsr
 clc
 adc #gauge0
 tax
 lda #123
 sta ex
 lda #35
 sta ey
 jsr draw
 lda charge
 cmp #18
 bcc charge_done
 ldx #pellet
 lda px
 sta ex
 lda py
 sec
 sbc #4
 sta ey
 jsr centered
charge_done rts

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

slot_boss dta 0
cuelo dta <4796,<3174,<1932
cuehi dta >4796,>3174,>1932
cuetrack dta 23,33,36
 icl 'music.asm'
cmd dta 0,0,0,a(128),1,0,0,0,a(128),1,a(0),0,$ff,0,0,0,0,0
shot_dx dta 0,0,0,0,$ff,$ff,$ff,$ff,1,1,1,1
deltax dta $ff,0,1
pot_rest dta 0,0
lastframe dta 0
mode dta 0
back dta 0
latch dta 0
ticks dta 0
state
px dta 0
py dta 0
lives dta 0
iframes dta 0
cooldown dta 0
volley dta 0
charge dta 0
score dta 0,0,0
chain dta 0
chain_timer dta 0
enx :NEN dta 0
eny :NEN dta 0
ehp :NEN dta 0
hitflash :NEN dta 0
hitx :NEN dta 0
hity :NEN dta 0
hitw :NEN dta 0
hith :NEN dta 0
etype :NEN dta 0
epat :NEN dta 0
sx :NS dta 0
sy :NS dta 0
endstate
bx :NB dta 0
by :NB dta 0
bdx :NB dta 0
 icl 'gen/tables.asm'
 ini disable_basic
 icl 'gen/load.asm'
 run main
