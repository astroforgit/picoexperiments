; Stock XL/XE: narrow ANTIC 4, double buffered screen and character RAM.
; P0/P1 are the player's two colour planes. All projectiles use the playfield.
ptr=$82
event=$86
world=$88
tmp=$8a
slot=$8f
cell=$90
glyph_ptr=$92
copy_ptr=$94
tiles=$96
column=$98
row=$99
tx=$9a
ty=$9b
phase=$9c
oldchar=$9d
ink=$9e
STOCK_ATARI=1
RIBBON=4
REVERSE_RIBBON=5
SPIRAL=6


NEN=8
NB=48
NS=12
PADDL0=$270
FONT0=$8000
SCREEN0=$8800
PMRAM=$9000
HUD=$9800
TITLE=$a800
 org $2000
main
 lda #0
 sta $22f
 sta $d400
 lda $d301
 ora #2
 sta $d301
 lda #0
 ldx #0
clear_pm
 sta PMRAM+$400,x
 sta PMRAM+$500,x
 sta PMRAM+$600,x
 sta PMRAM+$700,x
 inx
 bne clear_pm
 lda #>PMRAM
 sta $d407
 lda #3
 sta $d01d
 sta $d20f
 lda #1
 sta $26f
 lda #0
 sta $d008
 sta $d009
 sta $2c8
 sta $d208
 lda #$8a
 sta $2c4
 lda #$38
 sta $2c5
 lda #$84
 sta $2c7
 lda #$0e
 sta $2c6
 lda #$ac
 sta $2c0
 lda #$98
 sta $2c1
 lda #0
 sta $d000
 sta $d001
 sta $d002
 sta $d003
 ldx #0
font_init
 lda characters,x
 sta FONT0,x
 sta FONT0+$400,x
 lda characters+$100,x
 sta FONT0+$100,x
 sta FONT0+$500,x
 lda characters+$200,x
 sta FONT0+$200,x
 sta FONT0+$600,x
 inx
 bne font_init
 lda PADDL0
 sta pot_rest
 lda PADDL0+1
 sta pot_rest+1
 lda #0
 sta mode
 sta back
 jsr stock_reset
 jsr draw_menu
 mwa #title_dl $230
 mwa #title_dl $d402
 lda #$39
 sta $22f
 sta $d400
 ; Own the immediate VBI during play. Commit fixed hardware colours once;
 ; PADDL0/1 and RTCLOK are the only OS shadows the combat loop consumes.
 lda #6
 ldx #>vertical_blank
 ldy #<vertical_blank
 jsr $e45c
 ldx #8
copy_colours
 lda $2c0,x
 sta $d012,x
 dex
 bpl copy_colours
 lda $26f
 sta $d01b
 lda #0
 sta $d20b
loop
 lda $14
 cmp lastframe
 beq loop
 sta lastframe
 inc ticks
 lda counting
 beq music_and_input
 jsr count_frame
 jmp loop
music_and_input
 lda mode
 bne play_audio
 jsr menu_input
play_audio
 jsr music_frame
 jsr mix_combat_sound
 lda credits_open
 bne loop
 lda mode
 cmp #2
 bne usual_input
 jsr card_colours
usual_input
 lda mode
 cmp #1
 beq active
 lda $d010
 bne arm
 lda latch
 bne loop
 jsr random_hull
 jsr stock_reset
 lda #1
 sta latch
 jsr begin_count
 jmp loop
arm
 lda #0
 sta latch
 jmp loop
active
 jsr stage_clock
 lda counting
 jne loop
 jsr shield_tick
 jsr update
 jsr survival_tick
 lda mode
 cmp #1
 beq prepare
 lda #0
 sta watch_phase
 sta beam_phase
 lda mode
 cmp #2
 bne check_cheer
 jsr begin_loss
 jmp loop
check_cheer
 jsr begin_cheer
 jmp loop
prepare
 jsr repaint_restored
 jmp loop
repaint_restored
 lda back
 eor #4
 sta back
 ora #>FONT0
 sta font_page
 lda back
 ora #>SCREEN0
 sta screen_page
 sta friendly_page+1
 sta hostile_page+1
 jsr redraw
 lda #1
 sta frame_ready
await_present
 lda frame_ready
 bne await_present
 rts

vertical_blank
 lda $d200
 sta PADDL0
 lda $d201
 sta PADDL0+1
 sta $d20b
 inc $14
 lda frame_ready
 beq vblank_done
 ldx back
 beq front0
 mwa #game1_dl $230
 mwa #game1_dl $d402
 jmp frontset
