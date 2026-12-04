; PMG DMA uses the player and missile pages above this region.
reset_survival
 lda lives
 sta streak_lives
 lda #0
 sta hull_tier
 sta shield_seconds
 ldx #0
 lda $d014
 and #14
 beq survival_pal
 inx
survival_pal
 stx tv_index
 lda hz_table,x
 sta game_hz
reset_streak
 ldx tv_index
 lda streak_lo,x
 sta streak_left
 lda streak_hi,x
 sta streak_left+1
 rts

; Compare after combat so a hit on the milestone frame breaks the streak.
survival_tick
 lda lives
 cmp streak_lives
 beq streak_check
 sta streak_lives
 jmp reset_streak
streak_check
 lda hull_tier
 cmp #2
 beq survival_done
 lda respawn_time
 bne survival_done
 lda streak_left
 bne streak_low
 dec streak_left+1
streak_low
 dec streak_left
 lda streak_left
 ora streak_left+1
 bne survival_done
 inc hull_tier
 lda hull_index
 clc
 adc #3
 cmp #9
 bcc change_hull
 lda #0
change_hull
 sta hull_index
 jsr reset_streak
 ; Credit five seconds to an already-running cooldown.
 lda shield_seconds
 beq survival_done
 cmp #6
 bcs credit_five
 lda #0
 sta shield_seconds
 sta shield_wait
 sta shield_wait+1
 rts
credit_five
 sec
 sbc #5
 sta shield_seconds
 ldx tv_index
 lda shield_wait
 sec
 sbc credit_lo,x
 sta shield_wait
 lda shield_wait+1
 sbc credit_hi,x
 sta shield_wait+1
survival_done
 rts

; Refresh the right-hand field when its displayed second changes.
shield_display
 lda shield_seconds
 cmp hud_seconds
 beq shield_display_done
 sta hud_seconds
 ldx hull_tier
 clc
 adc bar_base,x
 tax
 lda charged_segments,x
 tax
 ldy #0
shield_bar
 lda #$54
 cpx #0
 beq bar_store
 dex
 lda #$fc
bar_store
 sta HUD+224+22,y
 iny
 cpy #6
 bne shield_bar
 lda hud_seconds
 bne display_seconds
 ldx #14
ready_field
 lda ready_pixels,x
 ldy ready_cells,x
 sta HUD,y
 dex
 bpl ready_field
 rts
display_seconds
 ldx #0
count_tens
 cmp #10
 bcc have_digits
 sbc #10
 inx
 bne count_tens
have_digits
 pha
 ldy #29
 jsr digit
 pla
 tax
 ldy #30
 jsr digit
 ldx #4
seconds_suffix
 ldy suffix_cells,x
 lda suffix_pixels,x
 sta HUD,y
 dex
 bpl seconds_suffix
shield_display_done
 rts

hull_tier dta 0
game_hz dta 0
tv_index dta 0
streak_lives dta 0
streak_left dta a(0)
shield_seconds dta 0
shield_fraction dta 0
hud_seconds dta $ff
hz_table dta 50,60
streak_lo dta <500,<600
streak_hi dta >500,>600
credit_lo dta <250,<300
credit_hi dta >250,>300
recharge_seconds dta 30,25,20
; RDY and S in the same three-pixel font as the HUD digits.
ready_cells dta 61,62,63,93,94,95,125,126,127,157,158,159,189,190,191
ready_pixels dta $fc,$f0,$cc,$cc,$cc,$cc,$f0,$cc,$30,$cc,$cc,$30,$cc,$f0,$30
suffix_cells dta 63,95,127,159,191
suffix_pixels dta $fc,$c0,$fc,$0c,$fc
bar_base dta 0,31,57
charged_segments
 :31 dta [[30-#]*6]/30
 :26 dta [[25-#]*6]/25
 :21 dta [[20-#]*6]/20
