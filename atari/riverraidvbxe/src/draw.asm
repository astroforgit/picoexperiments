; Sprites, text and the instrument panel

; image X at sx (signed 16), sy (signed 16), flip: clipped, into the buffer fb
draw_img
        lda im_w,x
        sta iw
        sta cw
        sta bc_ssy
        lda im_h,x
        sta ch
        lda im_lo,x
        sta bc_src
        lda im_mi,x
        sta bc_src+1
        lda im_hi,x
        sta bc_src+2
        lda sy1
        bpl di_vpos
        lda #0
        sec
        sbc sy0
        sta ct
        cmp ch
        bcs di_out
        lda ch
        sec
        sbc ct
        sta ch
        ldx ct
di_skip lda bc_src
        clc
        adc iw
        sta bc_src
        bcc di_sk1
        inc bc_src+1
        bne di_sk1
        inc bc_src+2
di_sk1  dex
        bne di_skip
        stx sy0
        beq di_h
di_out  rts
di_vpos lda #PFH
        sec
        sbc sy0
        beq di_out
        bcc di_out
        cmp ch
        bcs di_h
        sta ch
di_h    lda #0
        sta ct                  ; columns cut on the left
        lda sx1
        bpl di_right
        cmp #$ff
        bne di_out
        lda #0
        sec
        sbc sx0
        beq di_out
        sta ct
        cmp cw
        bcs di_out
        lda cw
        sec
        sbc ct
        sta cw
        lda #0
        sta sx0
        sta sx1
        beq di_src
di_right
        lda #<PFW
        sec
        sbc sx0
        sta t0
        lda #>PFW
        sbc sx1
        bcc di_out
        bne di_src
        lda t0
        beq di_out
        cmp cw
        bcs di_src
        sta cw
di_src  ldx #1
        lda ct
        ldy flip
        beq di_nf
        ldx #$ff
        lda iw
        clc
        sbc ct
di_nf   stx bc_ssx
        clc
        adc bc_src
        sta bc_src
        bcc di_s1
        inc bc_src+1
        bne di_s1
        inc bc_src+2
di_s1   ldy sy0
        lda RT0,y
        clc
        adc fb0
        sta bc_dst
        lda RT1,y
        adc fb1
        sta bc_dst+1
        lda RT2,y
        adc fb2
        sta bc_dst+2
        lda bc_dst
        clc
        adc sx0
        sta bc_dst
        lda bc_dst+1
        adc sx1
        sta bc_dst+1
        bcc di_d1
        inc bc_dst+2
di_d1   ldx cw
        dex
        stx bc_w
        ldx ch
        dex
        stx bc_h
        lda #0
        sta bc_w+1
        sta bc_ssy+1
        lda #$ff
        sta bc_and
        lda #1
        sta bc_ctl
        jmp blit_add

; units A + fraction bit in C -> sx = pixel, minus half the width of image X
unit_x  php
        sec
        sbc #XB
        sta sx0
        lda #0
        sbc #0
        sta sx1
        plp
        rol sx0
        rol sx1
        lda im_w,x
        lsr
        sta t0
        lda sx0
        sec
        sbc t0
        sta sx0
        bcs ux_1
        dec sx1
ux_1    rts

; object line A -> sy
line_y  sec
        sbc #YB
        sta sy0
        lda #0
        sbc #0
        sta sy1
        rts

; list 1: the visible part of the ring buffer into the back buffer
copy_bg lda #<V_FB0
        ldx #>V_FB0
        ldy #^V_FB0
        bit back
        bpl cb_fb
        lda #<V_FB1
        ldx #>V_FB1
        ldy #^V_FB1
cb_fb   sta fb0
        stx fb1
        sty fb2
        lda #$7f
        jsr vsel
        ldx #41
cb_c    lda cb_tpl,x
        sta MEMW+[LIST1&$fff],x
        dex
        bpl cb_c
L1      = MEMW+[LIST1&$fff]
        ldy ringtop
        lda RT0,y
        clc
        adc #<V_BG
        sta L1
        lda RT1,y
        adc #>V_BG
        sta L1+1
        lda RT2,y
        adc #^V_BG
        sta L1+2
        lda fb0
        sta L1+6
        lda fb1
        sta L1+7
        lda fb2
        sta L1+8
        lda ringtop
        cmp #57
        bcs cb_two
        lda #0                  ; one piece
        sta L1+20
        beq cb_go
cb_two  eor #$ff                ; rows before the wrap - 1
        sta L1+14
        tay
        iny
        lda RT0,y
        clc
        adc fb0
        sta L1+21+6
        lda RT1,y
        adc fb1
        sta L1+21+7
        lda RT2,y
        adc fb2
        sta L1+21+8
        tya
        eor #$ff
        clc
        adc #PFH                ; 199 - rows
        sta L1+21+14
