; ------------------------------------------------------------------
; The level on the screen: what the VBXE version draws in src/game.asm.
; ------------------------------------------------------------------
dirx    dta 0,-1,1,0,0,-1,1,1,-1
diry    dta 0,0,0,-1,1,1,-1,1,-1
load_floor                      ; (there are no hand-made floors)
index_overhangs
        rts
memo_flush                      ; some text has been written again
        inc txt_gen
        rts
txt_gen dta 0
hud_dirty dta 0
lair    dta BANK_LAIR           ; cartridge bank with the fields of this floor
talk_w  dta $ff                 ; window with a picture
talk_face dta 0                 ; 0..7 characters, 8..15 events, 16.. visitors, $80.. later characters

game_draw
        inc tc_clock
        inc frame30
        lda frame30
        cmp #30
        bcc gd_1
        lda #0
        sta frame30
gd_1    lda state
        bne gd_lv
        jsr title_draw
        jmp update_fade
gd_lv   jsr update_fade
        jsr recolor
        jsr win_draw        ; windows and messages change the lines of the screen
        jmp level_draw

level_draw
        lda commit_req          ; the last drawing is on the screen: the other is free
        bne level_draw
        inc tick
        jsr camera
        lda cx
        cmp base_cx
        bne ld_b
        lda cy
        cmp base_cy
        bne ld_b
        lda view_dirty
        beq ld_1
ld_b    jsr base_build
ld_1    lda #1
        sec
        sbc shown
        sta back
        jsr buf_base
        jsr ov_clear
        jsr draw_things
        jsr draw_particles
        jsr draw_floaters
        jsr buf_note
        jsr ov_show
        jsr dl_make
        lda #0
        sta vmode
        lda #1
        sta commit_req
        rts

; ---------------------------------------------------------- entities and tall things, from top to bottom
draw_things
        lda #0
        sta dt_h
        sta dt_i
dt_l    ldy dt_i
        ldx cy
        dex
        stx zt+2                ; (the row above the picture)
        lda near_use
        bne dt_near
dt_m    cpy ent_n
        bcs dt_end
        ldx ent_list,y
        iny
        lda e_ty,x
        sec
        sbc zt+2
        cmp #GH+1
        bcs dt_m
        bcc dt_in
dt_nn   iny                     ; only those near the camera: src/vturn.asm
dt_near cpy near_n
        bcs dt_end
        ldx near,y
        lda e_id,x
        beq dt_nn
        iny
        lda e_ty,x
        sec
        sbc zt+2
        cmp #GH+1
        bcs dt_near
dt_in
        sta dt_row              ; row + 1
        sty dt_i
        lda e_tx,x
        sec
        sbc cx
        clc
        adc #1
        cmp #GW+1
        bcs dt_l
        sta dt_col
        stx dt_e
        lda dt_row              ; the tall things behind it
        jsr tall_until
        ldx dt_e
        jsr draw_entity
        jmp dt_l
dt_end  lda #0
        sta near_use
dt_rest lda #$7f
; the upper halves of the tall things in rows < A (their feet: row + 1)
tall_until
        sta dt_t
tu_l    ldy dt_h
        cpy ovh_n
        bcs tu_r
        lda ovh_row,y
        clc
        adc #2
        cmp dt_t
        beq tu_go
        bcs tu_r
tu_go   inc dt_h
        lda ovh_row,y
        sta arow
        lda ovh_col,y
        sta acol
        lda ovh_f,y
        sta sf
        lda #0
        sta adx
        sta ady
        lda ovh_pg,y
        ldx ovh_spr,y
        jsr sprite
        jsr piece
        jmp tu_l
tu_r    rts
near_use dta 0                  ; 1: update_all has just made the list near
near_ok dta 0
near_n  dta 0
near    :96 dta 0
dt_h    dta 0
dt_i    dta 0
dt_t    dta 0
dt_e    dta 0
dt_row  dta 0
dt_col  dta 0

; sprite X of page A, sf: -> sb, si, colour
sprite  asl
        bcs sp_lair             ; page $80: a tall thing of this lair
        sta sb
        txa
        and #$7f
        sta si
        txa
        asl                     ; C = upper half of the page
        lda sb
        adc #BANK_SPR
        sta sb
        rts
sp_lair stx si
        lda lair
        sta sb
        rts

