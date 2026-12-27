; Bikini Ace - a river flight for Atari XL/XE with VBXE
        opt h+
        icl 'src/equ.asm'
        icl 'gen/assets.inc'
        org $2000
        icl 'src/vbxe.asm'
        icl 'src/river.asm'
        icl 'src/draw.asm'
        icl 'src/game.asm'
        icl 'src/sound.asm'

start   lda vb_ok
        bne st_ok
        ldy #no_e-no_t-1        ; no VBXE: say so on the normal screen
no_l    lda no_t,y
        sta ($58),y
        dey
        bpl no_l
no_h    jmp no_h
no_t    dta d'BIKINI ACE NEEDS A VBXE CARD'
no_e
st_ok   lda #0
        sta SDMCTL
        sta COLOR4
        sta AUDCTL
        lda #3
        sta SKCTL
        jsr make_tables
        jsr make_font
        jsr clear_list
        jsr setup_xdl
        lda #<V_PAL
        sta va0
        lda #>V_PAL
        sta va1
        lda #^V_PAL
        sta va2
        jsr load_pal
        ldx #23
        lda #0
st_w    lda ramps,x
        sta wcur,x
        dex
        bpl st_w
        jsr wait_frame
        lda #0
        sta section
        jsr show_xdl
        jsr vbxe_on

; ------------------------------------------------------------ title
title   jsr silence
        lda #0
        sta section
        jsr blit_begin
        lda #0                  ; picture into FB0
        sta fb0
        sta fb1
        sta fb2
        sta bc_ctl
        sta bc_zoom
        sta bc_xor
        ldx #2
ti_c    lda ti_src,x
        sta bc_src,x
        lda #0
        sta bc_dst,x
        dex
        bpl ti_c
        lda #<PFW
        sta bc_ssy
        lda #>PFW
        sta bc_ssy+1
        lda #1
        sta bc_ssx
        lda #<[PFW-1]
        sta bc_w
        lda #>[PFW-1]
        sta bc_w+1
        lda #PFH-1
        sta bc_h
        lda #$ff
        sta bc_and
        jsr blit_add
        lda #32
        sta sx0
        lda #4
        sta sy0
        lda #0
        sta sx1
        sta sy1
        sta flip
        ldx #I_LOGO0            ; two halves, 128 pixels each
        jsr draw_img
        lda #160
        sta sx0
        lda #0
        sta sx1
        ldx #I_LOGO0+1
        jsr draw_img
        ldy #0
        ldx #0
ti_b    lda best,x
        jsr hex2
        inx
        cpx #3
        bne ti_b
        ldx #5
ti_b2   lda s_score,x
        sta s_best+5,x
        dex
        bpl ti_b2
        jsr text_fb
        text s_fire,121,179,C_DARK
        text s_fire,120,178,C_BLINK
        text s_by,97,190,C_DARK
        text s_by,96,189,C_WHITE
        lda #112                ; the best score stands where the fuel gauge
        ldx #95                 ; will be, which the game draws over
        ldy #C_DARK
        jsr hud_box
        jsr text_hud
        text s_best,116,8,C_CREAM
        jsr blit_run
        jsr blit_wait
        jsr wait_frame
        lda #0
        jsr show_xdl
ti_rel  jsr ti_frame            ; let go of the button first
        lda trig
        bne ti_rel
ti_wait jsr ti_frame
        lda CONSOL
        and #1
        beq ti_go
        lda trig
        beq ti_wait
ti_go   jsr silence
        jmp game
ti_frame
        jsr wait_frame
        inc tick
        jsr colours
        jsr tune
        jmp read_input
ti_src  dta <V_TITLE,>V_TITLE,^V_TITLE
s_by    dta c'GAME BY ASTROFOR',0
s_fire  dta c'PRESS FIRE',0
s_best  dta c'BEST 000000',0

; ------------------------------------------------------------ game
game    jsr new_game
game_section
        lda #$80
        sta back
gloop   jsr copy_bg             ; runs while the CPU makes list 2
        jsr blit_open
        jsr draw_scene
        jsr gen_rows
        jsr draw_hud
        lda over
        beq gl_1
        jsr text_fb
        text s_over,124,90,C_WHITE
