; Modal briefing and pilot dossiers. The game loop resumes on confirmation or launch.
brief_ptr=$a0
brief_text=$a2
brief_font=$a4
brief_dest=$a6
 .ifndef INTRO_ONLY
brief_start
brief_roster
 lda active_pilot
 clc
 adc #brief_story_count
 sta brief_card
brief_open
 lda #1
 sta latch
 sta brief_stick
brief_show
 jsr brief_draw
brief_poll
 lda $14
brief_wait
 cmp $14
 beq brief_wait
brief_pick
 jsr pilot_keyboard
 lda active_pilot
 clc
 adc #brief_story_count
 cmp brief_card
 bne brief_roster
 lda $d300
 and #12
 cmp #12
 beq brief_centered
 ldy brief_stick
 bne brief_fire
 inc brief_stick
 ldx active_pilot
 cmp #8
 beq brief_left
 inx
 cpx #brief_pilot_count
 bcc brief_switch
 ldx #0
 beq brief_switch
brief_left
 dex
 bpl brief_switch
 ldx #brief_pilot_count-1
brief_switch
 jsr pilot_select
 jmp brief_roster
brief_centered
 lda #0
 sta brief_stick
brief_fire
 lda $d010
 beq brief_pressed
 lda #0
 sta latch
 jmp brief_poll
brief_pressed
 lda latch
 bne brief_poll
 inc latch
 lda $14
 sta lastframe
 lda #0
 sta title_choice
 jsr title_highlight
 jmp render

 .endif
brief_draw
 jsr wait_blt
 ldx brief_card
 lda brief_hdr_lo,x
 sta brief_ptr
 lda brief_hdr_hi,x
 sta brief_ptr+1
 lda brief_hdr_bank,x
 ldy #$5f
 sta (vb),y
 ; Cache the picture descriptor, palette and text grid before paging VRAM.
 ldy #0
brief_cache_first
 lda (brief_ptr),y
 sta brief_header,y
 iny
 bne brief_cache_first
 inc brief_ptr+1
 lda #149
 ldx brief_card
 cpx #brief_story_count
 bcc brief_cache_size
 cpx #brief_credits_card
 beq brief_cache_size
 lda #149+54           ; Pilot descriptor also carries the 12x9 packed hull.
brief_cache_size
 sta brief_cache_end+1
brief_cache_last
 lda (brief_ptr),y
 sta brief_header+256,y
 iny
brief_cache_end
 cpy #149
 bne brief_cache_last
 mwa #brief_grid brief_text
 lda brief_header
 sta brief_ptr
 lda brief_header+1
 sta brief_ptr+1
 lda #0
 ldx brief_card
 cpx #brief_credits_card
 bne brief_set_y
 adw brief_text #63
 lda #24
brief_set_y
 sta brief_y
brief_scanline
 lda brief_y
 and #7
 tax
 lda brief_font_lo,x
 sta brief_font
 lda brief_font_hi,x
 sta brief_font+1
 lda brief_y
 :3 lsr
 tay
 lda brief_inks,y
 sta brief_fg+1
 ldx #0
 stx brief_col
brief_glyph
 ldy brief_col
 lda (brief_text),y
 tay
 lda (brief_font),y
 sta brief_bits
 ldy #6
brief_pixel
 asl brief_bits
 bcc brief_black
brief_fg lda #146
 bne brief_write
brief_black lda #144
brief_write sta brief_line,x
 inx
 dey
 bne brief_pixel
 inc brief_col
 lda brief_col
 cmp #21
 bne brief_glyph
 lda #144
 sta brief_line+126
 sta brief_line+127
 lda brief_y
 sec
 sbc #16
 bcc brief_output
 cmp brief_header+4
 bcs brief_output
 ldy #$5f
 lda brief_header+2
 sta (vb),y
 ldy #0
 ldx #0
brief_pair
 lda (brief_ptr),y
 pha
 :4 lsr
 clc
 adc #148
 sta brief_line,x
 inx
 pla
 and #15
 clc
 adc #148
 sta brief_line,x
 inx
 iny
 cpx brief_header+3
 bcc brief_pair
 tya
 clc
 adc brief_ptr
 sta brief_ptr
 bcc brief_output
 inc brief_ptr+1