; A = 0 entity X is in sight, 1 where it was seen before, 2 hidden; keeps X (src/game.asm)
ent_seen
        ldy e_ty,x
        lda row_lo,y
        sta tp
        lda row_hi,y
        clc
        adc #>(FOG-TMAP)
        sta tp+1
        ldy e_tx,x
        lda (tp),y
        cmp #2
        bcs es_no
        sta de_fog
        ldy e_id,x              ; invisible monsters show only next to the hero
        lda m_abil3,y
        and #AB3_INVIS
        beq es_ok
        ldy pl
        lda e_tx,x
        sec
        sbc e_tx,y
        clc
        adc #1
        cmp #3
        bcs es_no
        lda e_ty,x
        sec
        sbc e_ty,y
        clc
        adc #1
        cmp #3
        bcs es_no
es_ok   lda de_fog
        rts
es_no   lda #2
        rts

; X = entity, dt_col, dt_row = its field + 1
draw_entity
        jsr ent_seen
        cmp #2
        bcc de_vis
        cpx pl
        beq de_vis
        rts
de_vis  sta sf                  ; 1 = F_DIM
        sta de_dim
        lda e_hitc,x
        beq de_2
        bmi de_2
        lda e_t,x
        jsr mod3
        bne de_2
        lda #F_FLASH
        sta sf
de_2    lda look_w              ; the monster in the window flashes
        beq de_2n
        cpx look_e
        bne de_2n
        lda frame30
        and #8
        beq de_2n
        lda #F_FLASH
        sta sf
de_2n   jsr ent_off
        ; frame
        lda e_fmode,x
        beq de_fn
        cmp #2
        beq de_fl
        lda e_frame,x
        cmp #8
        bcc de_f8
        clc
        adc #P_DEATH_SPRITE-7
        dta $2c
de_f8   lda #P_DEATH_SPRITE
        dta $2c
de_fl   lda #P_BOSS_DEAD_SPRITE
        ldy #0
        beq de_fs
de_fn   ldy e_pg,x
        lda e_fbase,x
        clc
        adc e_frame,x
de_fs   sta de_spr
        sty de_pg
        jsr de_pos
        cpx pl
        jeq hero_draw
        tya
        ldx de_spr
        jsr sprite
        ldx de_e
        ldy e_id,x
        lda m_accent,y
        ora sf
        sta sf
        lda e_dir,x
        bpl de_3
        lda sb                  ; the same pictures, mirrored
        clc
        adc #BANK_SPRM-BANK_SPR
        sta sb
de_3    jsr place
        ldx de_e
        lda e_fl,x
        and #F_PROP
        beq de_ind
        lda de_spr              ; a tall thing on this field
        jsr tall_find
        bcc de_ind
        lda tall_page,x
        sec
        sbc #1
        pha
        lda tall_top,x
        tax
        pla
        jsr sprite
        ldx de_e
        jsr de_pos
        dec arow
        jsr place
de_ind  ldx de_e
        lda de_dim
        bne de_r
        lda e_hp,x
        beq de_r
        bmi de_r
        cmp e_hpmax,x           ; wounded: a bar at its feet, 1 to 7 points long
        bcs de_nb
        sta zt
        lda e_fl,x
        and #F_PROP
        bne de_nb
        sta zt+1                ; health * 8 / full health
        ldy #3
de_b1   asl zt
        lda zt
        cmp e_hpmax,x
        bcc de_b2
        sbc e_hpmax,x
        sta zt
de_b2   rol zt+1
        dey
        bne de_b1
        lda zt+1
        bne de_b3
        lda #1                  ; (a little is never nothing)
de_b3   ora #GL_BAR
        sta si
        lda #BANK_GLYPH
        sta sb
        sty sf
        jsr de_pos
        jsr place
        ldx de_e
de_nb   ; "?" when confused, "..." when it cannot move
        ldy #GL_DOTS
        lda e_para,x
        bne de_i2
        lda e_conf,x
        beq de_r
        ldy #GL_QUEST
de_i2   sty si
        lda #BANK_GLYPH
        sta sb
        lda #0
        sta sf
        jsr de_pos
        dec arow
        lda ady
        clc
        adc #4
        cmp #16
        bcc de_i3
        sbc #16
        inc arow
de_i3   sta ady
        jmp place
de_r    rts
de_spr  dta 0
de_pg   dta 0
de_dim  dta 0
de_fog  dta 0
de_e    dta 0

; acol, arow, adx, ady = place of entity X (dt_col, dt_row, ox2, oy2); keeps X, Y
de_pos  stx de_e
        lda ox2
        and #6
        sta adx
        lda ox2
        jsr asr3
        clc
        adc dt_col
        sec
        sbc #1
        sta acol
        lda oy2
        and #15
        sta ady
        lda oy2
        jsr asr3
        cmp #$80
        ror
        clc
        adc dt_row
        sec
        sbc #1
        sta arow
        rts

