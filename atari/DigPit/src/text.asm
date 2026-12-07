; Text: outlined glyphs drawn into the text strip in VRAM (V_TEXT, 320 x
; TEXTH): rows 0-23 hold the HUD, rows 24-55 the dialog.  Each picture copies
; the strip over the playfield (mode 1: empty pixels stay transparent).

DLG_Y   = 24                    ; dialog rows in the strip
DLG_H   = 32
COL_BOX = 3                     ; palette index of the dialog box

tx      dta 0                   ; text position in the strip (x 16 bit, y)
tx1     dta 0
ty      dta 0
tx0     dta 0                   ; line start x
tfont   dta 0                   ; 0 small, 1 tall
hud_dirty dta 1
dlg_on  dta 0
gold_tot dta 0                  ; gold boxes in this level
gold_got dta 0                  ;   of them taken

; ---------------------------------------------------------------- strip
; clear strip rows A .. A+X-1
strip_clear
        sta t0
        stx t1
        lda #0
        sta bc_src
        sta bc_src+1
        sta bc_src+2
        sta bc_ssy
        sta bc_ssy+1
        sta bc_ssx
        sta bc_and
        sta bc_xor
        sta bc_zoom
        sta bc_pat
        sta bc_ctl
        ldx t0
        clc
        lda #<V_TEXT
        adc mul320_0,x
        sta bc_dst
        lda #>V_TEXT
        adc mul320_1,x
        sta bc_dst+1
        lda #^V_TEXT
        adc mul320_2,x
        sta bc_dst+2
        lda #<PFW
        sta bc_dsy
        lda #>PFW
        sta bc_dsy+1
        lda #1
        sta bc_dsx
        lda #<(PFW-1)
        sta bc_w
        lda #>(PFW-1)
        sta bc_w+1
        ldx t1
        dex
        stx bc_h
        jmp blit_add

; draw image img at strip position (tx, ty) + its offsets
img_strip
        jsr img_load
        lda ia0
        sta bc_src
        lda ia1
        sta bc_src+1
        lda ia2
        sta bc_src+2
        lda #1
        sta bc_ssx
        ; row ty + dy (dy may be -1 for glyph outlines)
        clc
        lda ty
        adc idy
        tax
        clc
        lda #<V_TEXT
        adc mul320_0,x
        sta bc_dst
        lda #>V_TEXT
        adc mul320_1,x
        sta bc_dst+1
        lda #^V_TEXT
        adc mul320_2,x
        sta bc_dst+2
        ; column tx + dx (signed dx)
        lda idx
        sta t0
        lda #0
        bit idx
        bpl img_strip_1
        lda #$ff
img_strip_1
        sta t1
        clc
        lda tx
        adc t0
        sta t0
        lda tx1
        adc t1
        sta t1
        clc
        lda bc_dst
        adc t0
        sta bc_dst
        lda bc_dst+1
        adc t1
        sta bc_dst+1
        bcc img_strip_2
        inc bc_dst+2
img_strip_2
        lda #<PFW
        sta bc_dsy
        lda #>PFW
        sta bc_dsy+1
        lda iw
        sta bc_w
        lda #0
        sta bc_w+1
        lda ih
        sta bc_h
        jmp img_passes

; ---------------------------------------------------------------- strings
; draw the string at (tp) from (tx, ty); \n starts a new line
text_draw
        lda tx
        sta tx0
text_draw_l
        ldy #0
        lda (tp),y
        beq text_draw_x
        inc tp
        bne text_draw_1
        inc tp+1
text_draw_1
        cmp #10
        bne text_draw_c
        lda tx0
        sta tx
        lda #0
        sta tx1
        clc
        lda ty
        adc #10
        sta ty
        jmp text_draw_l
text_draw_c
        sec
        sbc #32
        sta t2
        ldx tfont
        clc
        adc font_first,x
        sta img0
        lda font_firsth,x
        adc #0
        sta img1
        jsr img_strip
        ldx t2
        lda f_small_adv,x
        sec                     ; + 1 for the outline
        adc tx
        sta tx
        bcc text_draw_l
        inc tx1
        jmp text_draw_l
text_draw_x
        rts
font_first  dta <F_SMALL
font_firsth dta >F_SMALL

