; Rumcajs - the forest path. Native VBXE standard-resolution overlay.
CARTRIDGE_HULLS=1
vb=$80
ptr=$82
list=$84
 org $2000
 icl 'vbxe-loader.asm'
main
 jsr detect
 beq found
 rts
found
 lda #0
 sta $22f
 sta $d400
 sta $d01a
 ldy #$40
 sta (vb),y
 ldy #$5e
 lda #$98
 sta (vb),y
 iny
 lda #$ff
 sta (vb),y
 ldy #$45
 lda #1
 sta (vb),y
 dey
 lda #0
 sta (vb),y
 mwa #palette ptr
 ldx #0
color
 ldy #0
 lda (ptr),y
 ldy #$46
 sta (vb),y
 ldy #1
 lda (ptr),y
 ldy #$47
 sta (vb),y
 ldy #2
 lda (ptr),y
 ldy #$48
 sta (vb),y
 adw ptr #3
 inx
 bne color
 jsr reset
frame
 jsr update
 jsr draw
 lda $14
sync
 cmp $14
 beq sync
 ldy #$41
 lda buffer
 beq flip
 lda #16
flip
 sta (vb),y
 iny
 lda #$e0
 sta (vb),y
 iny
 lda #7
 sta (vb),y
 ldy #$40
 lda #1
 sta (vb),y
 lda buffer
 eor #192
 sta buffer
 jmp frame
reset
 mwa #32 wx
 lda #157
 sta feet
 lda #0
 sta velocity
 sta won
 sta facing
 sta walk
 sta tick
 sta crouch
 sta recoil
 sta shot_time
 sta defeated
 ldx #3
clear_rounds
 sta round_life,x
 dex
 bpl clear_rounds
 rts
update
 lda $d300
 and #1

 eor #1
 tax
 eor held
 stx held
 and held
 sta pressed
 lda $d010
 eor #1
 tax
 eor fire_held
 stx fire_held
 and fire_held
 sta fire_pressed
 lda won
 beq move
 lda fire_pressed
 beq stay
 jmp reset
stay
 rts
move
 inc tick
 lda $d300
 and #2
 bne rise
 lda velocity
 bne rise
 lda crouch
 cmp #12
 bcs surface
 inc crouch
 jmp surface
rise
 lda #0
 sta crouch
 lda $d300
 and #12
 cmp #8
 beq left
 cmp #4
 bne surface
 lda wx+1
 cmp #3
 bne right
 lda wx
 cmp #234
 bcs surface
right
 lda #0
 sta facing
 adw wx #2
 inc walk
 jmp surface
left
 lda #16
 sta facing
 lda wx+1
 bne step_left
 lda wx
 cmp #22
 bcc surface
step_left
 sbw wx #2
 inc walk
surface
 lda wx+1
 sta divisor
 lda wx
 lsr divisor
 ror
 lsr divisor
 ror
 lsr divisor
 ror
 tax
 lda heights,x
 sta floor_y
 cmp feet
 bne gravity
 lda velocity
 bne gravity
 lda pressed
 beq arrived
 lda #0
 sta crouch
 lda #$f4
 sta velocity
gravity
 lda tick
 and #3
 beq arrived
 lda feet
 sta previous
 inc velocity
 clc
 adc velocity
 sta feet
 lda velocity
 bmi fall_check
 lda previous
 cmp floor_y
 bcc landing
 beq landing
 bne fall_check
landing
 lda feet
 cmp floor_y
 bcc fall_check
 lda floor_y
 sta feet
 lda #0
 sta velocity
fall_check
 lda feet
 cmp #192
 bcc arrived
 jmp reset
arrived
 jsr encounters
 lda wx+1
 cmp #3
 bne done
 lda wx
 cmp #208
 bcc done
 lda feet
 cmp #144
 bne done
 lda #1
 sta won
done
 rts

draw
 mwa wx camera
 lda camera+1
 bne scroll
 lda camera
 cmp #104
 bcs scroll
 mwa #0 camera
 jmp far_layer
scroll
 sbw camera #104
 lda camera+1
 cmp #3
 bcc far_layer
 mwa #768 camera
far_layer
 mwa camera offset
 lsr offset+1
 ror offset
 lsr offset+1
 ror offset
 lda offset
 sta cmd
 lda offset+1
 ora #$80
 sta cmd+1
 lda #1
 sta cmd+2
 lda #2
 sta cmd+4
 lda #0
 sta cmd+3
 sta cmd+6
 sta cmd+8
 sta cmd+20
 lda buffer
 sta cmd+7
 lda #255
 sta cmd+12
 lda #191
 sta cmd+14
 jsr blit
 lda camera
 sta cmd
 lda camera+1
 sta cmd+1
 lda #3
 sta cmd+2
 lda #4
 sta cmd+4
 lda #1
 sta cmd+20
 lda #111
 sta cmd+14
 clc
 lda buffer
 adc #80
 sta cmd+7
 lda #0
 adc #0
 sta cmd+8
 jsr blit

 jsr draw_opponents
 lda walk
 lsr
 lsr
 lsr
 and #3
 ldx velocity
 beq grounded_pose
 lda #4
 cpx #$fc
 bcs jump_middle
 cpx #$80
 bcs pose
 cpx #4
 bcc jump_fall
 lda #7
 bne pose
jump_fall
 lda #6
 bne pose
jump_middle
 lda #5
 bne pose
grounded_pose
 ldx crouch
 beq pose
 txa
 lsr
 lsr
 ora #8
pose
 ldx recoil
 beq hero_frame
 lda #16
 sec
 sbc recoil
 lsr
 lsr
 ora #12
hero_frame
 ora facing
 tax
 mwa wx actor_x
 lda feet
 sta actor_y
 jsr draw_actor
 jsr draw_shot

 lda won
 beq drawn
 lda #0
 sta cmd
 sta cmd+4
 lda #$c0
 sta cmd+1
 lda #6
 sta cmd+2
 lda #128
 sta cmd+3
 lda #127
 sta cmd+12
 lda #23
 sta cmd+14
 lda #64
 sta cmd+6
 clc
 lda buffer
 adc #12
 sta cmd+7
 lda #0
 adc #0
 sta cmd+8
 jsr blit
drawn
 rts
blit
 ldx #20
copy_command
 lda cmd,x
 sta $9000,x
 dex
 bpl copy_command
 ldy #$50
 lda #0
 sta (vb),y
 iny
 lda #$f0
 sta (vb),y
 iny
 lda #7
 sta (vb),y
 iny
 lda #1
 sta (vb),y
wait_blitter
 lda (vb),y
 bne wait_blitter
 rts
 icl 'encounters.asm'
cmd dta 0,0,0,a(0),1,0,0,0,a(256),1,a(0),0,$ff,0,0,0,0,0
wx dta a(0)
camera dta a(0)
offset dta a(0)
feet dta 0
velocity dta 0
previous dta 0
floor_y dta 0
divisor dta 0
walk dta 0
facing dta 0
pressed dta 0
held dta 0
won dta 0
buffer dta 0
heights ins 'gen/height.bin'
palette ins 'gen/palette.bin'
 ini disable_basic
 icl 'gen/load.asm'
 run main
