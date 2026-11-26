; 15 kHz base clock. Pairs are AUDF/AUDC, one per displayed frame.
; Cannon: snare attack and a muted bass knock, followed by a silent gap.
fx_table dta 0,0
laser dta 1,$89,26,$a7,53,$a3,0,0
; A two-note ready signal and a breath of exhaust on release.
charge_chirp dta 18,$a4,18,$a3,0,$a0,11,$a5,11,$a4,11,$a2,0,0
bomb_launch dta 1,$83,2,$85,4,$87,6,$85,10,$83,14,$81,0,0
; Concussion, low fundamental, then two quieter debris impacts.
blast dta 1,$8d,2,$8b,55,$ac,78,$ab,91,$a9,100,$a6,102,$a4
 dta 5,$87,9,$85,15,$82,0,$a0,4,$84,12,$83,25,$81,0,0
impact dta 2,$46,2,$43,0,0
burst dta 1,$8a,3,$87,26,$c7,0,$a0,2,$88,7,$85,18,$83,28,$81,0,0
; Three falling notes ring out before the delayed hull breakup.
ship_loss dta 11,$a8,11,$a7,11,$a4,0,$a0,15,$a8,15,$a7,15,$a4
 dta 0,$a0,23,$a9,23,$a8,23,$a6,23,$a4,23,$a2,0,0
menu_tick dta 14,$a4,14,$a2,0,0
 ert *-fx_table>256
