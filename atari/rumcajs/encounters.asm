; Four patrols, each on one ledge. Position is a triangle wave based on
; the game clock; the collision and rendering passes share the same sample.
patrol
 lda tick
 clc
 adc phase,x
 and #127
 sta beat
 lda ground_y,x
 sta actor_y
 lda #33
 sta body_height
 lda beat
 cmp #32
 bcc run_east
 cmp #64
 bcs on_ledge
 ; A thirty-two-tick jump back across the same ledge.
 and #31
 tay
 lda actor_y
 sec
 sbc arc,y
 sta actor_y
 lda #16
 sta patrol_facing
 lda action_base,x
 clc
 adc #12
 sta patrol_frame
 lda beat
 eor #63
 jmp place
on_ledge
 cmp #88
 bcs aim
 lda #19
 sta body_height
 lda action_base,x
 clc
 adc #13
 sta patrol_frame
 lda #0
 beq place
aim
 cmp #112
 bcs short_run
 lda action_base,x
 clc
 adc #2
 pha
 lda wx+1
 cmp home_hi,x
 bcc aim_left
 bne aim_right
 lda wx
 cmp home_lo,x
 bcs aim_right
aim_left
 pla
 clc
 adc #12
 ldy #16
 bne aim_direction
aim_right
 pla
 ldy #0
aim_direction
 sty patrol_facing
 sta patrol_frame
 lda #0
 beq place
short_run
 and #15
 cmp #8
 bcc run_east
 eor #15
 ldy #16
 bne run_pose
run_east
 ldy #0
run_pose
 sty patrol_facing
 pha
 lda beat
 lsr
 lsr
 and #3
 ora first_frame,x
 ora patrol_facing
 sta patrol_frame
 pla
place
 clc
 adc home_lo,x
 sta actor_x
 lda home_hi,x
 adc #0
 sta actor_x+1
 rts

encounters
 lda recoil
 beq fire_input
 dec recoil
fire_input
 lda fire_pressed
 beq advance_shot
 lda shot_time
 bne advance_shot
 lda #16
 sta recoil
 lda #35
 sta shot_time
 lda facing
 sta shot_facing
 mwa wx shot_x
 lda shot_facing
 beq muzzle_right
 sbw shot_x #14
 jmp muzzle_y
muzzle_right
 adw shot_x #14
muzzle_y
 lda feet
 sec
 sbc #18
 sta shot_y
advance_shot
 lda shot_time
 beq check_patrols
 dec shot_time
 lda shot_facing
 beq fly_right
 sbw shot_x #4
 jmp check_patrols
fly_right
 adw shot_x #4
check_patrols
 lda #32
 ldy crouch
 cpy #4
 bcc height_ready
 lda recoil
 bne standing_shot
 lda #19
 bne height_ready
standing_shot
 lda #32
height_ready
 sta hero_height
 ldx #3
check_one
 lda defeated
 and mask,x
 beq present
 jmp check_next
present
 jsr patrol
 lda shot_time
 beq touch
 ; Unsigned range around the patrol's centre, with full world coordinates.
 mwa shot_x delta
 sbw delta actor_x
 adw delta #12
 lda delta+1
 bne touch
 lda delta
 cmp #25
 bcs touch
 sec
 lda actor_y
 sbc shot_y
 cmp body_height
 bcs touch
 lda defeated
 ora mask,x
 sta defeated
 lda #0
 sta shot_time
 beq check_next
touch
 lda beat
 cmp #100
 bne contact
 jsr enemy_fire
contact
 mwa wx delta
 sbw delta actor_x
 adw delta #10
 lda delta+1
 bne check_next
 lda delta
 cmp #21
 bcs check_next
 lda feet
 sec
 sbc hero_height
 cmp actor_y
 bcs check_next
 lda actor_y
 sec
 sbc body_height
 cmp feet
 bcs check_next
 jmp reset
check_next
 dex
 bmi patrol_done
 jmp check_one
patrol_done
 jmp move_rounds

draw_opponents
 lda #3
 sta enemy_index
draw_one
 ldx enemy_index
 lda defeated
 and mask,x
 bne next_enemy
 jsr patrol
 ldx patrol_frame
 jsr draw_actor
next_enemy
 dec enemy_index
 bpl draw_one
 jmp draw_rounds

; Frames are 2 KiB apart from $4c000, with 40 source pixels per row.
draw_actor
 txa
 and #31
 asl
 asl
 asl
 clc
 adc #$c0
 sta cmd+1
 php
 txa
 lsr
 lsr
 lsr
 lsr
 lsr
 plp
 adc #4
 sta cmd+2
 lda #0
 sta cmd
 sta cmd+4
 lda #40
 sta cmd+3
 lda #39
 sta cmd+12
 lda #43
 sta cmd+14
 lda actor_y
 sec
 sbc #42
 sta screen_y
 mwa actor_x delta
 sbw delta #20
 jmp clip_blit
