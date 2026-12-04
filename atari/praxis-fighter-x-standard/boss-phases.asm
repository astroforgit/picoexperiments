; This clock advances in active gameplay only, after the BOSS card.
begin_boss_phases
 lda #0
 sta boss_html
 lda #1
 sta first_switch
load_phase_length
 lda boss_html
 asl
 ora tv_index
 tax
 lda length_lo,x
 sta phase_length
 lda length_hi,x
 sta phase_length+1
 mwa phase_length phase_left
 rts

boss_phase_tick
 lda phase_left
 ora phase_left+1
 bne phase_count
 ; Discard only the outgoing hostile attack. Player shots keep flying.
 lda #0
 ldx #NB-1
phase_clear
 sta by,x
 dex
 bpl phase_clear
 sta beam_phase
 sta boss_clock
 jsr reset_watch
 ; 0..5 select HTML presets, 6 selects this boss's original attack.
 ; Reject the original on the first switch and reject 7 on every draw.
pick_boss_attack
 lda $d20a
 and #7
 cmp #7
 beq pick_boss_attack
 cmp #6
 bne start_preset
 lda first_switch
 bne pick_boss_attack
 sta boss_html
 beq phase_selected
start_preset
 tay
 jsr select_preset
 lda #0
 sta first_switch
 sta spiral_bursts
 lda #1
 sta boss_html
 sta spiral_pause
phase_selected
 jsr load_phase_length
phase_count
 lda phase_left
 bne phase_low
 dec phase_left+1
phase_low
 dec phase_left
 rts

; Keep using the selected pattern until the ten-second phase ends.
boss_preset_fire
 lda spiral_bursts
 cmp burst_limit
 bcc boss_preset_ready
 lda #0
 sta spiral_bursts
boss_preset_ready
 jmp fire_preset
boss_html dta 0
phase_left dta a(0)
phase_length dta a(0)
first_switch dta 0
length_lo dta <400,<480,<500,<600
length_hi dta >400,>480,>500,>600
