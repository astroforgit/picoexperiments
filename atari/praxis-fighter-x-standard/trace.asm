; The sine encounter borrows 24 writable tiles. All other encounters start
; their dynamic glyph pool at the original address.
normal_pellets
 mwa #draw_pellets hostile_dispatch+1
 lda #first_dynamic
 sta frame_glyph_start+1
 sta merge_limit+1
 rts
prepare_trace_font
 mwa #draw_sine_rounds hostile_dispatch+1
 lda #first_dynamic+24
 sta frame_glyph_start+1
 sta merge_limit+1
 ldx #0
trace_tile
 txa
 and #3
 tay
 txa
 and #$f8
 lsr
 sta trace_base
 tya
 ora trace_base
 tay
 txa
 eor #4
 and #4
 beq upper_blank
 lda trace_masks,y
upper_blank
 sta FONT0+first_dynamic*8,x
 sta FONT0+$400+first_dynamic*8,x
 txa
 and #4
 beq lower_blank
 lda trace_masks,y
lower_blank
 sta FONT0+(first_dynamic+12)*8,x
 sta FONT0+$400+(first_dynamic+12)*8,x
 inx
 cpx #96
 bne trace_tile
 rts

draw_sine_rounds
 ldx #NB-1
trace_round
 ldy by,x
 beq trace_next
 lda trace_half,y
 ldy bdx,x
 clc
 adc trace_shape,y
 ldy by,x
 sta point_char
 lda bx,x
 lsr
 lsr
 ora line_low,y
 sta cell
 lda line_high,y
 ora screen_page
 sta cell+1
 ldy #0
 lda (cell),y
 bmi trace_plain
 bne trace_overlap
trace_plain
 lda point_char
 sta (cell),y
trace_next
 dex
 bpl trace_round
 rts
trace_overlap
 cmp point_char
 beq trace_next
 stx slot
 ldx #2
 stx ink
 jsr merge
 ldx slot
 jmp trace_next

paint_trace
 lda point_char
 sec
 sbc #first_dynamic
 ldy #0
 cmp #12
 bcc trace_rows
 sbc #12
 ldy #4
trace_rows
 asl
 asl
 tax
 .rept 4
 lda trace_masks,x
 ora (glyph_ptr),y
 sta (glyph_ptr),y
 iny
 inx
 .endr
 rts
trace_base dta 0