brief_output
 ldx brief_card
 cpx #brief_story_count
 bcc brief_write_line
 cpx #brief_credits_card
 beq brief_write_line
 lda brief_y
 sec
 sbc #53
 bcc brief_write_line
 cmp #18
 bcs brief_write_line
 lsr                    ; Double each of the nine hull rows.
 sta brief_bits
 asl
 adc brief_bits         ; A = three times the hull row.
 asl
 tay                    ; Six packed bytes per hull row.
 ldx #79
brief_ship_pair
 sty brief_ship_src
 lda brief_ship,y
 pha
 :4 lsr
 jsr brief_ship_pixel
 pla
 and #15
 jsr brief_ship_pixel
 iny
 cpx #103
 bcc brief_ship_pair
brief_write_line
 ldx brief_card
 cpx #brief_credits_card
 bne brief_back_page
 lda back
 eor #$40
 jmp brief_page_addr
brief_back_page
 lda back
brief_page_addr
 :4 lsr
 sta brief_page
 lda brief_y
 :5 lsr
 ora brief_page
 ora #128
 ldy #$5f
 sta (vb),y
 lda brief_y
 lsr
 and #15
 ora #$90
 sta brief_dest+1
 lda #0
 ror
 sta brief_dest
 cpx #brief_credits_card
 beq brief_popup_copy
 ldy #127
brief_copy
 lda brief_line,y
 sta (brief_dest),y
 dey
 bpl brief_copy
 jmp brief_line_done
brief_popup_copy
 ldy #123
 lda #145
 sta brief_line+4
 sta brief_line+123
 ldx brief_y
 cpx #24
 beq brief_popup_edge
 cpx #103
 beq brief_popup_edge
brief_popup_pixels
 lda brief_line,y
 sta (brief_dest),y
 dey
 cpy #3
 bne brief_popup_pixels
 beq brief_line_done
brief_popup_edge
 sta (brief_dest),y
 dey
 cpy #3
 bne brief_popup_edge
brief_line_done
 inc brief_y
 lda brief_y
 and #7
 bne brief_more
 adw brief_text #21
brief_more
 lda brief_y
 ldx brief_card
 cpx #brief_credits_card
 bne brief_normal_end
 cmp #104
 jcc brief_scanline
 bcs brief_load_palette
brief_normal_end
 cmp #128
 jcc brief_scanline
brief_load_palette
 ldy #$5f
 lda #$8e
 sta (vb),y
 ldy #$44
 lda #144
 sta (vb),y
 ldx #0
brief_palette
 ldy #$46
 lda brief_rgb,x
 sta (vb),y
 inx
 iny
 lda brief_rgb,x
 sta (vb),y
 inx
 iny
 lda brief_rgb,x
 sta (vb),y
 inx
 cpx #48
 bne brief_palette
 lda brief_card
 cmp #brief_credits_card
 beq brief_draw_done
 lda back
 beq brief_first
 lda #$c4
 bne brief_flip
brief_first lda #$c0
brief_flip
 ldy #$42
 sta (vb),y
 lda back
 eor #$40
 sta back
brief_draw_done
 rts
brief_ship_pixel
 beq brief_ship_clear
 tay
 lda brief_ship_inks,y
 ldy brief_ship_src
 sta brief_line,x
 sta brief_line+1,x
brief_ship_clear
 inx
 inx
 rts
 .ifndef INTRO_ONLY
title_input
 lda $d300
 and #3
 cmp title_vertical
 beq title_input_done
 sta title_vertical
 cmp #2
 beq title_up
 cmp #1
 bne title_input_done
 ldx title_choice
 inx
 cpx #3
 bcc title_move
 ldx #0
 beq title_move
title_up
 ldx title_choice
 dex
 bpl title_move
 ldx #2
title_move
 stx title_choice
 jmp title_highlight
title_input_done
 rts
credits_open
 lda #brief_credits_card
 sta brief_card
 jsr brief_draw
credits_release
 lda $d010
 beq credits_release
credits_close
 lda $d010
 bne credits_close
 lda #1
 sta latch
 lda $14
 sta lastframe
 jmp render
 .endif
brief_card dta 0
brief_y dta 0
brief_col dta 0
brief_bits dta 0
brief_stick dta 0
brief_page dta 0
brief_ship_src dta 0
brief_line :128 dta 0
brief_header :5 dta 0
brief_rgb :48 dta 0
brief_inks :16 dta 0
brief_grid :336 dta 0
brief_ship :54 dta 0
 .ifdef INTRO_ONLY
 icl 'gen/intro-pages.asm'
 .else
 icl 'gen/brief-pages.asm'
 .endif
