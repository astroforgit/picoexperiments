; Table voices use offsets. The VBXE gun and enemy explosion use frame counters.
; Each pair supplies AUDF then AUDC for one frame. Zero AUDC silences the voice.
sound_tick
 .ifdef STOCK_ATARI
 ldx #6
 .else
 jsr gates_explosion_tick
 ldx #4
 .endif
sound_voice
 ldy fx_primary,x
 beq next_voice
 lda fx_table,y
 sta $d200,x
 lda fx_table+1,y
 sta $d201,x
 beq voice_off
 iny
 iny
 tya
voice_off
 sta fx_primary,x
next_voice
 dex
 dex
 .ifdef STOCK_ATARI
 bpl sound_voice
 .else
 bne sound_voice
 ; Laser Gates $44f3/$4815: active counter 16..1, noise at volume 8.
 lda death_age
 bne gates_death_tick
 lda fx_primary
 beq laser_done
 dec fx_primary
 beq laser_silent
 bne gates_noise
gates_death_tick
 dec fx_primary
gates_noise
 lda fx_primary
 lsr
 eor #15
 sta $d200
 lda #$88
 bne laser_control
laser_silent
 lda #0
laser_control
 sta $d201
laser_done
 .endif
 rts

fx_primary dta 0,0
fx_secondary dta 0,0
fx_impact dta 0,0
fx_heavy dta 0
 .ifdef STOCK_ATARI
fx_table dta 0,0
laser dta 10,$a7,17,$a6,28,$a4,45,$a2,0,0
charge_chirp dta 40,$a4,29,$a5,19,$a4,12,$a3,11,$a2,0,0
blast dta 24,$c9,35,$c9,48,$c8,62,$88,78,$87,94,$86,115,$84,139,$83,165,$82,0,0
impact dta 7,$85,17,$c4,31,$82,0,0
burst dta 17,$88,27,$87,42,$86,61,$85,82,$84,107,$83,125,$82,0,0
ship_loss dta 31,$ca,42,$c9,55,$88,67,$88,80,$87,94,$86,107,$85,125,$84,148,$83,172,$82,192,$81,0,0
 .endif