; ---------------------------------------------------------- the hero: four players, two and two
; players 0 and 1 are the body (their overlap a third colour), 2 and 3 the weapon
hero_draw
        lda ox2                 ; all the way in single pixels
        and #7
        sta adx
        lda acol
        jsr times8a
        clc
        adc adx
        sec
        sbc fx
        clc
        adc #48
        sta hero_x
        lda arow                ; line = 24 + row * 16 + ady - fy
        asl
        asl
        asl
        asl
        clc
        adc ady
        sec
        sbc fy
        clc
        adc #24
        sta hero_y
        lda sf
        and #F_FLASH
        sta hero_fl
        ; body: 32 bytes per frame, mirrored ones behind
        lda de_spr
        ldy de_pg
        bne hd_old
        sec
        sbc #HERO_FIRST
        cmp #HERO_N
        bcc hd_1
hd_old  lda #0
hd_1    ldy e_dir,x
        bpl hd_2
        clc
        adc #HERO_N
hd_2    sta hd_i
        lda #BANK_SHAD          ; plain floor behind him, on the fields
        sta sb
        lda #0
        sta si
        sta sf
        lda adx
        and #6
        sta adx
        jsr place
        lda hd_i
        cmp hero_now
        beq hd_w
        sta hero_now
        jsr hd_get              ; -> ip
        ldy #31
hd_c    lda (ip),y
        sta hs0,y
        dey
        bpl hd_c
        jsr bank_back
hd_w    ldx pl
        ldy pl_wpn
        bmi hd_none
        lda e_hp,x
        beq hd_none
        bmi hd_none
        lda e_dir,x
        sta wpn_dx
        lda it_spr,y
        clc
        adc e_frame,x
        sec
        sbc #WPN_FIRST
        cmp #WPN_N
        bcs hd_none
        ldy e_dir,x
        bpl hd_3
        adc #WPN_N
hd_3    adc #2*HERO_N
        cmp wpn_now
        beq hd_r
        sta wpn_now
        jsr hd_get
        ldy #31
hd_d    lda (ip),y
        sta hs2,y
        dey
        bpl hd_d
        jmp bank_back
hd_none ldy wpn_now
        beq hd_r
        ldy #0
        sty wpn_now
        tya
        ldy #31
hd_n    sta hs2,y
        dey
        bpl hd_n
hd_r    rts
; ip = picture A of the bank with the hero
hd_get  sta ip
        lda #0
        sta ip+1
        ldy #5
hd_g    asl ip
        rol ip+1
        dey
        bne hd_g
        lda ip+1
        ora #$a0
        sta ip+1
        lda #BANK_HERO
        sta hwb
        sta CART+BANK_HERO
        rts
times8a asl
        asl
        asl
        rts
hd_i    dta 0
hero_x  dta 0
hero_y  dta 0
hero_fl dta 0
wpn_dx  dta 0
hero_now dta $ff
wpn_now dta $ff
hs0     :32 dta 0
hs2     :32 dta 0

; ---------------------------------------------------------- particles
draw_particles
        ldx #MAXPART-1
dp_l    lda pa_life,x
        beq dp_n
        stx dp_i
        lda #DOT
        sta sb
        lda pa_xl,x
        and #6
        sta adx
        lda pa_xh,x
        lsr
        bne dp_n
        lda pa_xl,x
        ror
        lsr
        lsr
        sec
        sbc cx
        cmp #GW
        bcs dp_n
        sta acol
        lda pa_yl,x
        and #7
        asl
        sta ady
        lda pa_yl,x
        lsr
        lsr
        lsr
        sec
        sbc cy
        cmp #GH
        bcs dp_n
        sta arow
        ldy pa_c,x              ; red and yellow ones in the accent colour
        lda #0
        sta sf
        lda #$aa
        cpy #PC_BOLT
        beq dp_acc
        cpy #PC_SINGLE
        bcc dp_go
dp_acc  lda #F_ACC
        sta sf
        lda #$ff
dp_go   sta si
        jsr piece
        ldx dp_i
dp_n    dex
        bpl dp_l
        rts
dp_i    dta 0

; ---------------------------------------------------------- floaters: short ones over the head,
; words in the message line (src/vwin.asm takes long_fl)
draw_floaters
        ldx #0
df_l    stx df_i
        lda fl_on,x
        jeq df_n
        lda fl_dly,x
        jne df_n
        txa
        asl
        asl
        asl
        asl
        clc
        adc #<fl_str
        sta sp
        lda #>fl_str
        adc #0
        sta sp+1
        ldy #0
df_w    lda (sp),y
        cmp #$ff
        beq df_wd
        iny
        cpy #6
        bne df_w