gl_1    lda waiting
        beq gl_2
        jsr text_fb
        text s_wait,109,111,C_DARK
        text s_wait,108,110,C_BLINK
gl_2    jsr blit_run
        jsr logic
        jsr sound
        jsr blit_wait
        lda back                ; show what was drawn
        beq gl_a
        lda #$20
gl_a    jsr show_xdl
        lda back
        eor #$80
        sta back
        jsr wait_frame
        jsr colours
        lda over
        bne gl_over
        lda kstate
        cmp #1
        beq gl_lost
        jmp gloop
gl_lost dec lives
        lda #1
        sta hud_dirty
        lda lives
        beq gl_dead
        jsr start_section
        jmp gloop
gl_dead lda #150
        sta over
        sta kstate
        jmp gloop
gl_over dec over
        beq gl_end
        lda #60                 ; the scene stands still
        sta kstate
        jmp gloop
gl_end  ldx #0                  ; best score
gl_b    lda score,x
        cmp best,x
        bcc gl_t
        bne gl_new
        inx
        cpx #3
        bne gl_b
gl_t    jmp title
gl_new  ldx #2
gl_n    lda score,x
        sta best,x
        dex
        bpl gl_n
        jmp title
over    dta 0
s_wait  dta c'MOVE TO START',0
s_over  dta c'GAME OVER',0

; ------------------------------------------------------------ flowing water
; Colours 1-8 turn round every 5 frames and drift to the region's own ramp.
colours lda tick
        and #15
        bne co_1
        lda tick                ; the blinking colour
        and #16
        beq co_b
        lda #$ff
co_b    ora #$60
        pha
        jsr pal1
        lda #C_BLINK
        vset VB_CSEL
        pla
        vset VB_CR
        vset VB_CG
        lda #$60
        vset VB_CB
co_1    dec wa_t
        bmi co_2
        rts
co_2    lda #4
        sta wa_t
        lda section
        and #3
        tax
        lda ramp_at,x
        tay
        ldx #0
co_l    lda wcur,x
        cmp ramps,y
        beq co_n
        bcs co_dn
        adc #2
        cmp ramps,y
        bcc co_s
        bcs co_eq
co_dn   sbc #2
        bcc co_eq
        cmp ramps,y
        bcs co_s
co_eq   lda ramps,y
co_s    sta wcur,x
co_n    iny
        inx
        cpx #24
        bne co_l
        lda wa_p
        clc
        adc #3
        cmp #24
        bcc co_p
        lda #0
co_p    sta wa_p
        tax
        jsr pal1
        lda #1
        vset VB_CSEL
        lda #8
        sta t0
co_w    lda wcur,x
        vset VB_CR
        lda wcur+1,x
        vset VB_CG
        lda wcur+2,x
        vset VB_CB
        inx
        inx
        inx
        cpx #24
        bcc co_x
        ldx #0
co_x    dec t0
        bne co_w
        rts
pal1    lda #1
        vset VB_PSEL
        rts
ramp_at dta 0,24,48,72
wa_t    dta 0
wa_p    dta 0
wcur    :24 dta 0

; ------------------------------------------------------------ tables
make_tables
        lda #0
        sta t0
        sta t1
        sta t2
        tay
mt_l    lda t0
        sta RT0,y
        clc
        adc #<PFW
        sta t0
        lda t1
        sta RT1,y
        adc #>PFW
        sta t1
        lda t2
        sta RT2,y
        adc #0
        sta t2
        iny
        bne mt_l
        rts

; the ROM character set, a byte per pixel
make_font
        lda #<V_FONT
        sta va0
        lda #>V_FONT
        sta va1
        lda #^V_FONT
        sta va2
        jsr vseek
        lda #0
        sta p0
        lda #$e0
        sta p0+1
mf_l    ldy #0
        lda (p0),y
        sta t0
        ldx #8
mf_b    lda #0
        asl t0
        bcc mf_0
        lda #$ff
mf_0    jsr vput
        dex
        bne mf_b
        inc p0
        bne mf_l
        inc p0+1
        lda p0+1
        cmp #$e2
        bne mf_l
        rts

        icl 'gen/tables.asm'
code_end
        ert *>$8000
