; Segments: frames + fade, AUDF, AUDC, AUDF change per frame. Zero ends a sound.
; 64 kHz base clock, one step per TV frame.
fade1=32
fade2=64
fade4=96
fx_table dta 0
; Gun, once per volley (six updates). Choose with GUN=1..3 ./build.sh.
 .ifndef GUN_STYLE
GUN_STYLE=1
 .endif
 ; Four frames at most: a PAL volley comes every fifth, which leaves a gap.
 .if GUN_STYLE=1        ; Laser: a bright crack that falls two octaves.
laser dta 1,7,$a5,0,3+fade1,14,$a6,12,0
 .elseif GUN_STYLE=2    ; Pulse: two quick bolts per volley.
laser dta 2+fade1,8,$a6,12,2+fade1,13,$a4,14,0
 .else                  ; Vulcan: a dry noise crack over a low thump.
laser dta 1,3,$87,0,1,40,$a7,0,2+fade1,70,$a5,40,0
 .endif
; The fighter spins down until the breakup explosion takes over.
loss_dive dta 30,30,$a8,5,0
; Bomb: ready arpeggio, whistle, concussion. The boss alarm sits between them.
charge_chirp dta 3,47,$a5,0,3,35,$a5,0,9+fade2,23,$a5,0,0
bomb_launch dta 3,6,$87,3,18+fade4,20,$a6,2,0
siren dta 11,70,$a7,<-3,12+fade4,70,$a7,<-3,0
blast dta 2,5,$8e,4,6+fade2,20,$8c,8,20+fade2,90,$0a,8,0
; Hits, heavy volleys and menus.
impact dta 3+fade1,11,$45,3,0
heavy_zap dta 4+fade1,8,$c4,7,0
menu_tick dta 3+fade1,60,$a5,0,0
menu_move dta 4+fade1,30,$a5,<-3,0
menu_select dta 4,60,$a6,0,4,47,$a6,0,10+fade2,39,$a6,0,0
; Fighter, larger hull, own ship, boss.
pop dta 1,4,$8a,0,9+fade1,12,$88,5,0
boom dta 2,8,$8c,6,16+fade2,30,$8a,8,8+fade2,180,$04,6,0
ship_loss dta 3,6,$8e,6,24+fade2,30,$8c,7,16+fade4,200,$06,2,0
boss_boom dta 8+fade2,10,$8e,8,8+fade2,16,$8e,9,8+fade2,8,$8e,10
 dta 31+fade4,40,$0e,6,28+fade4,226,$07,1,0
 ert *-fx_table>256

menu_sound
 lda #menu_move-fx_table
 bne menu_play
confirm_sound
 lda #menu_select-fx_table
menu_play
 sta fx_impact
 rts

sound_page
 jsr menu_sound
 jmp brief_draw
sound_close
 jsr confirm_sound
 jmp title_highlight
sound_title
 jsr menu_sound
 jmp title_highlight

; Y = slot of the destroyed enemy. Keep the largest explosion of this frame.
kill_sound
 stx kill_x
 ldx etype,y
 lda kill_sounds,x
 cpx #1
 bne kill_play
 cpy barrage_slot       ; A heavy can share the hull type of a fighter.
 bne kill_play
 lda #boom-fx_table
kill_play
 ldx kill_x
 cmp fx_heavy
 bcc kill_quiet
 sta fx_heavy
kill_quiet
 rts
kill_x dta 0
