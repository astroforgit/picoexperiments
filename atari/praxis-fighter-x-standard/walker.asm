; Stock walker patterns. Each live round keeps its launch velocity.
; X is the walker slot and remains intact. The three clocks overlap.
walker_fire
 lda eny,x
 clc
 adc #6
 sta mount_y
 sta launch_y
 ; The entire volley originates within 15 pixels below the mount.
 ; Withhold it if the pilot is in that band or immediately alongside.
 sec
 sbc py
 clc
 adc #31
 cmp #48
 bcs mount_clear
 lda #$ff
 sta free_round
mount_clear
 lda boss_html
 jne boss_preset_fire
 jsr watch_pilot
 inc boss_clock
 lda boss_kind
 cmp #2
 jeq gate_fire
 cmp #3
 jeq ion_fire
 lda boss_clock
 and #31
 bne crossfire
 ; Seven spokes. Low-angle rounds move outward, leaving widening gaps.
 lda boss_clock
 lsr
 lsr
 lsr
 lsr
 lsr
 tay
 lda fan_mount,y
 clc
 adc enx,x
 sta fan_origin
 ldy #6
fan_spoke
 sty spoke
 lda fan_dx,y
 sta round_dx
 lda #1
 sta round_dy
 lda fan_origin
 jsr walker_round
 ldy spoke
 dey
 bpl fan_spoke
crossfire
 lda boss_clock
 and #31
 cmp #8
 beq wing_pair
 cmp #22
 bne lance
wing_pair
 lda boss_clock
 and #64
 beq inward_pair
 lda #3
 sta round_dy
 lda #0
 sta round_dx
 lda enx,x
 sec
 sbc #14
 jsr walker_round
 lda enx,x
 clc
 adc #14
 jsr walker_round
 jmp lance
inward_pair
 lda #2
 sta round_dy
 lda #1
 sta round_dx
 lda enx,x
 sec
 sbc #16
 jsr walker_round
 lda #$ff
 sta round_dx
 lda enx,x
 clc
 adc #16
 jsr walker_round
lance
 lda boss_clock
 and #63
 cmp #16
 beq aimed
 cmp #20
 beq aimed
 cmp #24
 bne walker_done
aimed
 ; Aim horizontally at launch. The player can bait the burst and move away.
 lda #3
 sta round_dy
 lda #0
 sta round_dx
 lda px
 sec
 sbc enx,x
 bcc aim_west
 cmp #12
 bcc aim_ready
 inc round_dx
 cmp #38
 bcc aim_ready
 inc round_dx
 bne aim_ready
aim_west
 cmp #245
 bcs aim_ready
 dec round_dx
 cmp #219
 bcs aim_ready
 dec round_dx
aim_ready
 lda enx,x
 jsr walker_round
walker_done
 rts

; A is the launch X. The shared descending cursor scans the pool once per tick.
walker_round
 sta launch_x
 ldy free_round
 bmi no_room
find_round
 lda by,y
 beq write_round
 dey
 bpl find_round
 sty free_round
no_room
 rts
write_round
 lda launch_x
 sta bx,y
 lda launch_y
 sta by,y
 lda round_dx
 sta bdx,y
 lda round_dy
 sta bdy,y
 lda ticks
 sta born_tick,y
 dey
 sty free_round
 rts
fan_dx dta $fd,$fe,$ff,0,1,2,3
fan_mount dta 0,6,12,6,0,$fa,$f4,$fa
fan_origin dta 0
spoke dta 0
launch_x dta 0
launch_y dta 0
round_dx dta 0
round_dy dta 0
mount_y dta 0
