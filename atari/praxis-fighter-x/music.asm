; Advance the cartridge tracker at 125 ticks per second on PAL and NTSC.
music_start
 sta song
 sta song_loop
 lda #0
 sta fraction
music_pattern
 lda song
 asl
 asl
 tay
 lda music_patterns,y
 bpl music_setup
 lda song
 sta song_loop
music_setup
 ldx #0
music_instrument
 lda music_patterns,y
 and #$7f
 sta voice,x
 lda #0
 sta note,x
 lda #1
 sta delay,x
 iny
 inx
 cpx #4
 bne music_instrument
 rts
music_tick
 lda fraction
 clc
 adc #125
music_subtick
 cmp tvhz
 jcc music_save
 sec
 sbc tvhz
 pha
 ldx #3
music_channel
 lda voice,x
 cmp #64
 bcs music_silent
 dec delay,x
 bne music_next
 ldy note,x
 cpy #32
 bcs music_advance
 inc note,x
 tay
 lda music_speed,y
 sta delay,x
 tya
 asl
 asl
 asl
 asl
 asl
 sta ptr
 tya
 lsr
 lsr
 lsr
 sta ptr+1
 clc
 lda ptr
 adc #<music_frequency
 sta ptr
 lda ptr+1
 adc #>music_frequency
 sta ptr+1
 ldy note,x
 dey
 lda (ptr),y
 sta soundfreq,x
 clc
 lda ptr+1
 adc #8
 sta ptr+1
 lda (ptr),y
 sta soundvol,x
 jmp music_next
music_silent
 lda #0
 sta soundvol,x
music_next
 dex
 bpl music_channel
 pla
 jmp music_subtick
music_advance
 lda song
 asl
 asl
 tay
 lda music_patterns+1,y
 bmi music_repeat
 inc song
 lda song
 and #63
 sta song
 jmp music_restart
music_repeat
 lda song_loop
 sta song
music_restart
 jsr music_pattern
 pla
 jmp music_subtick
music_save
 sta fraction
 ldx #3
 ldy #6
music_commit
 cpx #0
 bne music_write
 lda cooldown
 cmp #3
 bcs music_committed
music_write
 lda soundfreq,x
 sta $d200,y
 lda soundvol,x
 sta $d201,y
music_committed
 dey
 dey
 dex
 bpl music_commit
 rts
song dta 0
song_loop dta 0
fraction dta 0
tvhz dta 50
voice :4 dta 0
delay :4 dta 0
note :4 dta 0
soundfreq :4 dta 0
soundvol :4 dta 0
