; Boss presentation: approach alarm, energy bar and burning hulls. Runs once per
; picture and adds at most five commands to the display list.
boss_show
 ; The alarm covers the last 60 rows before the midboss (row 1792) and walker (271).
 lda world+1
 ldy world
 cmp #7
 bne alarm_walker
 lda midboss_down
 bne boss_find
 beq alarm_range
alarm_walker
 cmp #1
 bne boss_find
 tya
 sec
 sbc #16
 bcc boss_find
 tay
alarm_range
 cpy #60
 bcs boss_find
 lda ticks
 and #31
 cmp #16
 bcc boss_find
 bne alarm_sign
 lda #siren-fx_table
 sta fx_secondary
alarm_sign
 ldx #warnmsg
 jsr banner
boss_find
 ldx #NEN-1
boss_scan
 lda ehp,x
 beq boss_next
 ldy #85              ; Bar lengths: walker 680/8, midboss 390/8, heavy 45.
 lda etype,x
 cmp #11
 beq boss_eighth
 ldy #48
 cmp #9
 beq boss_eighth
 cpx barrage_slot
 bne boss_next
 ldy #45
 lda ehp,x
 bne boss_found
boss_next
 dex
 bpl boss_scan
 rts
boss_eighth
 lda hp_at_zero,x     ; A stored low byte of one can stand for zero.
 eor #1
 beq boss_low
 lda ehp,x
boss_low
 sta boss_fill
 lda hp_high,x
 .rept 3
 lsr
 ror boss_fill
 .endr
 lda boss_fill
boss_found
 sta boss_fill
 sty boss_full
 lda visible,x
 jeq boss_hidden
 stx slot
 ; Below a third of its energy the hull burns.
 lda boss_fill
 asl
 adc boss_fill
 bcs boss_bar
 cmp boss_full
 bcs boss_bar
 lda ticks
 lsr
 lsr
 lsr
 and #7
 tay
 lda burn_x,y
 ldx boss_full
 cpx #85
 beq burn_wide
 cmp #128             ; Narrow hulls use a quarter of the spread.
 ror
 cmp #128
 ror
burn_wide
 ldx slot
 clc
 adc enx,x
 sta ex
 lda burn_y,y
 clc
 adc eny,x
 sta ey
 lda ticks
 lsr
 and #2
 tay
 ldx blast_frame+1,y
 jsr clipped_center
boss_bar
 lda #126
 sec
 sbc boss_full
 sta ex
 lda #1
 sta ey
 lda boss_full
 clc
 adc #1
 ldx #bar_back
 jsr draw_part
 inc ex
 inc ey
 ldy boss_fill
 beq boss_hidden
 dey
 tya
 ldx #bar_fill
; Draw sprite X with only its first A+1 columns.
draw_part
 pha
 jsr draw
 lda list
 sec
 sbc #9               ; Width field of the command just written.
 sta ptr
 lda list+1
 sbc #0
 sta ptr+1
 ldy #0
 pla
 sta (ptr),y
boss_hidden rts
burn_x dta 236,24,250,12,226,36,4,244
burn_y dta 4,250,8,254,252,6,246,10
boss_fill dta 0
boss_full dta 0
