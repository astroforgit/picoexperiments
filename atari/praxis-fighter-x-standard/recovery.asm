; Keep encounters moving while the destroyed fighter is off the controls.
recovery_tick
 dec respawn_time
 bne recovery_done
 lda lives
 beq last_ship
 lda #64
 sta px
 lda #100
 sta py
 lda #0
 sta charge
 lda $d014
 and #14
 beq pal_grace
 lda #30
 bne set_grace
pal_grace
 lda #25
set_grace
 sta iframes
recovery_done
 rts
last_ship
 lda #2
 sta mode
 lda #1
 sta latch
 rts

; Replace the fighter PMG with a two-frame burst at the impact position.
show_burst
 lda px
 clc
 adc #60
 sta $d001
 lda #0
 sta $d000
 lda #$2e
 sta $d013
 ldx py
 lda ship_y,x
 sta ship_prev
 tax
 ldy #0
 lda respawn_time
 cmp #5
 bcs burst_row
 ldy #14
burst_row
 lda burst_pixels,y
 sta PMRAM+$500,x
 inx
 iny
 cpy #14
 beq burst_done
 cpy #28
 bne burst_row
burst_done
 rts
burst_pixels dta 0,0,$10,$42,$18,$3c,$7e,$3c,$18,$42,$08,0,0,0
 dta $81,0,$24,$81,0,$42,$81,0,$42,0,$81,$24,0,$81

title_engines
 txa
 lsr
 cmp engine_lit
 jeq engines_done
 sta engine_lit
 icl 'title-engines.asm'
engines_done
 rts
engine_lit dta 0
energy_pixels
 :51 dta [[#*32]+49]/50
 :36 dta [[#*32]+34]/35
 :21 dta [[#*32]+19]/20
 :11 dta [[#*32]+9]/10