df_wd   cpy #5
        jcs df_n
        tya
        jeq df_n
        asl
        sta df_hw               ; half the width
        lda fl_oyh,x
        sta df_oy
        ldy fl_c,x              ; damage and bad news in the accent colour
        lda #0
        cpy #8
        bne df_c
        lda #F_ACC
df_c    sta sf
        ldy fl_e,x
        tya
        tax
        lda e_tx,x
        sec
        sbc cx
        cmp #GW
        jcs df_n
        jsr times8a
        clc
        adc #4
        sec
        sbc df_hw
        sta df_px
        lda e_ty,x
        sec
        sbc cy
        cmp #GH
        jcs df_n
        asl
        asl
        asl
        sta df_py
        lda df_oy               ; y = -4 + oy, in lines
        sec
        sbc #4
        clc
        adc df_py
        jmi df_n
        asl                     ; (up to 192 lines)
        sta df_py
        cmp #GH*16
        jcs df_n
        lda sf                  ; the accent colour would repaint a wall behind the number
        beq df_cl
        jsr df_wall
        bcc df_cl
        lda #0
        sta sf
df_cl   lda #0
        sta df_k
df_g    ldy df_k
        lda (sp),y
        cmp #$ff
        beq df_n
        sta si
        lda sf
        beq df_g1
        lda si
        ora #$80
        sta si
df_g1   lda #BANK_GLYPH
        ldy si
        bpl df_g2
        lda #BANK_GLYPH+1
df_g2   sta sb
        lda si
        and #$7f
        sta si
        lda df_px
        pha
        and #6
        sta adx
        pla
        lsr
        lsr
        lsr
        sta acol
        lda df_py
        and #14
        sta ady
        lda df_py
        lsr
        lsr
        lsr
        lsr
        sta arow
        jsr place
        lda df_px
        clc
        adc #4
        sta df_px
        inc df_k
        bne df_g
df_n    ldx df_i
        inx
        cpx #MAXFLT
        jne df_l
        rts
; C=1: one of the fields behind the number at df_px, df_py is a wall
df_wall lda df_py
        lsr
        lsr
        lsr
        lsr
        clc
        adc cy
        tax
        jsr df_wrow
        bcs df_wr
        lda df_py
        and #15
        beq df_wno
        inx
df_wrow lda row_lo,x
        sta tp
        lda row_hi,x
        sta tp+1
        lda df_px
        clc
        adc df_hw
        adc df_hw
        sbc #0                  ; its last point (C=0)
        lsr
        lsr
        lsr
        clc
        adc cx
        sta df_k
        lda df_px
        lsr
        lsr
        lsr
        clc
        adc cx
        tay
df_wl   lda (tp),y
        sec
        sbc #48
        cmp #16
        bcc df_wyes
        cpy df_k
        iny
        bcc df_wl
df_wno  clc
df_wr   rts
df_wyes sec
        rts
df_i    dta 0
df_hw   dta 0
df_oy   dta 0
df_px   dta 0
df_py   dta 0
df_k    dta 0

; ---------------------------------------------------------- a new floor
make_new_level
        jsr entry_dark      ; black, and a word that the floor is coming
        jsr load_lair
mnl_aga jsr free_entities
        jsr mnl_clean
        jsr fog_reset
        ; rooms = base + per_floor * level
        lda #P_ROOMS_BASE
        jsr level_of
mnl_r1  clc
        adc #P_ROOMS_PER_FLOOR
        dex
        bne mnl_r1
        cmp #MAXROOM-6
        bcc mnl_r2
        lda #MAXROOM-6
mnl_r2  sta num_rooms
        jsr generate_level
        lda ent_n               ; no room left for somebody, perhaps for the one with the key:
        cmp #MAXENT             ; another floor
        bcs mnl_aga
        lda pl_depth
        jsr entry_show      ; the picture of the floor
        jsr slots_reset         ; (it has used their memory)
        lda #0
        sta ticks
        sta j_edge              ; (pushes while the floor was made)
        sta j_fedge
        jmp mnl_here

; the pictures of the fields of this floor
load_lair
        lda pl_depth
        clc
        adc #BANK_LAIR-1
        cmp lair
        beq ll_r
        sta lair
ll_r    ldy pl_depth            ; fields that look the same: 128 bytes each floor
        dey
        tya
        lsr
        ora #$a8
        sta ip+1
        lda #0
        ror
        sta ip
        lda #BANK_SHAD
        sta hwb
        sta CART+BANK_SHAD
        ldy #127
ll_s    lda (ip),y
        sta same_as,y
        dey
        bpl ll_s
        jsr bank_back
        jmp lair_colours