; string A -> tp
str_ptr
        tax
        clc
        lda #<str_data
        adc str_lo,x
        sta tp
        lda #>str_data
        adc str_hi,x
        sta tp+1
        rts

; width of the first line of (tp) -> t4/t5 (tp kept)
text_width
        lda #0
        sta t4
        sta t5
        ldy #0
text_width_l
        lda (tp),y
        beq text_width_x
        cmp #10
        beq text_width_x
        sec
        sbc #32
        tax
        lda f_small_adv,x
        sec
        adc t4
        sta t4
        bcc text_width_n
        inc t5
text_width_n
        iny
        bne text_width_l
text_width_x
        rts

; tx = (320 - width) / 2 for the string at tp
text_center
        jsr text_width
        sec
        lda #<PFW
        sbc t4
        sta t4
        lda #>PFW
        sbc t5
        lsr
        ror t4
        sta tx1
        lda t4
        sta tx
        rts

; decimal A -> numbuf (no leading zeros), tp -> numbuf
numbuf  :4 dta 0
num_str
        ldx #0
        ldy #0
num_str_100
        cmp #100
        bcc num_str_h
        sbc #100
        iny
        bne num_str_100
num_str_h
        cpy #0
        beq num_str_10s
        pha
        tya
        ora #'0'
        sta numbuf,x
        inx
        pla
num_str_10s
        ldy #0
num_str_10
        cmp #10
        bcc num_str_t
        sbc #10
        iny
        bne num_str_10
num_str_t
        cpx #0
        bne num_str_t1
        cpy #0
        beq num_str_1
num_str_t1
        pha
        tya
        ora #'0'
        sta numbuf,x
        inx
        pla
num_str_1
        ora #'0'
        sta numbuf,x
        inx
        lda #0
        sta numbuf,x
        lda #<numbuf
        sta tp
        lda #>numbuf
        sta tp+1
        rts

; ---------------------------------------------------------------- HUD
; energy, weapon (+ shells), gold taken / in the level
hud_draw
        lda #0
        sta hud_dirty
        sta tfont
        lda #0
        ldx #24
        jsr strip_clear
        ; energy: frame = energy (0..3)
        lda henergy             ; frame 0 full .. 3 empty
        cmp #4
        bcc hud_draw_e
        lda #3
hud_draw_e
        eor #3
        clc
        adc anim_lo+A_HUD_ENERGY
        sta img0
        lda anim_hi+A_HUD_ENERGY
        adc #0
        sta img1
        lda #6+12
        sta tx
        lda #0
        sta tx1
        lda #24
        sta ty
        jsr img_strip_anchor
        ; weapon
        lda hpistol
        ora hshells
        beq hud_draw_g
        ldx #A_HUD_PISTOL
        lda hweapon
        beq hud_draw_w
        ldx #A_HUD_SHOTGUN
hud_draw_w
        lda anim_lo,x
        sta img0
        lda anim_hi,x
        sta img1
        lda #46+16
        sta tx
        lda #0
        sta tx1
        lda #24
        sta ty
        jsr img_strip_anchor
        lda hweapon
        beq hud_draw_g
        lda hshells
        jsr num_str
        lda #88
        sta tx
        lda #0
        sta tx1
        lda #8
        sta ty
        jsr text_draw
hud_draw_g
        lda htorch
        beq hud_draw_g2
        lda anim_lo+A_HUD_TORCH
        sta img0
        lda anim_hi+A_HUD_TORCH
        sta img1
        lda #120
        sta tx
        lda #0
        sta tx1
        lda #24
        sta ty
        jsr img_strip_anchor
hud_draw_g2
        ; gold: icon and "got/total"
        lda gold_tot
        beq hud_draw_x
        lda anim_lo+A_GOLDBOX
        sta img0
        lda anim_hi+A_GOLDBOX
        sta img1
        lda #<(PFW-70)
        sta tx
        lda #>(PFW-70)
        sta tx1
        lda #24
        sta ty
        jsr img_strip_anchor
        lda gold_got
        jsr num_str
        lda #<(PFW-54)
        sta tx
        lda #>(PFW-54)
        sta tx1
        lda #8
        sta ty
        jsr text_draw
        lda #'/'
        sta numbuf
        lda #0
        sta numbuf+1
        lda #<numbuf
        sta tp
        lda #>numbuf
        sta tp+1
        jsr text_draw
        lda gold_tot
        jsr num_str
        jsr text_draw