cb_go   lda #<LIST1
        vset VB_BL0
        lda #>LIST1
        vset VB_BL1
        lda #^LIST1
        vset VB_BL2
        lda #1
        vset VB_BLIT
        rts
cb_tpl  dta 0,0,0,<PFW,>PFW,1, 0,0,0,<PFW,>PFW,1, <[PFW-1],>[PFW-1],PFH-1,$ff,0,0,0,0,8
        dta <V_BG,>V_BG,^V_BG,<PFW,>PFW,1, 0,0,0,<PFW,>PFW,1, <[PFW-1],>[PFW-1],0,$ff,0,0,0,0,0

; ------------------------------------------------------------ the scene
draw_scene
        ldx #NOBJ-1             ; submarines under water: below all others
ds_u    lda otype,x
        cmp #T_SUB
        bne ds_un
        jsr sub_up
        bcs ds_un
        stx obj
        jsr obj_image
        jsr obj_at
        jsr draw_img
        ldx obj
ds_un   dex
        cpx #NDEC
        bcs ds_u
        ldx #0
ds_l    stx obj
        lda otype,x
        beq ds_n
        cmp #T_SUB
        bne ds_ns
        jsr sub_up
        bcc ds_n
        bcs ds_plain
ds_ns   cmp #T_MOTH
        beq ds_shadow
        cmp #T_WASP
        bne ds_plain
ds_shadow
        jsr obj_image
        lda im_shadow,x
        beq ds_plain
        tax
        jsr obj_at
        jsr shadow_off
        jsr draw_img
ds_plain
        ldx obj
        jsr obj_image
        jsr obj_at
        jsr draw_img
ds_n    ldx obj
        inx
        cpx #NOBJ
        bne ds_l
        ; bolts
        lda #0
        sta flip
        ldx #1
ds_b    stx obj
        lda by,x
        beq ds_bn
        jsr line_y
        ldy obj
        lda bx,y
        ldx #I_SHOT
        clc
        jsr unit_x
        jsr draw_img
ds_bn   ldx obj
        dex
        bpl ds_b
        ldx #NSHELL-1
ds_sh   stx obj
        lda shy,x
        beq ds_shn
        jsr line_y
        ldy obj
        lda shx,y
        ldx #I_SHELL
        clc
        jsr unit_x
        jsr draw_img
ds_shn  ldx obj
        dex
        bpl ds_sh
        lda kstate
        bne ds_x
        lda waiting
        bne ds_k
        lda shield              ; blinks while it is protected
        and #4
        bne ds_x
ds_k
        ; the Kestrel and its shadow
        lda tick
        lsr
        and #1
        tay
        lda bankpos
        clc
        adc ktab,y
        sta u0
        tax
        lda im_shadow,x
        tax
        jsr kest_at
        jsr shadow_off
        jsr draw_img
        ldx u0
        jsr kest_at
        jmp draw_img
ds_x    rts
ktab    dta I_KESTREL,I_KESTREL+3
kest_at lda kxf
        asl
        lda kx
        jsr unit_x
        lda #KY
        sta sy0
        lda #0
        sta sy1
        sta flip
        rts
shadow_off
        lda sx0
        clc
        adc #9
        sta sx0
        bcc so_1
        inc sx1
so_1    lda sy0
        clc
        adc #12
        sta sy0
        bcc so_2
        inc sy1
so_2    rts

; X = object -> X = image
obj_image
        ldy otype,x
        cpy #T_DECOR
        bne oi_1
        lda ovar,x
        clc
        adc #I_DECOR
        tax
        rts
oi_1    cpy #T_TANK
        bne oi_1a
        lda ovar,x
        and #3
        clc
        adc #I_TANK
        tax
        rts
oi_1a   cpy #T_SUB
        beq oi_sub
        cpy #T_BURST
        bne oi_2
        lda ovar,x
        lsr
        lsr
        clc
        adc #I_BURST
        tax
        rts
oi_2    lda tick
        lsr
        lsr
        lsr
        cpy #T_NECTAR
        bcs oi_3
        lda tick
        lsr
        lsr
oi_3    and ty_fr,y
        clc
        adc ty_img,y
        tax
        rts

; frames: 0-3 on the surface, 4 and 5 half under, 6 and 7 under water
oi_sub  lda osub,x
        cmp #SU_RISE
        bcc os_deep
        cmp #SU_UP
        bcs os_1
        cmp #SU_RISE+8          ; rising: 5, 4
        lda #5
        bcc os_i
        lda #4
        bne os_i
os_1    cmp #SU_DIVE
        bcs os_down
        lda tick
        lsr
        lsr
        and #3
        jmp os_i
