; Title screen: the menu picture of the original, its logo and a few lines.

title_screen
        ldy #PAL_TITLE
        lda pal_lo,y
        sta va0
        lda pal_mi,y
        sta va1
        lda pal_hi,y
        sta va2
        jsr load_pal
        lda #0
        sta back
        jsr blit_begin
        ; picture halves and logo (anchors at their top left)
        lda #<I_TITLE0
        ldx #>I_TITLE0
        ldy #0
        jsr title_img
        lda #<I_TITLE1
        ldx #>I_TITLE1
        ldy #0
        jsr title_img_r
        lda #<I_LOGO
        ldx #>I_LOGO
        ldy #8
        jsr title_img
        ; lines of text in the strip, copied to the bottom of the screen
        lda #DLG_Y
        ldx #DLG_H
        jsr strip_clear
        lda #S_PRESS
        ldy #DLG_Y+2
        jsr title_line
        lda #S_CREDIT
        ldy #DLG_Y+12
        jsr title_line
        lda #S_ORIG
        ldy #DLG_Y+22
        jsr title_line
        lda #PFH-DLG_H-4
        sta t3
        jsr dlg_box
        lda #DLG_Y
        sta t3
        lda #DLG_H
        sta t6
        lda #PFH-DLG_H-2
        jsr strip_to_screen
        jsr blit_run
        jsr blit_wait
        lda #XDL_FB0
        jsr show_xdl
        jsr vbxe_on
        ; fire (released first)
title_screen_r
        jsr trig_now
        beq title_screen_r
title_screen_w
        jsr wait_frame
        jsr trig_now
        bne title_screen_w
        lda #1
        sta fire
        rts

; image A/X at (Y, Y) from the top left
title_img
        sta img0
        stx img1
        sty sx0
        sty sy0
        lda #0
        sta sx1
        sta sy1
        sta flip
        jmp img_screen
; the right half: at (160, Y)
title_img_r
        sta img0
        stx img1
        sty sy0
        lda #160
        sta sx0
        lda #0
        sta sx1
        sta sy1
        sta flip
        jmp img_screen

; string A centred at strip row Y
title_line
        sty ty
        jsr str_ptr
        jsr text_center
        jmp text_draw

; fire button (0 = pressed), or the test hook's
trig_now
        lda dbg_on
        beq trig_now_hw
        lda dbg_trig
        rts
trig_now_hw
        lda TRIG0
        rts