draw_shot
 lda shot_time
 bne visible_shot
 rts
visible_shot
 lda shot_y
 sta screen_y
 mwa shot_x delta
round_sprite
 lda #0
 sta cmd
 sta cmd+4
 lda #$cc
 sta cmd+1
 lda #6
 sta cmd+2
 lda #4
 sta cmd+3
 lda #3
 sta cmd+12
 lda #2
 sta cmd+14
clip_blit
 sbw delta camera
 lda delta+1
 beq right_edge
 cmp #$ff
 bne invisible
 lda delta
 eor #$ff
 clc
 adc #1
 beq invisible
 cmp cmd+3
 bcs invisible
 sta cmd
 sec
 lda cmd+12
 sbc cmd
 sta cmd+12
 lda #0
 beq set_x
right_edge
 lda delta
 clc
 adc cmd+12
 bcc full_width
 lda delta
 eor #255
 sta cmd+12
full_width
 lda delta
set_x
 sta cmd+6
 lda screen_y
 clc
 adc cmd+14
 cmp #192
 bcc set_y
 lda #191
 sec
 sbc screen_y
 sta cmd+14
set_y
 lda screen_y
 clc
 adc buffer
 sta cmd+7
 lda #0
 adc #0
 sta cmd+8
 jmp blit
invisible
 rts

home_lo dta l(185),l(390),l(681),l(897)
home_hi dta h(185),h(390),h(681),h(897)
ground_y dta 144,150,137,144
phase dta 7,25,45,17
first_frame dta 40,32,36,44
mask dta 1,2,4,8
actor_x dta a(0)
actor_y dta 0
screen_y dta 0
delta dta a(0)
shot_x dta a(0)
shot_y dta 0
shot_facing dta 0
shot_time dta 0
tick dta 0
recoil dta 0
crouch dta 0
fire_held dta 0
fire_pressed dta 0
defeated dta 0
enemy_index dta 0
patrol_facing dta 0

; Each shooter owns one round. The round keeps travelling after a hit
; on its owner; a new life clears the four timers.
enemy_fire
 lda actor_x
 sta round_lo,x
 lda actor_x+1
 sta round_hi,x
 lda patrol_facing
 sta round_dir,x
 lda #30
 sta round_life,x
 lda actor_y
 sec
 sbc #25
 sta round_y,x
 lda patrol_facing
 beq east_muzzle
 lda round_lo,x
 sec
 sbc #16
 sta round_lo,x
 bcs muzzle_done
 dec round_hi,x
 rts
east_muzzle
 lda round_lo,x
 clc
 adc #16
 sta round_lo,x
 bcc muzzle_done
 inc round_hi,x
muzzle_done
 rts

move_rounds
 ldx #3
move_round
 lda round_life,x
 beq next_round
 dec round_life,x
 lda round_dir,x
 beq round_east
 lda round_lo,x
 sec
 sbc #3
 sta round_lo,x
 bcs round_hit
 dec round_hi,x
 jmp round_hit
round_east
 lda round_lo,x
 clc
 adc #3
 sta round_lo,x
 bcc round_hit
 inc round_hi,x
round_hit
 lda round_lo,x
 sec
 sbc wx
 sta delta
 lda round_hi,x
 sbc wx+1
 sta delta+1
 adw delta #8
 lda delta+1
 bne next_round
 lda delta
 cmp #17
 bcs next_round
 lda feet
 sec
 sbc round_y,x
 cmp hero_height
 bcs next_round
 jmp reset
next_round
 dex
 bpl move_round
 rts

draw_rounds
 lda #3
 sta enemy_index
draw_round
 ldx enemy_index
 lda round_life,x
 beq skip_round
 lda round_y,x
 sta screen_y
 lda round_lo,x
 sta delta
 lda round_hi,x
 sta delta+1
 jsr round_sprite
skip_round
 dec enemy_index
 bpl draw_round
 rts

action_base dta 72,66,69,75
arc dta 0,7,14,20,26,32,37,42,46,50,53,56,58,60,61,62
 dta 62,61,60,58,56,53,50,46,42,37,32,26,20,14,7,0
body_height dta 0
hero_height dta 0
beat dta 0
patrol_frame dta 0
round_life :4 dta 0
round_lo :4 dta 0
round_hi :4 dta 0
round_y :4 dta 0
round_dir :4 dta 0
