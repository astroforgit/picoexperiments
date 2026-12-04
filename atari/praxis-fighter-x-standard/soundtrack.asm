; Raster Music Tracker state immediately before tick 749 of the old title.
; The PAL recording reaches 15.00 s here. Restore once at scene entry.
score_frame
 lda mode
 cmp current_song
 beq score_rate
 sta current_song
 ldx #0
 stx previous_volume
 stx sixth
 cmp #2
 bcc shared_cue
 tax
 ldy module_hi,x
 lda song_line,x
 ldx #0
 jsr $4c00
 jmp score_tick
shared_cue
 ldx #$6d
restore_channels
 lda cue_channels,x
 sta $48df,x
 dex
 bpl restore_channels
 ldx #17
restore_pointers
 lda cue_pointers,x
 sta $6b,x
 dex
 bpl restore_pointers
 lda #$06
 sta $4cbf
 lda #$06
 sta $4d12
 lda #$02
 sta $4dcf
 lda #$0e
 sta $4ddc
 lda #$10
 sta $4dde
 lda #$00
 sta $4ea4
 lda #$02
 sta $4f5b
 lda #$04
 sta $4f5e
score_rate
 lda $d014
 and #14
 beq score_tick
 inc sixth
 lda sixth
 cmp #6
 bcc score_tick
 lda #0
 sta sixth
 jmp publish_tracker
score_tick
 jsr $4c03
publish_tracker
 jsr $4c0c
 rts
score_freq=$4944
score_ctrl=$4948

title_ink
 lda mode
 bne ink_done
 lda #0
 sta $d018
 lda #14
 sta $d017
 ; Illuminate only the underline beneath FIRE / LAUNCH.
 ldx #0
 lda music_off
 ora blink_off
 bne paint_launch
 jsr title_engines
 lda score_ctrl
 and #15
 lsr
 lsr
 tax
paint_launch
 jsr title_engines
 lda launch_light,x
 ldx #8
launch_pixel
 sta TITLE+190*32+1,x
 sta TITLE+191*32+1,x
 dex
 bpl launch_pixel
ink_done
 rts
launch_light dta $00,$88,$aa,$ff
cue_channels
 dta 0,118,183,177,0,82,83,84,0,10,10,14,0,2,2,1
 dta 241,11,11,0,0,64,0,240,0,0,0,0,0,0,0,19
 dta 0,128,128,128,128,114,37,176,0,80,81,81,0,63,30,28
 dta 0,63,30,58,0,63,30,58,0,128,128,0,0,32,32,0
 dta 0,192,0,128,0,128,0,0,0,254,0,0,0,24,22,12
 dta 0,29,23,12,0,22,14,12,0,255,255,0,0,138,10,8
 dta 0,1,1,1,0,126,128,127,131,162,160,0,0,4
cue_pointers
 dta 16,80,34,80,74,80,96,85,114,80,128,74,114,80,119,138
 dta 0,2
