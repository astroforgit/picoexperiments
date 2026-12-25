; Sound driver of the VBXE edition. Each POKEY channel plays one effect of
; fx_table: gun and loss dive, bomb and alarm, hits and menus, explosions.
; Storing a table offset in fx_primary, fx_secondary, fx_impact or fx_heavy
; starts a sound. Within a channel, later table entries have priority.
sound_vbi
 jsr sound_tick
 jmp $e462
sound_tick
 ldx #6
sound_voice
 ldy fx_primary,x
 beq voice_playing
 lda #0
 sta fx_primary,x
 tya
 cmp voice_sound,x
 bcc voice_playing
 sta voice_sound,x
 bcs voice_segment
voice_playing
 lda voice_sound,x
 beq next_voice
 ldy voice_cursor,x
 dec voice_left,x
 bne voice_slide
 :4 iny
voice_segment
 tya
 sta voice_cursor,x
 lda fx_table,y
 beq voice_end
 and #31
 sta voice_left,x
 lda fx_table+1,y
 sta voice_freq,x
 lda fx_table+2,y
 sta voice_ctrl,x
 bne voice_write
voice_end
 sta voice_sound,x
 sta voice_ctrl,x
 beq voice_write
voice_slide
 lda voice_freq,x
 clc
 adc fx_table+3,y
 sta voice_freq,x
 lda fx_table,y
 :5 lsr
 tay
 lda voice_left,x
 and voice_fade,y
 bne voice_write
 lda voice_ctrl,x
 and #15
 beq voice_write
 dec voice_ctrl,x
voice_write
 lda voice_freq,x
 sta $d200,x
 lda voice_ctrl,x
 sta $d201,x
next_voice
 dex
 dex
 bpl sound_voice
 rts

; Volume falls never, every frame, every second or every fourth frame.
voice_fade dta 255,0,1,3
fx_primary dta 0
voice_sound dta 0
fx_secondary dta 0,0
fx_impact dta 0,0
fx_heavy dta 0,0
voice_cursor dta 0
voice_left dta 0,0,0,0,0,0,0
voice_freq dta 0
voice_ctrl dta 0,0,0,0,0,0,0
; Batteries, boats and wing craft get the larger explosion, both bosses their own.
kill_sounds
 dta pop-fx_table,pop-fx_table
 :7 dta boom-fx_table
 dta boss_boom-fx_table,boom-fx_table,boss_boom-fx_table
 :14 dta pop-fx_table
