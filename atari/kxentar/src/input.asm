; Input: joystick 1 and the keyboard as the original's key codes
; (kx.exe table DS:0E92): up 1, down 2, left 4, right 8, Enter 10,
; Space / Insert 20, Esc / Delete 60.
;   joystick: directions, fire = Enter
;   keyboard: Return, Space, Esc, arrows (- = + *, with or without Ctrl)

; current code -> A (0: nothing pressed)
key_code
        lda dbg_key             ; (tests: a key code poked in from the debugger)
        beq kc_j
        rts
kc_j    lda PORTA
        eor #$0f
        and #$0f
        sta kc_t
        lda TRIG0
        bne kc_k
        lda #$10
        ora kc_t
        sta kc_t
kc_k    lda SKSTAT
        and #4
        bne kc_x
        lda KBCODE
        and #$3f
        ldx #kc_n-1
kc_l    cmp kc_keys,x
        beq kc_hit
        dex
        bpl kc_l
        bmi kc_x
kc_hit  lda kc_vals,x
        ora kc_t
        sta kc_t
kc_x    lda kc_t
        rts
kc_keys dta $0c,$21,$1c,$0e,$0f,$06,$07
kc_vals dta $10,$20,$60,$01,$02,$04,$08
kc_n    = 7
kc_t    dta 0
dbg_key dta 0

; a new press -> A (0: none or still held)
key_new jsr key_code
        cmp kn_last
        sta kn_last
        beq kn_0
        cmp #0
        rts
kn_0    lda #0
        rts
kn_last dta 0

; ------------------------------------------------------------ hosts
h_66    jsr key_code            ; key code (no wait)
        sta hret
        rts
h_68    jmp wait_frame          ; idle: one frame
h_6d                            ; wait until nothing is pressed
h6d_l   jsr wait_frame
        jsr key_code
        bne h6d_l
        sta kn_last
        rts
h_6e    jsr h_6d                ; wait for a key
h6e_l   jsr wait_frame
        jsr key_code
        beq h6e_l
        sta hret
        sta kn_last
        rts
h_6f    jsr key_code
        sta hret
        rts

; ------------------------------------------------------------ menus
; 6a(table, flags, enabled mask, mask2, first) - kx.exe 0x2594.  Items are
; (x, y, w, h) words, x = -1 ends; the highlighted item is G+132A.  flags:
;   1 left / right move   2 up / down move   4 Space / Esc return
;   8 Space selects        10 other keys return   20 may select nothing
;   40 one look, no wait   80 return when the item changes
;   100 no first highlight
; first = -2: the first enabled item.  Result: the key that ended it.
h_6a    lda ha
        sta G_BASE+$13da
        lda ha+1
        sta G_BASE+$13db
        lda ha+2
        sta mn_flg
        sta G_BASE+$13e0
        lda ha+3
        sta G_BASE+$13e1
        lda ha+4
        sta G_BASE+$13de
        and ha+6
        sta G_BASE+$13dc
        lda ha+5
        sta G_BASE+$13df
        and ha+7
        sta G_BASE+$13dd
        lda mn_flg
        and #$40
        bne mn_set
        lda #$ff
        sta G_BASE+$132a
        sta G_BASE+$132b
        lda ha+9                ; first = -2: the first enabled item
        cmp #$ff
        bne mn_f1
        lda ha+8
        cmp #$fe
        bne mn_f1
        ldx #0
mn_fb   stx ha+8
        txa
        jsr mn_ok
        bcs mn_f1
        ldx ha+8
        inx
        cpx #16
        bne mn_fb
        lda #$ff
        sta ha+8
mn_f1   lda G_BASE+$13e1        ; (flag 100: no highlight now)
        and #1
        bne mn_set
        lda ha+8
        jsr h96_a
        jmp mn_cnt
mn_set  lda ha+8
        sta G_BASE+$132a
        lda ha+9
        sta G_BASE+$132b
mn_cnt  lda G_BASE+$13da        ; count the items
        sta p0
        lda G_BASE+$13db
        sta p0+1
        ldx #0
        ldy #1
mn_c    lda (p0),y
        cmp #$ff
        beq mn_c1
        tya
        clc
        adc #8
        tay
        inx
        cpx #16
        bne mn_c
mn_c1   stx mn_n
        stx G_BASE+$13e2
        lda #0
        sta G_BASE+$13e3
        lda G_BASE+$132b        ; (not past the end)
        bmi mn_c2
        lda G_BASE+$132a
        cmp mn_n
        bcc mn_c2
        lda mn_n
        sta G_BASE+$132a
mn_c2   lda G_BASE+$132a
        sta mn_old
mn_l    jsr wait_frame
        lda mn_flg              ; 80: return when the item changed
        bpl mn_k0
        lda G_BASE+$132a
        cmp mn_old
        beq mn_k0
        jmp mn_ret
mn_k0   lda mn_flg              ; held directions when looking once
        and #$40                ; (walking) with new Enter / Space / Esc,
        beq mn_k1               ; new presses otherwise
        jsr key_new
        and #$f0
        sta mn_t
        jsr key_code
        and #$0f
        ora mn_t
        jmp mn_k2
mn_k1   jsr key_new
mn_k2   sta mn_k
        and #$0f                ; two directions at once: "other"
        tax
        lda mn_single,x
        beq mn_oth
        lda mn_k
        and #$0c
        beq mn_ud
        lda mn_flg
        and #1
        beq mn_oth
        bne mn_mv
mn_ud   lda mn_k
        and #3
        beq mn_sp
        lda mn_flg
        and #2
        beq mn_oth
