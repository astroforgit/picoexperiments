; Stock XL/XE renderer. Two 128x128 ANTIC bitmaps and one cached room.
; Each display page keeps separate dirty byte spans for its 16 eight-line bands.
st_dst  = $d2
st_src  = $d4
st_map  = $d6
screen_high dta $10,$90
stock_setup
        mwa #stock_dl $0230
        lda #$21
        sta SDMCTL
        lda #$88
        sta $02c4
        lda #$3a
        sta $02c5
        lda #$0e
        sta $02c6
        lda #0
        sta COLOR4
        sta st_baking
        sta st_skip
        sta st_skips
        sta st_force
        sta st_flash
        rts
basic_off
        lda PORTB
        ora #2
        sta PORTB
        rts
apply_flash
        lda palflash
        cmp st_flash
        beq sf_done
        sta st_flash
        cmp #10
        beq sf_normal
        tax
        lda flash_colors,x
        jmp sf_store
sf_normal lda #$88
sf_store sta $02c4
sf_done rts
flash_colors dta 0,$82,$34,0,0,0,0,$0e
stock_sky
        and #15
        tax
        lda sky_colors,x
        sta COLOR4
        rts
sky_colors dta 0,$82,$32,$b2,$24,$04,$08,$0a,$34,$28,$18,$b8,$86,$84,$38,$18
        .align $100
stock_dl dta $70,$70,$70,$4d
display_address dta a($9000),$0e
        :63 dta $0d,$0e
        dta $41,a(stock_dl)

stock_load_map
        ldx lvl
        lda room_offset_lo,x
        clc
        adc #<stock_maps
        sta st_map
        lda room_offset_hi,x
        adc #>stock_maps
        sta st_map+1
        ldx #0
sm_token jsr sm_read
        tay
        and #127
        sta st_count
        tya
        bmi sm_repeat
sm_literal jsr sm_read
        sta room_tiles,x
        inx
        dec st_count
        bpl sm_literal
        jmp sm_end
sm_repeat jsr sm_read
        sta st_col
        txa
        sec
        sbc st_col
        tay
        inc st_count
        inc st_count
        inc st_count
sm_run  lda room_tiles,y
        iny
        sta room_tiles,x
        inx
        dec st_count
        bne sm_run
sm_end  txa
        bne sm_token
        rts
sm_read ldy #0
        lda (st_map),y
        inc st_map
        bne sm_ret
        inc st_map+1
sm_ret  rts

bake_room
        lda #$b0
        sta st_base
        sta st_baking
        sta st_dst+1
        ldy #0
        sty st_dst
        lda #0
        ldx #16
sb_zero sta (st_dst),y
        iny
        bne sb_zero
        inc st_dst+1
        dex
        bne sb_zero
        sta dr_fx
        sta dr_fy
        sta dr_var
        sta st_tile
        sta st_chest
        lda #4
        sta st_layer
sb_tiles ldy st_tile
        lda room_tiles,y
        cmp #96
        bne sb_not_chest
        sta st_chest
sb_not_chest tax
        lda tile_flags,x
        and st_layer
        beq sb_next
        tya
        and #15
        asl
        asl
        asl
        clc
        adc #64
        ldx st_layer
        cpx #2
        bne sb_x
        ldx lvl
        cpx #31
        bne sb_x
        sec
        sbc #4
sb_x    sta dr_x
        tya
        and #$f0
        lsr
        clc
        adc #64
        sta dr_y
        lda room_tiles,y
        jsr spr_draw
sb_next inc st_tile
        bne sb_tiles
        lsr st_layer
        lda st_layer
        cmp #2
        beq sb_tiles
        lda lvl
        cmp #31
        bne sb_done
        jsr stock_credits
sb_done lda #0
        sta st_baking
        lda #3
        sta st_force
        rts

 ; Restore the terrain over first-pass objects (platforms and the big chest).
stock_foreground
        ldy st_skip
        beq stock_foreground_visible
        rts
stock_foreground_visible
        lda list_n+3
        bne sfg_start
        lda st_chest
        jeq sfg_done
sfg_start lda #0
        sta st_band