hud_draw_x
        rts

; sprite-style image (anchor = bottom centre) at strip (tx, ty)
img_strip_anchor
        jmp img_strip           ; (offsets are relative to the anchor)

; ---------------------------------------------------------------- dialog
; show string A in the dialog box (drawn with the next picture)
dlg_str dta 0
dlg_dirty dta 0
dialog_show
        sta dlg_str
        lda #1
        sta dlg_dirty
        sta dlg_on
        rts

dialog_render
        lda #0
        sta dlg_dirty
        lda #DLG_Y
        ldx #DLG_H
        jsr strip_clear
        lda dlg_str
        jsr str_ptr
        lda #0
        sta tfont
        lda #16
        sta tx
        lda #0
        sta tx1
        lda #DLG_Y+3
        sta ty
        jmp text_draw

dialog_hide
        lda #0
        sta dlg_on
        rts

; ---------------------------------------------------------------- picture
; HUD and dialog over the playfield of the back framebuffer
draw_overlay
        lda dlg_dirty
        beq draw_overlay_d
        jsr dialog_render
draw_overlay_d
        lda #0                  ; HUD rows 0-23 -> screen rows 2..
        sta t3
        lda #24
        sta t6
        lda #2
        jsr strip_to_screen
        lda dlg_on
        beq draw_overlay_x
        ; box
        lda #PFH-DLG_H-8
        sta t3
        jsr dlg_box
        lda #DLG_Y
        sta t3
        lda #DLG_H
        sta t6
        lda #PFH-DLG_H-6
        jsr strip_to_screen
draw_overlay_x
        rts

; copy strip rows t3..t3+t6-1 to screen row A (mode 1)
strip_to_screen
        tax
        ldy back
        clc
        lda mul320_0,x
        adc fb_lo,y
        sta bc_dst
        lda mul320_1,x
        adc fb_mi,y
        sta bc_dst+1
        lda mul320_2,x
        adc fb_hi,y
        sta bc_dst+2
        ldx t3
        clc
        lda #<V_TEXT
        adc mul320_0,x
        sta bc_src
        lda #>V_TEXT
        adc mul320_1,x
        sta bc_src+1
        lda #^V_TEXT
        adc mul320_2,x
        sta bc_src+2
        lda #<PFW
        sta bc_ssy
        sta bc_dsy
        lda #>PFW
        sta bc_ssy+1
        sta bc_dsy+1
        lda #1
        sta bc_ssx
        sta bc_dsx
        sta bc_ctl
        lda #<(PFW-1)
        sta bc_w
        lda #>(PFW-1)
        sta bc_w+1
        ldx t6
        dex
        stx bc_h
        lda #$ff
        sta bc_and
        lda #0
        sta bc_xor
        sta bc_zoom
        sta bc_pat
        jmp blit_add

; dialog box at screen row t3: 304 x (DLG_H+4), colour COL_BOX
dlg_box
        ldx t3
        ldy back
        clc
        lda mul320_0,x
        adc fb_lo,y
        sta bc_dst
        lda mul320_1,x
        adc fb_mi,y
        sta bc_dst+1
        lda mul320_2,x
        adc fb_hi,y
        sta bc_dst+2
        clc
        lda bc_dst
        adc #8
        sta bc_dst
        bcc dlg_box_1
        inc bc_dst+1
        bne dlg_box_1
        inc bc_dst+2
dlg_box_1
        lda #0
        sta bc_src
        sta bc_src+1
        sta bc_src+2
        sta bc_ssy
        sta bc_ssy+1
        sta bc_ssx
        sta bc_and
        sta bc_zoom
        sta bc_pat
        sta bc_ctl
        lda #COL_BOX
        sta bc_xor
        lda #<PFW
        sta bc_dsy
        lda #>PFW
        sta bc_dsy+1
        lda #1
        sta bc_dsx
        lda #<(PFW-17)
        sta bc_w
        lda #>(PFW-17)
        sta bc_w+1
        lda #DLG_H+3
        sta bc_h
        jsr blit_add
        lda #0
        sta bc_xor
        rts