mn_mv   lda mn_k                ; down / right: next, up / left: previous
        and #$0a                ; (keys: up 1, down 2, left 4, right 8)
        bne mn_dn
        jsr mn_prev
        jmp mn_go
mn_dn   jsr mn_next
mn_go   jsr h96_a
        jmp mn_nx
mn_sp   lda mn_k
        and #$20
        beq mn_en
        lda mn_flg
        and #4
        bne mn_ret
        lda mn_k                ; Esc when looking once (battle): return
        and #$40
        beq *+9
        lda mn_flg
        and #$40
        bne mn_ret
        lda mn_flg
        and #8
        bne mn_sel
        beq mn_nx
mn_en   lda mn_k
        and #$10
        beq mn_nx
mn_sel  lda mn_flg              ; Enter
        and #$20
        beq mn_s1
        lda G_BASE+$132b
        bmi mn_ret
mn_s1   lda G_BASE+$132b
        bmi mn_nx
        lda G_BASE+$132a
        jsr mn_ok
        bcs mn_ret
        bcc mn_nx
mn_oth  lda mn_flg
        and #$10
        bne mn_ret
mn_nx   lda mn_flg
        and #$40
        bne mn_ret
        jmp mn_l
mn_ret  lda mn_k
        sta hret
        lda #0
        sta hret+1
        lda mn_flg
        and #$40
        bne mn_r1
        lda mn_k
        beq mn_r1
        jsr h_6d                ; (let go of the key)
mn_r1   rts
; key & 15 -> 1 for none or one direction
mn_single dta 1,1,1,0,1,0,0,0,1,0,0,0,0,0,0,0

; C = 1 if item A is enabled (G+13DE mask)
mn_ok   cmp #8
        bcs mn_ok8
        tax
        lda bits,x
        and G_BASE+$13de
        bne mn_y
        clc
        rts
mn_ok8  and #7
        tax
        lda bits,x
        and G_BASE+$13df
        bne mn_y
        clc
        rts
mn_y    sec
        rts
mn_ok2  cmp #8                  ; (the same with G+13DC)
        bcs mo2_8
        tax
        lda bits,x
        and G_BASE+$13dc
        bne mn_y
        clc
        rts
mo2_8   and #7
        tax
        lda bits,x
        and G_BASE+$13dd
        bne mn_y
        clc
        rts
bits    dta 1,2,4,8,16,32,64,128

; the next / previous enabled item after G+132A -> A
mn_next lda G_BASE+$132a
        sta mn_t
        ldx mn_n
mn_nl   inc mn_t
        lda mn_t
        cmp mn_n
        bcc mn_n1
        lda #0
        sta mn_t
mn_n1   lda mn_t
        stx mn_cx               ; (mn_ok uses X)
        jsr mn_ok
        ldx mn_cx
        bcs mn_nx1
        dex
        bne mn_nl
mn_nx1  lda mn_t
        rts
mn_prev lda G_BASE+$132a
        sta mn_t
        ldx mn_n
mn_pl   dec mn_t
        bpl mn_p1
        ldy mn_n
        dey
        sty mn_t
mn_p1   lda mn_t
        stx mn_cx
        jsr mn_ok
        ldx mn_cx
        bcs mn_px
        dex
        bne mn_pl
mn_px   lda mn_t
        rts
mn_cx   dta 0

; 97(): show the highlight of the current item again (f_27cc)
h_97    lda G_BASE+$132b
        bmi h97_x
        lda G_BASE+$132a
        jsr mn_ok
        bcc h97_x
        lda G_BASE+$132a
        jmp mn_hl
h97_x   rts

; 96(n): highlight item n of the current menu (-1: none)
h_96    lda ha
h96_a   cmp G_BASE+$132a
        beq h96_x
        sta mn_t
        tax
        bpl h96_1
        lda G_BASE+$13e0        ; none: only with flag 20
        and #$20
        beq h96_x
        bne h96_2
h96_1   jsr mn_ok
        bcc h96_x
h96_2   lda G_BASE+$132a
        jsr mn_hl
        lda mn_t
        sta G_BASE+$132a
        ldx #0
        cmp #$80
        bcc *+3
        dex
        stx G_BASE+$132b
        jsr mn_hl
h96_x   rts

; XOR item A's rectangle (table G+13DA) with G+1450 - only items on in
; G+13DC (the enabled mask AND the second mask: f_27cc)
mn_hl   tax
        bmi mn_hx
        pha
        jsr mn_ok2
        pla
        bcc mn_hx
        asl
        asl
        asl
        tay
        lda G_BASE+$13da
        sta p0
        lda G_BASE+$13db
        sta p0+1
        lda (p0),y              ; x0 = x, x1 = x + w - 1
        sta rx0
        iny
        lda (p0),y
        sta rx0+1
        iny
        lda (p0),y              ; y
        sta t0
        iny
        lda (p0),y
        sta t1
        iny
        clc
        lda (p0),y
        adc rx0
        sta rx1
        iny
        lda (p0),y
        adc rx0+1
        sta rx1+1
        iny
        lda rx1
        bne *+4
        dec rx1+1
        dec rx1
        clc
        lda (p0),y              ; y1 = (y + h - 1) / 2
        adc t0
        sta t2
        iny
        lda (p0),y
        adc t1
        sta t3
        lda t2
        bne *+4
        dec t3
        dec t2
        lsr t3
        ror t2
        lda t2
        sta ry1
        lsr t1
        ror t0
        lda t0
        sta ry0
        lda G_BASE+$1450
        sta rcol
        jmp rect_xor
mn_hx   rts

mn_flg  dta 0
mn_n    dta 0
mn_old  dta 0
mn_k    dta 0
mn_t    dta 0