front0
 mwa #game0_dl $230
 mwa #game0_dl $d402
frontset
 lda font_page
 sta $2f4
 sta $d409
 jsr show_ship
 jsr show_hud
 inc presented
 lda #0
 sta frame_ready
vblank_done
 jmp $e462

redraw
 jsr clear_playfield
blanked
frame_glyph_start
 lda #first_dynamic
 sta next_glyph
 ; Six small moving marks give a scrolling reference without a terrain renderer.
 ldx #5
stars
 lda star_y,x
 clc
 adc ticks
 and #31
 lsr
 lsr
 clc
 adc star_bias,x
 tay
 lda row_low,y
 ora star_col,x
 sta cell
 lda row_high,y
 ora screen_page
 sta cell+1
 ldy #0
 lda #star
 sta (cell),y
 dex
 bpl stars
 jsr draw_beam
 ldx #NEN-1
enemy_draw
 lda ehp,x
 jeq next_enemy
 ldy etype,x
 cpy #12
 jcs draw_formation
 lda class_index,y
 jeq draw_scout
 cmp #1
 jeq draw_turret
 cmp #2
 jeq draw_heavy
 jmp draw_walker
 icl 'draw-objects.asm'
next_enemy
 dex
 jpl enemy_draw
 ldx #NS-1
friendly
 lda sy,x
 beq next_shot
 tay
 lda sx,x
 lsr
 lsr
 ora line_low,y
 sta cell
 lda line_high,y
friendly_page
 ora #0
 sta cell+1
 lda sx,x
 and #3
 ora local_y,y
 tay
 lda shot_glyph,y
 sta point_char
 sty phase
 ldy #0
 lda (cell),y
 bmi shot_plain
 bne friendly_merge
shot_plain
 lda point_char
 sta (cell),y
next_shot dex
 bpl friendly
hostile_dispatch
 jmp draw_pellets
draw_pellets
 ldx #NB-1
hostile
 lda by,x
 beq next_round
 tay
 lda bx,x
 lsr
 lsr
 ora line_low,y
 sta cell
 lda line_high,y
hostile_page
 ora #0
 sta cell+1
 lda bx,x
 and #3
 ora local_y,y
 tay
 lda pellet_glyph,y
 sta point_char
 sty phase
 ldy #0
 lda (cell),y
 bmi bullet_plain
 bne hostile_merge
bullet_plain
 lda point_char
 sta (cell),y
next_round dex
 bpl hostile
 rts
friendly_merge
 stx slot
 ldx #1
 stx ink
 jsr merge
 ldx slot
 jmp next_shot
hostile_merge
 cmp point_char
 beq next_round
 stx slot
 ldx #3
 stx ink
 jsr merge
 ldx slot
 jmp next_round
merge
 sta oldchar
merge_limit
 cmp #first_dynamic
 bcs writable
 ; At most one new glyph per projectile. The assembly assertion reserves all 60.
 ldx next_glyph
 inc next_glyph
 txa
 sta (cell),y
 lda char_low,x
 sta glyph_ptr
 lda char_high,x
 ora font_page
 sta glyph_ptr+1
 ldx oldchar
 lda char_low,x
 sta copy_ptr
 lda char_high,x
 ora font_page
 sta copy_ptr+1
 .rept 8
 ldy ##
 lda (copy_ptr),y
 sta (glyph_ptr),y
 .endr
 jmp paint
writable
 tax
 lda char_low,x
 sta glyph_ptr
 lda char_high,x
 ora font_page
 sta glyph_ptr+1
paint
 lda ink
 cmp #2
 jeq paint_trace
 lda phase
 lsr
 and #6
 tay
 lda phase
 and #3
 tax
 lda ink
 cmp #3
 beq paint_white
 lda cyan_mask,x
 bne paint_two
paint_white
 lda white_mask,x
paint_two
 sta tmp
 ora (glyph_ptr),y
 sta (glyph_ptr),y
 iny
 lda tmp
 ora (glyph_ptr),y
 sta (glyph_ptr),y
 rts

show_ship
 jsr draw_ring
 ldx ship_prev
 lda #0
 ldy #14
erase_ship
 sta PMRAM+$400,x
 sta PMRAM+$500,x
 inx
 dey
 bne erase_ship
 lda mode
 cmp #1
 jne ship_off
 lda respawn_time
 jne show_burst
 lda shield_time
 beq ship_unshielded
 lda #$be
 bne ship_tint
