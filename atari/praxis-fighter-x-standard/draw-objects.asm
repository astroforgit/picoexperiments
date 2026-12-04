; Generated from the cartridge hulls by tools/assets.py.
draw_scout
 ldy enx,x
 lda scout_left,y
 sta column
 ldy eny,x
 lda scout_row_lo,y
 sta cell
 lda scout_row_hi,y
 ora screen_page
 sta cell+1
 ldy column
 lda #29
 sta (cell),y
 iny
 lda #30
 sta (cell),y
 jmp next_enemy
draw_turret
 ldy enx,x
 lda turret_left,y
 sta column
 ldy eny,x
 lda turret_row_lo,y
 sta cell
 lda turret_row_hi,y
 ora screen_page
 sta cell+1
 ldy column
 lda #31
 sta (cell),y
 iny
 lda #32
 sta (cell),y
 iny
 lda #33
 sta (cell),y
 jmp next_enemy
draw_heavy
 ldy enx,x
 lda heavy_left,y
 sta column
 ldy eny,x
 lda heavy_row_lo,y
 sta cell
 lda heavy_row_hi,y
 ora screen_page
 sta cell+1
 ldy column
 lda #34
 sta (cell),y
 iny
 lda #35
 sta (cell),y
 iny
 lda #36
 sta (cell),y
 iny
 lda #37
 sta (cell),y
 jmp next_enemy
draw_walker
 ldy enx,x
 lda walker_left,y
 sta column
 ldy eny,x
 lda walker_row_lo,y
 sta cell
 lda walker_row_hi,y
 ora screen_page
 sta cell+1
 ldy column
 lda #38
 sta (cell),y
 iny
 lda #39
 sta (cell),y
 iny
 lda #40
 sta (cell),y
 iny
 lda #41
 sta (cell),y
 iny
 lda #42
 sta (cell),y
 iny
 lda #43
 sta (cell),y
 iny
 lda #44
 sta (cell),y
 iny
 lda #45
 sta (cell),y
 iny
 lda #46
 sta (cell),y
 iny
 lda #47
 sta (cell),y
 lda column
 clc
 adc #32
 tay
 lda #48
 sta (cell),y
 iny
 lda #49
 sta (cell),y
 iny
 lda #50
 sta (cell),y
 iny
 lda #51
 sta (cell),y
 iny
 lda #52
 sta (cell),y
 iny
 lda #53
 sta (cell),y
 iny
 lda #54
 sta (cell),y
 iny
 lda #55
 sta (cell),y
 iny
 lda #56
 sta (cell),y
 iny
 lda #57
 sta (cell),y
 jsr boss_meter
 jmp next_enemy
