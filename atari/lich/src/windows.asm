; ------------------------------------------------------------------
; Windows: alerts, modal message boxes, menus and the HUD
; (add_window, show_alert, add_modal, update_windows, draw_windows).
; w_i = current window.
; ------------------------------------------------------------------
wl_base
        .rept MAXWIN
        dta #*WL
        .endr
wb_lo
        .rept MAXWIN*2
        dta <(wn_buf+#*48)
        .endr
wb_hi
        .rept MAXWIN*2
        dta >(wn_buf+#*48)
        .endr

windows_reset
        ldx #MAXWIN-1
        lda #0
wr_l    sta wn_on,x
        dex
        bpl wr_l
        sta nwin
        sta nmodal
        lda #$ff
        sta modal_top
        rts

; win_new(A = x, X = y) -> w_i
win_new sta wn_nx
        stx wn_ny
        ldx #0
wn_f    lda wn_on,x
        beq wn_ok
        inx
        cpx #MAXWIN
        bne wn_f
        ; full: drop the oldest alert
        ldy #0
wn_old  ldx win_list,y
        lda wn_haslife,x
        bne wn_drop
        iny
        cpy nwin
        bne wn_old
        ldx win_list
wn_drop jsr win_delete
        jmp wn_f
wn_ok   stx w_i
        cpx talk_w
        bne wn_ok1
        lda #$ff
        sta talk_w
wn_ok1  cpx itp_w
        bne wn_ok2
        lda #$ff
        sta itp_w
wn_ok2
        lda #1
        sta wn_on,x
        lda wn_nx
        sta wn_x,x
        lda wn_ny
        sta wn_yh,x
        lda #0
        sta wn_yl,x
        sta wn_hl,x
        sta wn_hh,x
        sta wn_dly,x
        sta wn_life,x
        sta wn_haslife,x
        sta wn_btn,x
        sta wn_close,x
        sta wn_cur,x
        sta wn_sel,x
        sta wn_hud,x
        sta wn_hdr,x
        sta wn_n,x
        lda #41
        sta wn_w,x
        lda #$ff
        sta wn_head,x
        ldy nwin
        txa
        sta win_list,y
        inc nwin
        rts
; Zeroed by clear_ram. Reserve $1e40..$1e5f above the text keys.
        .if tc_end > $1e40
        .error "windows scratch overlaps text keys"
        .endif
wn_nx   = $1e40
wn_ny   = wn_nx+1

; delete window X
win_delete
        stx wd_x
        lda #0
        sta wn_on,x
        ldy #0
wd_f    cpy nwin
        bcs wd_r
        lda win_list,y
        cmp wd_x
        beq wd_sh
        iny
        bne wd_f
wd_sh   iny
        cpy nwin
        bcs wd_e
        lda win_list,y
        sta win_list-1,y
        jmp wd_sh
wd_e    dec nwin
wd_r    ldx wd_x
        rts
wd_x    = wn_ny+1

; add the line at (sp) to window w_i
win_line
        ldx w_i
        lda wn_n,x
        cmp #WL
        bcs wli_r
        clc
        adc wl_base,x
        tay
        lda sp
        sta wn_lo,y
        lda sp+1
        sta wn_hi,y
        inc wn_n,x
wli_r   rts

; copy the builder string into buffer A (0/1) of w_i and add it as a line
win_linebuf
        pha
        jsr memo_flush
        pla
        sta tmp
        lda w_i
        asl
        ora tmp
        tay
        lda wb_lo,y
        sta ptr2
        sta wlb_p
        lda wb_hi,y
        sta ptr2+1
        sta wlb_p+1
        jsr sb_copy
        mwa wlb_p sp
        jmp win_line
wlb_p   = wd_x+1

; win_finish(A = width or 0): height and width from the lines
win_finish
        ldx w_i
        sta wfi_w
        lda wn_n,x
        asl
        asl
        asl
        sec
        sbc wn_n,x
        clc
        adc #5
        sta wn_hh,x
        lda wfi_w
        beq wfi_m
        sta wn_w,x
        rts
wfi_m    lda #0
        sta wfi_i
wfi_l    ldx w_i
        lda wfi_i
        cmp wn_n,x
        bcs wfi_d
        clc
        adc wl_base,x
        tay
        lda wn_lo,y
        sta sp
        lda wn_hi,y
        sta sp+1
        jsr tlen
        clc
        adc #7
        bcs wfi_big
        ldx w_i
        cmp wn_w,x
        bcc wfi_n
        sta wn_w,x
        jmp wfi_n
wfi_big  ldx w_i
        lda #255
        sta wn_w,x
wfi_n    inc wfi_i
        jmp wfi_l
wfi_d    rts
wfi_w   = wlb_p+2
wfi_i   = wfi_w+1

; show_alert with the builder string: A = header sprite (0/1/3/5), X = life
show_alert_sb
        sta sa_hdr
        stx sa_life
        lda #0
        ldx #24
        jsr win_new
        lda #0
        jsr win_linebuf
sa_fin  lda #0
        jsr win_finish
        ldx w_i
        ; x = 63 - w/2 (floored)
        lda wn_w,x
        clc
        adc #1
        lsr
        sta tmp
        lda #63
        sec
        sbc tmp
        sta wn_x,x
        lda sa_hdr
        sta wn_hdr,x
        lda sa_life
        sta wn_life,x
        lda #1
        sta wn_haslife,x
        rts
sa_hdr  = wfi_i+1
sa_life = sa_hdr+1

; show_alert with the string at (sp)
show_alert_str
        pha
        txa
        pha
        jsr sb_clear
        jsr sb_str
        pla
        tax
        pla
        jmp show_alert_sb

; make w_i modal; A = on_close (0 none, 1 death, 2 victory)
add_modal
        ldx w_i
        sta wn_close,x
        lda #1
        sta wn_btn,x
        stx modal_top
        ldy nmodal
        txa
        sta modal_stack,y
        inc nmodal
        rts

close_modal_top
        ldx modal_top
        bmi cm_r
        ldy wn_head,x
        bmi cm_1
        lda #1
        sta wn_life,y
        sta wn_haslife,y
cm_1    lda #1
        sta wn_life,x
        sta wn_haslife,x
        ; del(modal_stack, modal_top)
        ldy #0
cm_f    cpy nmodal
        bcs cm_top
        txa
        cmp modal_stack,y
        beq cm_sh
        iny
        bne cm_f
cm_sh   iny
        cpy nmodal
        bcs cm_e
        lda modal_stack,y
        sta modal_stack-1,y
        jmp cm_sh
cm_e    dec nmodal
cm_top  lda #$ff
        ldy nmodal
        beq cm_set
        lda modal_stack-1,y
cm_set  sta modal_top
cm_r    rts

; the window about monster look_e (src/look.asm)
look_show
        ldy e_id,x
        sty look_k
        lda #4
        ldx #LOOK_TOP
        jsr win_new
        ldy look_k
        lda m_abil,y
        sta look_ab
        lda m_abil2,y
        sta look_ab+1
        lda m_abil3,y
        sta look_ab+2
        lda mname_lo,y
        sta sp
        lda mname_hi,y
        sta sp+1
        jsr win_line
        lda cart_on             ; the picture stands on the box
        beq lsh_1
        lda look_k
        jsr pic_load
        lda #24
        jsr pic_on
lsh_1   jsr sb_clear
        mwa #s_look_hp sp
        jsr sb_str
        ldx look_e
        lda e_hp,x
        jsr sb_num
        lda #G_SLASH
        jsr sb_glyph
        ldx look_e
        lda e_hpmax,x
        jsr sb_num
        mwa #s_look_atk sp
        jsr sb_str
        ldx look_e
        lda e_atk,x
        jsr sb_num
        lda #0
        sta look_n
        sta look_k
        jsr win_linebuf
lsh_a   lsr look_ab+2
        ror look_ab+1
        ror look_ab
        bcc lsh_n
        jsr look_row
lsh_n   inc look_k
        lda look_k
        cmp #ABILITIES
        bne lsh_a
        lda look_n
        bne lsh_2
        jsr look_row            ; row ABILITIES: it has none
lsh_2   lda #0
        jsr win_finish
        lda #0
        jsr add_modal
        ldx w_i
        ldy pl                  ; a monster below the hero: the window stays above
        lda e_ty,y
        ldy look_e
        cmp e_ty,y
        bcc lsh_3
        lda #LOOK_END
        sbc wn_hh,x
        sta wn_yh,x
lsh_3   ldy look_e              ; and one to the left of the hero: on the right
        lda e_tx,y
        ldy pl
        cmp e_tx,y
        lda #7
        bcs lsh_4
        lda #125
        sbc wn_w,x              ; (C = 0)
        sta wn_x,x
        lda #124-37
lsh_4   sta look_px
        lda #0                  ; (no room for the closing hint)
        sta wn_btn,x
        inx
        stx look_w
        lda #36
        jmp sfx

; text row look_k of VRAM $34c00 is a new line of the window
look_row
        lda look_n
        cmp #10
        bcs lr_r
        inc look_n
        jsr page_line           ; sp -> its place in the inventory text RAM
        lda #$34
        jsr set_bank
        lda look_k
        lsr
        lsr
        lsr
        clc
        adc #>(MEMW+$c00)
        sta ptr+1
        lda look_k
        asl
        asl
        asl
        asl
        asl
        sta ptr
        ldy #31
lr_l    lda (ptr),y
        sta (sp),y
        dey
        bpl lr_l
        jsr fl_bank
        jmp win_line
lr_r    rts

; ---------------------------------------------------------- update
; C=1 when no modal window is open
update_windows
        ldx modal_top
        bpl uw_m
        sec
        rts
uw_m    lda look_w
        beq uw_nl
        lda next_btn            ; the monster window: SPACE = the next one
        jmi uw_end
        cmp #6
        beq uw_lk
        lda #35                 ; anything else closes it
        jsr sfx
        jsr look_shut
        jmp uw_end
uw_lk   jsr look_next
        jmp uw_end
uw_nl   lda next_btn            ; in the other windows SPACE is one more fire button
        cmp #6
        bne uw_nf
        dec next_btn
uw_nf   ; one-button play: in a menu, left = close; elsewhere fire = close
        lda next_btn
        ldy wn_cur,x
        beq uw_nc
        cmp #0
        bne uw_go
        lda #4
        sta next_btn
        jmp uw_go
uw_nc   cmp #5
        bne uw_go
        lda #4
        sta next_btn
uw_go   lda wn_cur,x
        beq uw_close
        lda next_btn
        cmp #2
        bne uw_dn
        dec wn_cur,x
        jmp uw_mv
uw_dn   cmp #3
        bne uw_sel
        inc wn_cur,x
uw_mv   lda #<$4000
        sta s_time
        lda #>$4000
        sta s_time+1
        lda #34
        jsr sfx
        jmp uw_clamp
uw_sel  cmp #5
        bne uw_clamp
        lda wn_sel,x
        cmp #1
        bne uw_s2
        jsr on_inv_select
        jmp uw_clamp
uw_s2   cmp #3
        bne uw_s3
        ldx #OV_PICK
        jsr ovl
        jmp uw_clamp
uw_s3   cmp #2
        bne uw_clamp
        jsr on_item_select
uw_clamp
        ldx modal_top
        bmi uw_close
        lda wn_cur,x
        beq uw_close
        cmp #$80
        bcc uw_c1
        lda #1              ; went below 1
uw_c1   cmp wn_n,x
        bcc uw_c2
        lda wn_n,x
uw_c2   cmp #1
        bcs uw_c3
        lda #1
uw_c3   sta wn_cur,x
uw_close
        lda next_btn
        cmp #4
        bne uw_end
        ldx modal_top
        bmi uw_end
        lda #35
        jsr sfx
        ldx modal_top
        lda intro_active
        beq uw_normal
        jsr intro_advance
        bcs uw_end
        ldx modal_top
uw_normal
        lda wn_close,x
        beq uw_cl
        jsr on_close
uw_cl   jsr close_modal_top
uw_end  lda #$ff
        sta next_btn
        lda modal_top
        asl                 ; C=1 when $ff (none)
        rts

; on_close of the death (1) and victory (2) boxes
on_close
        clc
        adc #8                  ; the picture
        pha
        jsr fadeout
        pla
        jsr ending
        lda #0
        sta pl_win
        lda #$fe
        jsr music
        lda #215                ; the level stays black until the title
        sta fade_p
        jmp swap_title

; ---------------------------------------------------------- draw
hdr_spr dta 0,151,0,167,0,183
hdr_w   dta 0,4,0,5,0,3

; picture A (talk_face, 24 the thing) in a frame of 34x34 at a0, a2
pic_box pha
        jsr pb_zero
        sta a1
        sta a3
        lda #33
        sta a4
        sta a5
        lda #9
        sta a6
        jsr rect_draw
        jsr pb_zero             ; (rect_draw leaves its own values)
        ldx a0
        inx
        stx bx
        ldx a2
        inx
        stx by
        lda #32
        sta bw
        sta bh
        pla
        pha
        asl
        asl
        asl
        asl
        asl
        sta bsrc
        pla
        lsr
        lsr
        lsr
        tax
        lda pic_hi,x
        sta bsrc+1
        lda pic_step,x
        sta bssy
        lda pic_bk,x
        sta bsrc+2
        lda #1
        sta bssx
        lda #$ff
        sta band
        jmp blit_fb
pb_zero lda #0
        sta bx+1
        sta by+1
        sta bw+1
        sta bh+1
        sta bxor
        sta bmode
        rts
pic_hi  dta $e0,$c0,$b0,$cc     ; $2e000, $2c000, $2b000, $0cc00
pic_step dta 8,8,7,5            ; 256, 128 or 32 bytes per row
pic_bk  dta 2,2,2,0

draw_windows
        lda #0
        sta dw_i
dw_loop lda dw_i
        cmp nwin
        bcc dw_1
        rts
dw_1    tay
        ldx win_list,y
        stx w_i
        lda wn_hud,x
        beq dw_2
        jsr hud_cached
        jmp dw_3
dw_2    jsr draw_window
dw_3
        ldy dw_i
        ldx w_i
        lda win_list,y
        cmp w_i
        bne dw_loop         ; deleted: the next one moved here
        inc dw_i
        jmp dw_loop
dw_i    = sa_life+1

draw_window
        lda wn_dly,x
        beq dwn_go
        dec wn_dly,x
        rts
dwn_go  ; wx, wy (16 bit), ww, wh
        lda wn_x,x
        sta wx
        and #$80
        beq dwn_1
        lda #$ff
dwn_1   sta wx+1
        lda wn_yh,x
        sta wy
        and #$80
        beq dwn_2
        lda #$ff
dwn_2   sta wy+1
        lda wn_w,x
        sta ww
        ; bottom row = flr(y + h) - 1, so the height is that - wy + 1
        lda wn_yl,x
        clc
        adc wn_hl,x
        lda wn_yh,x
        adc wn_hh,x
        sec
        sbc wn_yh,x
        sta wh                  ; flr(y+h) - flr(y)
        ; banner of the death / victory box
        lda wn_close,x
        beq dwn_3
        lda #5
        sta spr_tw
        lda #1
        sta spr_th
        lda #0
        sta spr_flip
        sta spr_var
        lda #41             ; right of the picture
        jsr wx_plus
        lda wy
        sec
        sbc #10
        sta by
        lda wy+1
        sbc #0
        sta by+1
        lda #144
        ldy pl_win
        beq dwn_b
        lda #160
dwn_b   jsr spr_draw
dwn_3   ; rectfill(wx,wy,wx+ww-1,wy+wh-1,1)
        lda #0
        jsr wx_plus
        jsr wy_copy
        lda ww
        sta bw
        lda wh
        beq dwn_4
        sta bh
        lda #1
        jsr fill_draw
dwn_4   ; rect(wx,wy+1,wx+ww-1,wy+wh-1,2)
        lda wx
        sta a0
        lda wx+1
        sta a1
        lda wy
        clc
        adc #1
        sta a2
        lda wy+1
        adc #0
        sta a3
        ldx ww
        dex
        stx a4
        lda wh
        sec
        sbc #2
        bcc dwn_5
        sta a5
        lda #2
        sta a6
        jsr rect_draw
dwn_5   ; rect(wx,wy,wx+ww-1,wy+wh-2,9)
        lda wx
        sta a0
        lda wx+1
        sta a1
        lda wy
        sta a2
        lda wy+1
        sta a3
        ldx ww
        dex
        stx a4
        lda wh
        sec
        sbc #2
        bcc dwn_6
        sta a5
        lda #9
        sta a6
        jsr rect_draw
dwn_6   ; corner
        lda #0
        jsr wx_plus
        jsr wy_copy
        lda #118
        jsr spr1
        ; lines
        ldx w_i
        lda wy
        clc
        adc #3
        sta twy
        lda wy+1
        adc #0
        sta twy+1
        lda #0
        sta cxw
        lda wn_cur,x
        beq dwn_7
        lda #4
        sta cxw
        lda wx
        clc
        adc #8
        sta wx
        bcc dwn_7
        inc wx+1
dwn_7   lda #0
        sta dl_i
dwn_line
        ldx w_i
        lda dl_i
        cmp wn_n,x
        bcc dwn_l1
        jmp dwn_lines_done
dwn_l1  clc
        adc wl_base,x
        tay
        lda wn_lo,y
        sta dl_p
        lda wn_hi,y
        sta dl_p+1
        lda #7
        sta txt_c1
        ldy dl_i
        iny
        tya
        cmp wn_cur,x
        bne dwn_l2
        lda #10
        sta txt_c1
        ; cursor arrow at wx-5, twy
        lda #$fb
        jsr wx_plus
        lda twy
        sta by
        lda twy+1
        sta by+1
        lda #119
        jsr spr1
dwn_l2  ; www = ww-4-cx*3
        lda cxw
        asl
        adc cxw
        sta tmp+1
        lda ww
        sec
        sbc #4
        sec
        sbc tmp+1
        sta www
        lda #0
        sta sxw
        sta sxw+1
        ; scrolling of a long selected line of the top modal
        ldx w_i
        cpx modal_top
        bne dwn_l3
        lda txt_c1
        cmp #10
        bne dwn_l3
        mwa dl_p sp
        jsr tlen
        sta tmp+2
        cmp www
        beq dwn_l3
        bcc dwn_l3
        jsr scroll_x
dwn_l3  ; clip(wx+cx, wy+3, ww-4-cx*3, wh-6)
        lda wx
        clc
        adc cxw
        sta tmp
        lda wx+1
        adc #0
        sta tmp+1
        lda www
        sta tmp+2
        lda wy
        clc
        adc #3
        sta tmp+3
        lda wy+1
        adc #0
        sta tmp+4
        lda wh
        sec
        sbc #6
        bcs dwn_c
        lda #0
dwn_c   sta tmp+5
        jsr set_clip
        ; pr(line, 4+wx+sx, twy, c, 2)
        lda wx
        clc
        adc #4
        sta bx
        lda wx+1
        adc #0
        sta bx+1
        lda bx
        clc
        adc sxw
        sta bx
        lda bx+1
        adc sxw+1
        sta bx+1
        lda twy
        sta by
        lda twy+1
        sta by+1
        lda #2
        sta txt_c2
        mwa dl_p sp
        jsr text_draw
        jsr clip_reset
        lda twy
        clc
        adc #7
        sta twy
        bcc dwn_l4
        inc twy+1
dwn_l4  inc dl_i
        jmp dwn_line
dwn_lines_done
        ; header sprite (created / identified / found)
        ldx w_i
        ldy wn_hdr,x
        beq dwn_8
        lda hdr_w,y
        sta spr_tw
        lda #1
        sta spr_th
        lda #0
        sta spr_flip
        sta spr_var
        lda #3
        jsr wx_plus
        lda wy
        sec
        sbc #1
        sta by
        lda wy+1
        sbc #0
        sta by+1
        lda hdr_spr,y
        jsr spr_draw
dwn_8   ldx w_i
        lda wn_hud,x
        beq dwn_9
        jsr draw_hud
dwn_9   ldx w_i
        cpx itp_w
        bne dwn_9t
        jsr item_box            ; the picture of a thing
        ldx w_i
dwn_9t  cpx talk_w
        bne dwn_9b
        lda wn_haslife,x
        bne dwn_9b
        lda wn_x,x              ; the portrait stands on the box
        clc
        adc #3
        ldy look_w
        beq dwn_9u
        lda look_px
dwn_9u  sta a0
        lda wn_yh,x
        sec
        sbc #33
        sta a2
        lda talk_face
        jsr pic_box
dwn_9b  ; life countdown / shrink, or the close hint
        ldx w_i
        lda wn_haslife,x
        beq dwn_btn
        lda wn_cur,x
        beq dwn_10
        lda #$ff
        sta wn_cur,x
dwn_10  dec wn_life,x
        lda wn_life,x
        jpl dwn_r
        ; diff = h/4: y += diff/2, h -= diff
        lda wn_hh,x
        sta tmp+1
        lda wn_hl,x
        lsr tmp+1
        ror
        lsr tmp+1
        ror
        sta tmp             ; diff (8.8) = tmp+1:tmp
        lda wn_hl,x
        sec
        sbc tmp
        sta wn_hl,x
        lda wn_hh,x
        sbc tmp+1
        sta wn_hh,x
        lsr tmp+1
        ror tmp
        lda wn_yl,x
        clc
        adc tmp
        sta wn_yl,x
        lda wn_yh,x
        adc tmp+1
        sta wn_yh,x
        lda wn_hh,x
        cmp #8
        bcs dwn_r
        jmp win_delete
dwn_btn lda wn_btn,x
        beq dwn_r
        ; pr("^close (c)", wx+ww-32-cx*2, wy+wh+1, 12, 5)
        lda cxw
        asl
        sta tmp
        lda ww
        sec
        sbc #32
        sec
        sbc tmp
        jsr wx_plus_s
        lda wy
        clc
        adc wh
        sta by
        lda wy+1
        adc #0
        sta by+1
        inc by
        bne dwn_b2
        inc by+1
dwn_b2  lda #12
        sta txt_c1
        lda #5
        sta txt_c2
        mwa #s_close sp
        jsr text_draw
dwn_r   rts
wx      = dw_i+1
wy      = wx+2
ww      = wy+2
wh      = ww+1
twy     = wh+1
cxw     = twy+2
www     = cxw+1
sxw     = www+1
dl_i    = sxw+2
dl_p    = dl_i+1

; bx = wx + A (A unsigned 0..255, or $fb.. negative via wx_plus_s)
wx_plus cmp #$f0
        bcs wx_plus_s
        clc
        adc wx
        sta bx
        lda wx+1
        adc #0
        sta bx+1
        rts
; bx = wx + A (A signed)
wx_plus_s
        sta tmp
        clc
        adc wx
        sta bx
        lda tmp
        and #$80
        beq wps_1
        lda #$ff
wps_1   adc wx+1
        sta bx+1
        rts
wy_copy lda wy
        sta by
        lda wy+1
        sta by+1
        rts

; clip(tmp:tmp+1 = x, tmp+2 = w, tmp+3:tmp+4 = y, tmp+5 = h), clamped to the screen
set_clip
        ; x0
        lda tmp+1
        bmi scl_x0n
        bne scl_x0b
        lda tmp
        cmp #128
        bcs scl_x0b
        sta cx0
        jmp scl_x1
scl_x0b lda #128
        sta cx0
        jmp scl_x1
scl_x0n lda #0
        sta cx0
scl_x1  ; x1 = x + w
        lda tmp
        clc
        adc tmp+2
        sta tmp+6
        lda tmp+1
        adc #0
        bmi scl_x1n
        bne scl_x1b
        lda tmp+6
        cmp #129
        bcs scl_x1b
        sta cx1
        jmp scl_y
scl_x1b lda #128
        sta cx1
        jmp scl_y
scl_x1n lda #0
        sta cx1
scl_y   lda tmp+4
        bmi scl_y0n
        bne scl_y0b
        lda tmp+3
        cmp #128
        bcs scl_y0b
        sta cy0
        jmp scl_y1
scl_y0b lda #128
        sta cy0
        jmp scl_y1
scl_y0n lda #0
        sta cy0
scl_y1  lda tmp+3
        clc
        adc tmp+5
        sta tmp+6
        lda tmp+4
        adc #0
        bmi scl_y1n
        bne scl_y1b
        lda tmp+6
        cmp #129
        bcs scl_y1b
        sta cy1
        rts
scl_y1b lda #128
        sta cy1
        rts
scl_y1n lda #0
        sta cy1
        rts

; sx = round(d*sin(s_time)/2) + flr(d/2), d = www - tw (tw in tmp+2)
scroll_x
        lda www
        sec
        sbc tmp+2
        sta sc_d            ; negative
        eor #$ff
        clc
        adc #1
        sta m_a             ; |d|
        ldy s_time+1
        lda sin_lo,y
        sta sc_s
        ldx #0                  ; high byte: $ff for 1..127, 1 where 129.. has low 0
        tya
        beq scx_h
        bmi scx_hp
        dex
        bne scx_h
scx_hp  cmp #129
        bcc scx_h
        lda sc_s
        bne scx_h
        inx
scx_h   stx sc_s+1
        ; |s|
        lda sc_s+1
        sta sc_sg
        bpl scx_1
        lda #0
        sec
        sbc sc_s
        sta sc_s
        lda #0
        sbc sc_s+1
        sta sc_s+1
scx_1   lda sc_s+1
        beq scx_2
        ; |s| = 256: product = |d| << 8
        lda #0
        sta m_r
        lda m_a
        sta m_r+1
        jmp scx_3
scx_2   lda sc_s
        sta m_b
        jsr mul8
scx_3   ; sign: d < 0, so the product is negative when s > 0
        lda sc_sg
        bmi scx_pos
        lda #0
        sec
        sbc m_r
        sta m_r
        lda #0
        sbc m_r+1
        sta m_r+1
scx_pos ; r = (p + 256) >> 9 (arithmetic)
        lda m_r+1
        clc
        adc #1
        cmp #$80
        ror                 ; >> 9 of (p+256): high byte >> 1
        sta sxw
        ; + flr(d/2)
        lda sc_d
        cmp #$80
        ror
        clc
        adc sxw
        sta sxw
        and #$80
        beq scx_4
        lda #$ff
scx_4   sta sxw+1
        ; s_time += 0.008
        lda s_time
        clc
        adc #<524
        sta s_time
        lda s_time+1
        adc #>524
        sta s_time+1
        rts
sc_d    = dl_p+2
sc_s    = sc_d+1
sc_sg   = sc_s+2
        .if sc_sg+1 > $1e60
        .error "windows scratch overflow"
        .endif

; The HUD window is drawn into framebuffer 3 ($34000) when a value
; changes, and copied to the screen (rows 115..126) every frame.
hud_cached
        jsr hud_check
        lda hud_dirty
        beq hc_copy
        lda #0
        sta hud_dirty
        lda back_bank
        pha
        lda #3
        sta back_bank
        ldx w_i
        jsr draw_window
        pla
        sta back_bank
hc_copy lda #0
        sta bx
        sta bx+1
        sta by+1
        sta bw+1
        sta bh+1
        sta bxor
        sta bmode
        lda #115
        sta by
        lda #128
        sta bw
        lda #12
        sta bh
        lda #<(115*128)
        sta bsrc
        lda #>(115*128)+$40
        sta bsrc+1
        lda #3
        sta bsrc+2
        lda #1
        sta bssx
        lda #7
        sta bssy
        lda #$ff
        sta band
        jmp blit_fb
hud_dirty dta 1

; HUD: hp, attack, level and experience.  The texts are rebuilt into
; their own buffers only when a value changes.
hud_check
        ldx pl
        lda e_hp,x
        cmp hud_k
        bne hud_mk
        lda e_hpmax,x
        cmp hud_k+1
        bne hud_mk
        jsr get_dmg
        cmp hud_k+2
        bne hud_mk
        lda pl_lvl
        cmp hud_k+3
        bne hud_mk
        lda pl_xp
        cmp hud_k+4
        bne hud_mk
        lda pl_xp+1
        cmp hud_k+5
        bne hud_mk
        rts
hud_mk  lda #1
        sta hud_dirty
        ldx pl
        lda e_hp,x
        sta hud_k
        lda e_hpmax,x
        sta hud_k+1
        jsr get_dmg
        sta hud_k+2
        lda pl_lvl
        sta hud_k+3
        lda pl_xp
        sta hud_k+4
        lda pl_xp+1
        sta hud_k+5
        jsr memo_flush
        jsr sb_clear
        lda hud_k
        jsr sb_snum
        lda #G_SLASH
        jsr sb_glyph
        lda hud_k+1
        jsr sb_num
        mwa #hud_t1 ptr2
        jsr sb_copy
        jsr sb_clear
        lda hud_k+2
        jsr sb_snum
        mwa #hud_t2 ptr2
        jsr sb_copy
        jsr sb_clear
        lda hud_k+3
        jsr sb_num
        lda #G_SPACE
        jsr sb_glyph
        lda #G_LPAR
        jsr sb_glyph
        lda hud_k+4
        sta m_r
        lda hud_k+5
        sta m_r+1
        jsr sb_num16
        lda #G_SLASH
        jsr sb_glyph
        ldy hud_k+3
        iny
        lda xpreq_lo,y
        sta m_r
        lda xpreq_hi,y
        sta m_r+1
        jsr sb_num16
        lda #G_RPAR
        jsr sb_glyph
        mwa #hud_t3 ptr2
        jmp sb_copy
draw_hud
        lda #$ff
        sta txt_c2
        lda #7
        sta txt_c1
        lda #7
        ldx #118
        ldy #149
        jsr hud_spr1
        mwa #hud_t1 sp
        lda #17
        ldx #118
        jsr pr_at
        lda #2
        sta spr_tw
        lda #44
        ldx #118
        ldy #165
        jsr hud_spr
        mwa #hud_t2 sp
        lda #58
        ldx #118
        jsr pr_at
        lda #2
        sta spr_tw
        lda #74
        ldx #118
        ldy #181
        jsr hud_spr
        mwa #hud_t3 sp
        lda #86
        ldx #118
        jmp pr_at
hud_k   dta $80,0,0,0,0,0
hud_t1  :16 dta $ff
hud_t2  :8 dta $ff
hud_t3  :24 dta $ff
; sprite Y at (A, X), 1x1 / spr_tw x 1
hud_spr1
        pha
        lda #1
        sta spr_tw
        pla
hud_spr sta bx
        stx by
        lda #0
        sta bx+1
        sta by+1
        sta spr_flip
        sta spr_var
        lda #1
        sta spr_th
        tya
        jmp spr_draw