ship_unshielded
 lda music_off
 bne normal_ship
 lda blink_off
 bne normal_ship
 lda iframes
 and #4
 beq normal_ship
 lda #$0e
 bne ship_tint
normal_ship
 ldx hull_index
 lda cockpit_colour,x
ship_tint
 sta $d012
 ldx hull_index
 lda body_colour,x
 sta $d013
 lda px
 clc
 adc #60
 sta $d000
 sta $d001
 ldx py
 lda ship_y,x
 sta ship_prev
 tax
 ldx hull_index
 lda $d300
 and #8
 beq bank_right
 lda $d300
 and #4
 beq bank_left
 inx
 bne hull_pose
bank_right
 inx
 inx
bank_left
hull_pose
 lda hull_pose_lo,x
 sta tiles
 lda hull_pose_hi,x
 sta tiles+1
ship_rows
 ldx ship_prev
 ldy #0
ship_hull
 lda (tiles),y
 sta PMRAM+$500,x
 inx
 iny
 cpy #14
 bne ship_hull
 ldx ship_prev
ship_accent
 lda (tiles),y
 sta PMRAM+$400,x
 inx
 iny
 cpy #28
 bne ship_accent
 rts
ship_off
 lda #0
 sta $d000
 sta $d001
 sta $d002
 sta $d003
 rts

stock_reset
 jsr normal_pellets
 jsr reset
 ldx difficulty
 lda life_limits,x
 sta lives
 lda #0
 sta respawn_time
 sta level_index
 sta shield_time
 sta shield_wait
 sta shield_wait+1
 sta fire_held
 sta boss_kind
 sta boss_html
 sta watch_phase
 sta beam_phase
 sta stage_time
 sta stage_time+1
 sta wave_kind
 sta wave_tick
 sta next_preset
 jmp reset_survival

show_hud
 lda mode
 cmp hud_mode
 beq hud_values
 sta hud_mode
 tax
 lda strip_lo,x
 sta ptr
 lda strip_hi,x
 sta ptr+1
 ldy #$ff
 sty hud_seconds
 iny
copy_strip
 lda (ptr),y
 sta HUD,y
 iny
 bne copy_strip
 lda lives
 eor #$ff
 sta hud_lives
hud_values
 lda mode
 cmp #1
 bne hud_done
 ldx score+2
 ldy #7
 jsr digit
 ldx score+1
 ldy #8
 jsr digit
 ldx score
 ldy #9
 jsr digit
 lda lives
 cmp hud_lives
 beq hud_charge
 sta hud_lives
 ldx meter_mode
 beq draw_life_digits
 jsr player_meter
 jmp hud_charge
draw_life_digits
 ldx #0
life_hundreds
 cmp #100
 bcc draw_hundreds
 sbc #100
 inx
 bne life_hundreds
draw_hundreds
 pha
 ldy #19
 jsr digit
 pla
 ldx #0
life_tens
 cmp #10
 bcc draw_tens
 sbc #10
 inx
 bne life_tens
draw_tens
 pha
 ldy #20
 jsr digit
 pla
 tax
 ldy #21
 jsr digit
hud_charge
 jsr shield_display
 lda charge
 lsr
 lsr
 tax
 lda gauge,x
 sta HUD+224+9
hud_done
 rts
digit
 lda digits,x
 sta HUD+32,y
 lda digits+10,x
 sta HUD+64,y
 lda digits+20,x
 sta HUD+96,y
 lda digits+30,x
 sta HUD+128,y
 lda digits+40,x
 sta HUD+160,y
 rts

; Broad phase: each 16-pixel horizontal band lists only intersecting live hulls.
index_targets
 lda #0
 ldx #7
index_clear
 sta band_count,x
 dex
 bpl index_clear
 ldx #0
index_loop
 lda ehp,x
 beq index_next
 lda eny,x
 clc
 adc hity,x
 tay
 lda band_offset,y
 sta last_band
 tya
 sec
 sbc hith,x
 bcs index_low
 lda #0
index_low
 tay
 lda band_offset,y
 tay
index_add
 lda band_count,y
 clc
 adc band_start,y
 sty scan_band
 tay
 txa
 sta targets,y
 ldy scan_band
 lda band_count,y
 clc
 adc #1
 sta band_count,y
 cpy last_band
 beq index_next
 iny
 jmp index_add
index_next
 inx
 cpx #NEN
 bcc index_loop
 rts
band_offset :128 dta #/16
 :128 dta 7