os_down cmp #SU_DIVE+8          ; diving: 4, 5
        lda #4
        adc #0
        bne os_i
os_deep lda tick
        lsr
        lsr
        lsr
        lsr
        and #1
        ora #6
os_i    clc
        adc #I_SUB
        tax
        rts

; position of object obj for image X (kept)
obj_at  ldy obj
        lda odir,y
        sta flip
        lda oy,y
        jsr line_y
        ldy obj
        lda oxf,y
        asl
        lda ox,y
        jmp unit_x

; ------------------------------------------------------------ text
; string tp (0 ends) at sx, line sy0, colour txc, picture base tb
        .macro text             ; string, x, y, colour
        lda #<:1
        sta tp
        lda #>:1
        sta tp+1
        lda #<[:2]
        sta sx0
        lda #>[:2]
        sta sx1
        lda #:3
        sta sy0
        lda #:4
        sta txc
        jsr draw_text
        .endm

text_fb lda fb0
        sta tb0
        lda fb1
        sta tb1
        lda fb2
        sta tb2
        rts
text_hud
        lda #<V_HUD
        sta tb0
        lda #>V_HUD
        sta tb1
        lda #^V_HUD
        sta tb2
        rts

draw_text
        ldy sy0
        lda RT0,y
        clc
        adc tb0
        sta rb0
        lda RT1,y
        adc tb1
        sta rb1
        lda RT2,y
        adc tb2
        sta rb2
        lda rb0
        clc
        adc sx0
        sta rb0
        lda rb1
        adc sx1
        sta rb1
        bcc dt_0
        inc rb2
dt_0    lda #0
        sta txi
        sta bc_w+1
        sta bc_ssy+1
        lda #8
        sta bc_ssy
        lda #1
        sta bc_ssx
        sta bc_ctl
        lda #7
        sta bc_w
        sta bc_h
        lda txc
        sta bc_and
dt_l    ldy txi
        lda (tp),y
        beq dt_x
        sec
        sbc #32
        beq dt_sp
        sta t0
        and #3
        lsr
        ror
        ror
        sta bc_src
        lda t0
        lsr
        lsr
        clc
        adc #>V_FONT
        sta bc_src+1
        lda #^V_FONT
        sta bc_src+2
        lda rb0
        sta bc_dst
        lda rb1
        sta bc_dst+1
        lda rb2
        sta bc_dst+2
        jsr blit_add
dt_sp   lda rb0
        clc
        adc #8
        sta rb0
        bcc dt_n
        inc rb1
        bne dt_n
        inc rb2
dt_n    inc txi
        bne dt_l
dt_x    lda #$ff
        sta bc_and
        rts

; solid box in the panel: x A, width-1 X, colour Y, lines 6-17
hud_box clc
        adc #<[V_HUD+6*PFW]
        sta bc_dst
        lda #>[V_HUD+6*PFW]
        adc #0
        sta bc_dst+1
        lda #^[V_HUD+6*PFW]
        sta bc_dst+2
        stx bc_w
        sty bc_xor
        lda #0
        sta bc_w+1
        sta bc_and
        sta bc_ctl
        lda #11
        sta bc_h
        jsr blit_add
        lda #0
        sta bc_xor
        lda #$ff
        sta bc_and
        rts

draw_hud
        lda fuel1
        cmp gauge_old
        beq dh_1
        sta gauge_old
        lda #112
        ldx #95
        ldy #C_DARK
        jsr hud_box
        ldx fuel1
        beq dh_1
        dex
        ldy #C_GOOD
        lda fuel1
        cmp #24
        bcs dh_g
        ldy #C_BAD
dh_g    lda #112
        jsr hud_box
dh_1    lda hud_dirty
        beq dh_x
        lda #0
        sta hud_dirty
        lda #8
        ldx #95
        ldy #C_DARK
        jsr hud_box
        lda #216                ; the right box
        ldx #95
        ldy #C_DARK
        jsr hud_box
        ldx #0
        ldy #0
dh_s    lda score,x
        jsr hex2
        inx
        cpx #3
        bne dh_s
        lda section
        clc
        adc #1
        ldx #'0'-1
dh_t    inx
        sec
        sbc #10
        bcs dh_t
        adc #'0'+10
        sta s_sect+7
        stx s_sect+6
        lda lives
        ora #'0'
        sta s_sect+10
        jsr text_hud
        text s_score,32,8,C_CREAM
        text s_sect,220,8,C_CREAM
dh_x    rts

; A as two digits into s_score+Y
hex2    pha
        lsr
        lsr
        lsr
        lsr
        ora #'0'
        sta s_score,y
        iny
        pla
        and #15
        ora #'0'
        sta s_score,y
        iny
        rts
s_score dta c'000000',0
s_sect  dta c'RIVER 01 X3',0