sfg_band lda st_band
        ora st_bandbase
        tay
        lda st_min,y
        bmi sfg_skip
        lsr
        sta st_tile
        lda st_max,y
        lsr
        sta st_layer
        lda st_band
        ora #$b0
        sta sfg_src+2
        sta sfg_over+2
        lda st_band
        ora st_base
        sta sfg_dst+2
        sta sfg_store+2
sfg_loop lda st_band
        asl
        asl
        asl
        asl
        ora st_tile
        tay
        lda room_tiles,y
        tax
        lda tile_flags,x
        and #2
        beq sfg_next
        ; Terrain and scenery occupy distinct map cells. At a terrain cell
        ; the cache itself is the exact opaque foreground stencil.
        lda st_tile
        asl
        tax
        lda #8
        sta st_ring
sfg_pair lda #2
        sta st_count
sfg_src lda $b000,x
        beq sfg_byte
        tay
sfg_dst lda $1000,x
        and keep_pairs,y
sfg_over ora $b000,x
sfg_store sta $1000,x
sfg_byte inx
        dec st_count
        bne sfg_src
        txa
        clc
        adc #30
        tax
        dec st_ring
        bne sfg_pair
sfg_next inc st_tile
        lda st_layer
        cmp st_tile
        bcs sfg_loop
sfg_skip inc st_band
        lda st_band
        cmp #16
        jne sfg_band
sfg_done rts

stock_restore
        ldy st_skip
        beq stock_restore_visible
        rts
stock_restore_visible
        ldx back_bank
        lda screen_high,x
        sta st_base
        txa
        asl
        asl
        asl
        asl
        sta st_bandbase
        tay
        lda st_force
        and bankbit,x
        beq sr_start
        eor st_force
        sta st_force
        ldx #16
sr_full lda #0
        sta st_min,y
        lda #31
        sta st_max,y
        iny
        dex
        bne sr_full
sr_start lda #0
        sta st_band
sr_band lda st_band
        ora st_bandbase
        tay
        ldx st_min,y
        bmi sr_skip
        lda st_max,y
        clc
        adc #1
        sta sr_limit+1
        lda st_band
        ora #$b0
        :8 sta sr_copy+2+#*6
        lda st_band
        ora st_base
        :8 sta sr_copy+5+#*6
sr_copy
        .rept 8
        lda $b000+32*#,x
        sta $1000+32*#,x
        .endr
        inx
sr_limit cpx #32
        bne sr_copy
sr_skip lda #255
        sta st_min,y
        lda #0
        sta st_max,y
        inc st_band
        lda st_band
        cmp #16
        jne sr_band
        rts
bankbit dta 1,2
; Bounds are biased, inclusive. Clip to the actual 128-square before marking.
st_bounds
        lda st_x0
        cmp #192
        jcs st_clipped
        cmp #64
        bcs stb_x
        lda #64
stb_x   sta st_x0
        lda st_x1
        cmp #64
        jcc st_clipped
        cmp #192
        bcc stb_r
        lda #191
stb_r   sta st_x1
        lda st_y0
        cmp #192
        jcs st_clipped
        cmp #64
        bcs stb_y
        lda #64
stb_y   sta st_y0
        lda st_y1
        cmp #64
        jcc st_clipped
        cmp #192
        bcc stb_b
        lda #191
stb_b   sta st_y1
        lda st_x0
        lsr
        lsr
        sec
        sbc #16
        sta st_l
        lda st_x1
        lsr
        lsr
        sec
        sbc #16
        sta st_r
        lda st_baking
        bne stb_ok
        lda st_y1
        sec
        sbc #64
        lsr
        lsr
        lsr
        ora st_bandbase
        sta st_last
        lda st_y0
        sec
        sbc #64
        lsr
        lsr
        lsr
        ora st_bandbase
        tax
stb_mark lda st_l
        cmp st_min,x
        bcs stb_max
        sta st_min,x
stb_max lda st_r
        cmp st_max,x
        bcc stb_next
        sta st_max,x
stb_next cpx st_last
        beq stb_ok
        inx
        bne stb_mark
stb_ok  clc
        rts
st_clipped  sec
        rts
; A is biased Y.
st_row  sec
        sbc #64
        tax
        lda st_rowlo,x
        sta st_dst
        txa
        lsr
        lsr
        lsr
        ora st_base
        sta st_dst+1
        rts
