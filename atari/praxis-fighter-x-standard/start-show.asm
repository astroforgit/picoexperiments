; SpeedMaza RMT uses $6b..$7c. Its fixed-address image is included below.
; Run the tune at 50 Hz in either TV standard. Combat envelopes overlay
; their respective music channels after the tracker restores the mix.
music_frame
 lda mode
 cmp current_song
 beq same_song
 sta current_song
 tax
 ldy module_hi,x
 lda song_line,x
 ldx #0
 jsr $4c00
same_song
 lda $d014
 and #14
 beq tracker_tick
 inc sixth
 lda sixth
 cmp #6
 bcc tracker_tick
 lda #0
 sta sixth
 jsr $4c0c
 jmp pulse
tracker_tick
 jsr $4c03
pulse
 lda $494a
 and #$0f
 tax
 lda star_pulse,x
 sta $d019
 lda hull_pulse,x
 sta $d017
 rts
module_hi dta $50,$57,$57,$57
song_line dta 0,0,$28,$25
current_song dta $ff
sixth dta 0
star_pulse dta $82,$82,$82,$82,$84,$84,$84,$84,$86,$86,$86,$86,$88,$88,$88,$88
hull_pulse dta $36,$36,$36,$36,$38,$38,$38,$38,$38,$38,$3a,$3a,$3a,$3a,$3a,$3a

begin_count
 jsr ship_off
 jsr $4c09
 lda #$ff
 sta current_song
 lda #1
 sta counting
 lda #0
 sta card
 sta cs_frame
 ldx #45
 lda $d014
 and #14
 beq count_rate
 ldx #54
count_rate
 stx card_period
 ; Normal-width horizontally scrolled mode E fetches a 48-byte line.
 lda #$22
 sta $d400
 jmp select_card

select_card
 ldx card
 lda dl_l,x
 sta $230
 sta $d402
 lda dl_h,x
 sta $231
 sta $d403
 lda card_period
 sta remaining
 lda #10
 cpx #3
 bne beep_len
 lda #30
beep_len
 sta beep_time
 rts

count_frame
 inc cs_frame
 lda cs_frame
 lsr
 lsr
 lsr
 and #7
 tax
 lda card_hue,x
 ora #4
 sta $d016
 lda card_hue,x
 ora #8
 sta $d017
 lda card_hue,x
 ora #14
 sta $d018
 lda cs_frame
 lsr
 and #3
 tax
 lda jitter,x
 sta $d404
 lda #0
 sta $d01a
 lda beep_time
 beq beep_quiet
 dec beep_time
 ldx card
 lda beep_pitch,x
 sta $d206
 lda beep_time
 lsr
 clc
 adc #4
 cmp #13
 bcc beep_volume
 lda #12
beep_volume
 ora #$a0
beep_quiet
 sta $d207
 dec remaining
 bne count_done
 inc card
 lda card
 cmp #4
 jcc select_card
 lda #0
 sta counting
 sta $d404
 sta $d207
 lda #1
 sta mode
 lda #$39
 sta $d400
 ldx #8
restore_palette
 lda $2c0,x
 sta $d012,x
 dex
 bpl restore_palette
 jsr repaint_restored
count_done
 rts

dl_l dta <card_dl0,<card_dl1,<card_dl2,<card_dl3
dl_h dta >card_dl0,>card_dl1,>card_dl2,>card_dl3
jitter dta 3,4,3,2
card_hue dta $20,$20,$30,$40,$80,$80,$90,$a0
beep_pitch dta $50,$50,$50,$28
counting dta 0
card dta 0
card_period dta 0
cs_frame dta 0
remaining dta 0
beep_time dta 0
