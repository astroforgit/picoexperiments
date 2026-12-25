; 64 kHz base clock. Pairs are AUDF/AUDC, one per displayed frame.
fx_table dta 0,0
; A two-note ready signal and a breath of exhaust on release.
charge_chirp dta 76,$a4,76,$a3,3,$a0,48,$a5,48,$a4,48,$a2,0,0
bomb_launch dta 7,$83,11,$85,19,$87,27,$85,44,$83,60,$81,0,0
; Concussion, low fundamental, then two quieter debris impacts.
blast dta 7,$8d,11,$8b,227,$ac,255,$ab,255,$a9,255,$a6,255,$a4
 dta 23,$87,40,$85,64,$82,3,$a0,19,$84,52,$83,105,$81,0,0
impact dta 11,$46,11,$43,0,0
; Two-tone alarm for an approaching boss.
siren :8 dta 45,$a7
 :8 dta 60,$a7
 dta 0,0
menu_tick dta 60,$a4,60,$a2,0,0
 ert *-fx_table>256

; Laser Gates $4823: each enemy explosion stage lasts four frames.
; The final stage sounds for one frame; explicitly release the channel after it.
gates_explosion_ticks = 70
gates_explosion_tick
 lda fx_heavy
 beq gates_explosion_done
 dec fx_heavy
 beq gates_explosion_off
 lda #gates_explosion_ticks-1
 sec
 sbc fx_heavy
 lsr
 lsr
 sec
 sbc #3
 eor #15
 tax
 asl
 asl
 sta $d206
 txa
 and #15
 sta $d207
 rts
gates_explosion_off
 lda #0
 sta $d207
gates_explosion_done
 rts