band_start dta 0,16,32,48,64,80,96,112
band_count :8 dta 0
targets :128 dta 0
free_round dta 0
candidate dta 0
scan_band dta 0
last_band dta 0
star_y dta 5,31,57,7,46,21
star_col dta 4,16,9,25,20,28
star_bias dta 0,2,4,3,1,4
 icl 'walker.asm'
 icl '../praxis-fighter-x/combat.asm'
 icl '../praxis-fighter-x/sound.asm'
 icl '../praxis-fighter-x/combat-state.asm'
bdy :NB dta 0
boss_clock dta 0
boss_kind dta 0
stage_time dta a(0)
beam_phase dta 0
beam_column dta 0
level_index dta 0
resume_world dta a(0)
resume_event dta a(0)
boss_hp dta a(0)
shield_time dta 0
shield_wait dta a(0)
fire_held dta 0
respawn_time dta 0
watch_x dta 0
watch_y dta 0
watch_time dta a(0)
watch_phase dta 0
watch_column dta 0
watch_frames dta 0
screen_page dta 0
font_page dta 0
next_glyph dta 0
point_char=$9f
ship_prev dta 0
hud_mode dta $ff
hud_lives dta 0
frame_ready dta 0
presented dta 0
strip_lo dta <status_strip,<status_strip,<lost_strip,<won_strip
strip_hi dta >status_strip,>status_strip,>lost_strip,>won_strip
gauge dta 0,$40,$50,$54,$55
class_index dta 0,0,1,1,2,2,2,2,2,2,1,3
cyan_mask dta $40,$10,4,1
white_mask dta $f0,$3c,$0f,$0f
row_low :12 dta <(#*32)
row_high :12 dta >(#*32)
line_low :128 dta <((#*3/4)/8*32)
line_high :128 dta >((#*3/4)/8*32)
cell_y :128 dta [#*3/4]/8
local_y :128 dta [[#*3/4]&6]*2
ship_y :128 dta 25+(#*3/2)
char_low :128 dta <(#*8)
char_high :128 dta >(#*8)
 icl 'data.asm'
 ert first_dynamic+NB+NS>128
 ert *>$48df
 org $48df
 ins '../speed/grandprix/data/rmt_player.bin'
 org $5000
 ins '../speed/grandprix/data/music.bin'
 ert *>$5c00
 org $5c00
 icl 'cheer-data.asm'
 ert *>$6000
 org $7c00
title_dl
 dta $70,$70,$70,$4f,a(TITLE)
 :63 dta $0f
 dta $4f,a(TITLE+$800)
 :127 dta $0f
 dta $41,a(title_dl)
credits_dl
 dta $70,$70,$70,$4f,a(TITLE)
 :63 dta $0f
 dta $4f,a(TITLE+$800)
 :11 dta $0f
 dta $4f,a(credits_bitmap)
 :39 dta $0f
 dta $4f,a(TITLE+116*32)
 :75 dta $0f
 dta $41,a(credits_dl)
game0_dl
 dta $70,$70,$70,$45,a(SCREEN0)
 :11 dta 5
 dta $4d,a(HUD)
 :7 dta $0d
 dta $41,a(game0_dl)
game1_dl
 dta $70,$70,$70,$45,a(SCREEN0+$400)
 :11 dta 5
 dta $4d,a(HUD)
 :7 dta $0d
 dta $41,a(game1_dl)

 ert [title_dl/$400]<>[[*-1]/$400]
 org $7e00
 icl 'flight-data.asm'
 ert *>$8000
 org $6100
 icl 'start-show.asm'
 ; The two card display lists must stay inside one ANTIC 1 KB region.
 org $6400
 icl 'countdown-data.asm'
 ert [fight_dl/$400]<>[[*-1]/$400]
 org $6900
 icl 'bosses.asm'
 icl 'boss-art.asm'
 icl 'flight.asm'
 icl 'barrage.asm'
 ert *>$7000
 org $7000
 icl 'soundtrack.asm'
 ert *>$7200
 org $7200
menu_art
 ins 'menu.bin'
 ert *>$7c00
 icl 'trace-data.asm'
 icl 'preset-data.asm'
 org PMRAM
 icl 'survival.asm'
 icl 'trace.asm'
 ert *>$9280
 org $9900
 icl 'formations.asm'
 ert *>$9c00
 org $9c00
 icl 'options.asm'
 icl 'boss-phases.asm'
 ert *>$a000
 org $a000
 icl 'recovery.asm'
credits_bitmap
 ins 'credits.bin'
 ert *>TITLE
 org TITLE
 ins 'title.bin'
 run main
