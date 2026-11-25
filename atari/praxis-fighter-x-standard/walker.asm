; Stock walker patterns. Each live round keeps its launch velocity.
; X is the walker slot and remains intact. The three clocks overlap.
walker_fire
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
 lda eny,x
 clc
 adc #6
 sta by,y
 lda round_dx
 sta bdx,y
 lda round_dy
 sta bdy,y
 dey
 sty free_round
 rts
fan_dx dta $fd,$fe,$ff,0,1,2,3
fan_mount dta 0,6,12,6,0,$fa,$f4,$fa
fan_origin dta 0
spoke dta 0
launch_x dta 0
round_dx dta 0
round_dy dta 0

; POKEY's key-down bit is active low. KBCODE retains the last key on release.
boss_key
 lda $d20f
 and #4
 bne released_two
 lda $d209
 and #$3f
 ldx #3
key_scan
 cmp boss_keys-1,x
 beq boss_selected
 dex
 bne key_scan
 beq released_two
boss_selected
 cpx two_down
 beq key_done
 stx two_down
 lda practice
 beq save_practice
 cpx boss_kind
 beq toggle_back
 jsr start_practice
 sec
 rts
save_practice
 jsr enter_practice
 sec
 rts
toggle_back
 jsr leave_practice
 sec
 rts
released_two
 lda #0
 sta two_down
key_done
 clc
 rts

; Snapshot both ends of the live state block. The overlapping bytes are
; identical. World/event cursors are in zero page and are saved separately.
saved_state=$9900
enter_practice
 lda mode
 sta previous_mode
 lda ticks
 sta previous_ticks
 lda latch
 sta previous_latch
 mwa world saved_world
 mwa event saved_event
 ldx #0
save_loop
 lda state,x
 sta saved_state,x
 lda state+snapshot_len-256,x
 sta saved_state+snapshot_len-256,x
 inx
 bne save_loop
start_practice
 jsr stock_reset
 lda two_down
 sta boss_kind
 lda #0
 sta finish_timer
 lda #1
 sta practice
 jmp boss_intro
boss_keys dta $1e,$1a,$18

leave_practice
 jsr silence
 ldx #0
restore_loop
 lda saved_state,x
 sta state,x
 lda saved_state+snapshot_len-256,x
 sta state+snapshot_len-256,x
 inx
 bne restore_loop
 jsr load_boss_art
 mwa saved_world world
 mwa saved_event event
 lda previous_ticks
 sta ticks
 lda previous_latch
 sta latch
 lda previous_mode
 sta mode
 ldx #0
 stx practice
 cmp #0
 beq practice_title
 ; Repaint the restored board, including a previously finished stage.
 jsr repaint_restored
 rts
practice_title
 mwa #title_dl $230
 mwa #title_dl $d402
 lda #1
 sta latch
 jmp ship_off
practice dta 0
two_down dta 0
finish_timer dta 0
previous_mode dta 0
previous_ticks dta 0
previous_latch dta 0
saved_world dta a(0)
saved_event dta a(0)