st_rowlo :128 dta <(#*32)
st_down lda st_dst
        clc
        adc #32
        sta st_dst
        bcc st_dn
        inc st_dst+1
st_dn   rts

spr_draw
        ldy st_skip
        beq spr_draw_visible
        rts
spr_draw_visible
        sta st_id
        lda dr_x
        cmp #57
        jcc st_return
        cmp #192
        jcs st_return
        sta st_x0
        clc
        adc #7
        sta st_x1
        lda dr_y
        cmp #57
        jcc st_return
        cmp #192
        jcs st_return
        sta st_y0
        clc
        adc #7
        sta st_y1
        jsr st_bounds
        lda st_id
        cmp #16
        bcs ss_tile
        ldx dr_var
        beq ss_tile
        clc
        adc variant_off-1,x
ss_tile tax
        lda tile_lo,x
        sta st_src
        lda tile_hi,x
        sta st_src+1
        lda dr_x
        and #3
        ora dr_fx
        ora dr_fy
        bne ss_generic
        lda dr_x
        cmp #64
        bcc ss_generic
        cmp #185
        bcs ss_generic
        lda dr_y
        cmp #64
        bcc ss_generic
        cmp #185
        bcs ss_generic
        jsr st_row
        lda st_dst
        ora st_l
        sta st_dst
        lda st_src
        sta ss_fast_a+1
        sta ss_fast_b+1
        lda st_src+1
        sta ss_fast_a+2
        sta ss_fast_b+2
        ldx #0
ss_fast_row
        ldy #0
ss_fast_a lda $ffff,x
        sta ss_ink_a+1
        tay
        lda keep_pairs,y
        ldy #0
        and (st_dst),y
ss_ink_a ora #0
        sta (st_dst),y
        inx
ss_fast_b lda $ffff,x
        sta ss_ink_b+1
        tay
        lda keep_pairs,y
        ldy #1
        and (st_dst),y
ss_ink_b ora #0
        sta (st_dst),y
        jsr st_down
        inx
        cpx #16
        bne ss_fast_row
        rts
ss_generic lda st_y0
        sec
        sbc dr_y
        asl
        ldx dr_fy
        beq ss_y
        eor #14
ss_y    sta st_sy
        lda st_y1
        sec
        sbc st_y0
        sta st_count
        lda dr_x
        lsr
        lsr
        sec
        sbc #16
        sta st_col
        lda st_y0
        jsr st_row
ss_loop ldy st_sy
        lda (st_src),y
        sta st_a
        iny
        lda (st_src),y
        ldx dr_fx
        beq ss_pair
        tax
        lda rev_pairs,x
        ldx st_a
        sta st_a
        lda rev_pairs,x
ss_pair sta st_b
        lda #0
        sta st_c
        lda dr_x
        and #3
        tax
        beq ss_paint
ss_shift lsr st_a
        ror st_b
        ror st_c
        lsr st_a
        ror st_b
        ror st_c
        dex
        bne ss_shift
ss_paint ldy st_col
        .rept 3
        cpy #32
        bcs @+
        ldx st_a+#
        beq @+
        lda (st_dst),y
        and keep_pairs,x
        ora st_a+#
        sta (st_dst),y
@       iny
        .endr
        dec st_count
        bmi st_return
        lda st_sy
        ldx dr_fy
        beq ss_down
        sec
        sbc #4
ss_down clc
        adc #2
        sta st_sy
        jsr st_down
        jmp ss_loop
st_return rts
variant_off dta 128,144,160
tile_lo :128 dta <($0800+16*#)
        :48 dta <($ad00+16*#)
tile_hi :128 dta >($0800+16*#)
        :48 dta >($ad00+16*#)

stock_platform
        ldy st_skip
        beq stock_platform_visible
        rts
stock_platform_visible
        lda o_x,x
        cmp #49
        jcc spl_done
        cmp #192
        jcs spl_done
        sta st_x0
        lsr
        lsr
        sec
        sbc #16
        sta st_col
        lda o_x,x
        and #3
        tay
        lda spl_offset,y
        sta st_sy
        lda st_x0
        clc
        adc #15
        sta st_x1
        lda o_y,x
        sec
        sbc #1
        sta st_y0
        sta st_pixel
        clc
        adc #3
        sta st_y1
        jsr st_bounds
        jcs spl_done
        lda st_y0
        sec
        sbc st_pixel
        tax
        lda spl_clip,x
        clc
        adc st_sy
        sta st_sy
        lda st_y0
        jsr st_row
spl_row ldy st_col
        ldx st_sy
        .rept 5
        cpy #32
        bcs @+
        lda (st_dst),y
        ora platform_rows,x
        sta (st_dst),y
@       inx
        iny
        .endr
        stx st_sy
        lda st_y0
        cmp st_y1
        beq spl_done
        inc st_y0
        jsr st_down
        jmp spl_row
spl_done ldx self
        rts
spl_offset dta 0,20,40,60
spl_clip dta 0,5,10,15

fill_rect
        ldy st_skip
        beq fill_rect_visible
        rts
fill_rect_visible
        lda dr_x
        ldx dr_x1
        cmp dr_x1
        bcc srect_x
        txa
        ldx dr_x
srect_x sta st_x0
        stx st_x1
        lda dr_y
        ldx dr_y1
        cmp dr_y1
        bcc srect_y
        txa
        ldx dr_y
srect_y sta st_y0
        stx st_y1
        jsr st_bounds
        bcs srect_end
        lda dr_c
        and #15
        tax
        ldy stock_colors,x
        lda flat_color,y
        sta st_ink
        lda st_x0
        and #3
        tax
        lda left_mask,x
        sta st_lmask
        lda st_x1
        and #3
        tax
        lda right_mask,x
        sta st_rmask
        lda st_l
        cmp st_r
        bne srect_lines
        lda st_lmask
        and st_rmask
        sta st_lmask
srect_lines lda st_y0
        jsr st_row
srect_line ldy st_l
        lda (st_dst),y
        eor st_ink
        and st_lmask
        eor (st_dst),y
        sta (st_dst),y
        cpy st_r
        beq srect_next
        iny
        lda st_ink
srect_mid cpy st_r
        beq srect_last
        sta (st_dst),y
        iny
        bne srect_mid
srect_last lda (st_dst),y
        eor st_ink
        and st_rmask
        eor (st_dst),y
        sta (st_dst),y
srect_next lda st_y0
        cmp st_y1
        beq srect_end
        inc st_y0
        jsr st_down
        jmp srect_line
srect_end rts
flat_color dta 0,$55,$aa,$ff
left_mask dta $ff,$3f,$0f,3
right_mask dta $c0,$f0,$fc,$ff

; Circles retain the original three- or five-pixel silhouette.
circ_draw
        ldy st_skip
        beq circ_draw_visible
        rts
circ_draw_visible
        sta st_radius
        lda dr_x
        cmp #66
        jcc scirc_slow
        cmp #190
        jcs scirc_slow
        lda dr_y
        cmp #66
        jcc scirc_slow
        cmp #190
        jcs scirc_slow
        sec
        sbc st_radius
        sta st_y0
        lda dr_y
        clc
        adc st_radius
        sta st_y1
        lda dr_x
        sec
        sbc st_radius
        sta st_x0
        lda dr_x
        clc
        adc st_radius
        sta st_x1
        jsr st_bounds
        ldx dr_c
        ldy stock_colors,x
        lda flat_color,y
        sta st_ink
        lda st_x0
        and #3
        asl
        asl
        asl
        ldx st_radius
        cpx #2
        bne scirc_index
        ora #32
scirc_index sta st_ring
        lda st_y0
        jsr st_row
        lda st_dst
        ora st_l
        sta st_dst
        lda st_radius
        asl
        sta st_count
scirc_fast ldx st_ring
        ldy #0
        lda (st_dst),y
        eor st_ink
        and circle_left,x
        eor (st_dst),y
        sta (st_dst),y
        lda circle_right,x
        beq scirc_advance
        iny
        lda (st_dst),y
        eor st_ink
        and circle_right,x
        eor (st_dst),y
        sta (st_dst),y
scirc_advance dec st_count
        bmi scirc_done
        jsr st_down
        inc st_ring
        bne scirc_fast
scirc_done rts
scirc_slow lda st_radius
        sta st_radius
        lda dr_x
        sta st_cx
        lda dr_y
        sta st_cy
        sec
        sbc st_radius
        sta dr_y
        lda st_radius
        asl
        sta st_diam
        sta st_ring
scirc_line lda #0
        ldx st_ring
        beq scirc_tip
        cpx st_diam
        bne scirc_span
scirc_tip lda #1
scirc_span sta st_inset
        lda st_cx
        sec
        sbc st_radius
        clc
        adc st_inset
        sta dr_x
        lda st_cx
        clc
        adc st_radius
        sec
        sbc st_inset
        sta dr_x1
        lda dr_y
        sta dr_y1
        jsr fill_rect
        inc dr_y
        dec st_ring
        bpl scirc_line
        lda st_cx
        sta dr_x
        lda st_cy
        sta dr_y
        rts

print   ldy st_skip
        beq print_visible
        rts
print_visible lda #0
        sta st_ch
sp_char ldy st_ch
        lda (txtp),y
        jeq sp_end
        and #127
        tax
        lda ascii_glyph,x
        cmp #255
        jeq st_font_next
        tax
        lda glyph_lo,x
        sta st_src
        lda glyph_hi,x
        sta st_src+1
        lda dr_x
        sta st_x0
        clc
        adc #2
        sta st_x1
        lda dr_y
        sta st_y0
        clc
        adc #4
        sta st_y1
        jsr st_bounds
        jcs st_font_next
        ldx dr_c
        ldy text_colors,x
        lda flat_color,y
        sta st_ink
        lda st_y0
        jsr st_row
        lda dr_x
        lsr
        lsr
        sec
        sbc #16
        sta st_col
        lda dr_x
        and #3
        asl
        asl
        asl
        sta st_bits
st_font_row lda st_y0
        sec
        sbc dr_y
        tay
        lda (st_src),y
        ora st_bits
        tax
        ldy st_col
        cpy #32
        bcs sp_right
        lda (st_dst),y
        eor st_ink
        and font_left,x
        eor (st_dst),y
        sta (st_dst),y
sp_right iny
        cpy #32
        bcs sp_advance
        lda font_right,x
        beq sp_advance
        lda (st_dst),y
        eor st_ink
        and font_right,x
        eor (st_dst),y
        sta (st_dst),y
sp_advance
        lda st_y0
        cmp st_y1
        jeq st_font_next
        inc st_y0
        jsr st_down
        jmp st_font_row
st_font_next lda dr_x
        clc
        adc #4
        sta dr_x
        inc st_ch
        jmp sp_char
sp_end  rts
text_colors dta 0,1,1,1,2,3,3,3,2,2,3,3,1,1,2,3
glyph_lo :64 dta <(stock_font+5*#)
glyph_hi :64 dta >(stock_font+5*#)

st_min :32 dta 255
st_max :32 dta 0
st_base dta 0
st_skip dta 0
st_skips dta 0
st_baking dta 0
st_chest dta 0
st_flash dta 0
st_bandbase dta 0
st_band dta 0
st_force dta 0
st_last dta 0
st_x0 dta 0
st_x1 dta 0
st_y0 dta 0
st_y1 dta 0
st_l dta 0
st_r dta 0
st_tile dta 0
st_layer dta 0
st_id dta 0
st_count dta 0
st_col dta 0
st_sy dta 0
st_a dta 0
st_b dta 0
st_c dta 0
st_lmask dta 0
st_rmask dta 0
st_radius dta 0
st_cx dta 0
st_cy dta 0
st_diam dta 0
st_ring dta 0
st_inset dta 0
st_ch dta 0
st_bits dta 0
st_ink dta 0
st_pixel dta 0
st_save dta 0

        icl 'gen/standard/tables.asm'
stock_unpack
        ldx #0
su_loop .rept 8
        lda $a000+256*#,x
        sta $0800+256*#,x
        .endr
        .rept 3
        lda $a800+256*#,x
        sta $ad00+256*#,x
        .endr
        inx
        bne su_loop
        rts
stock_font ins 'gen/standard/font.bin'
stock_maps ins 'gen/standard/rooms.bin'
