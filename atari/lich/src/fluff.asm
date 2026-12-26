; ------------------------------------------------------------------
; Texts kept in VRAM, and the junk items (type 2) that show them.
; $34000/$36000: window pages of 512 bytes, 12 rows of 32 glyphs, the
; row count at +384.  $35000: junk lines, 64 bytes each (two rows).
; ------------------------------------------------------------------
pg_n    dta 0

; copy page A of VRAM bank X into the inventory text RAM (free while the
; backpack is closed); its row count -> pg_n
page_load
        pha
        txa
        pha
        jsr memo_flush
        pla
        jsr set_bank
        pla
        asl
        adc #>MEMW
        sta ptr+1
        lda #0
        sta ptr
        tay
pgl_1   lda (ptr),y
        sta inv_text,y
        iny
        bne pgl_1
        inc ptr+1
pgl_2   lda (ptr),y
        sta inv_text+256,y
        iny
        bpl pgl_2
        lda (ptr),y
        sta pg_n
fl_bank lda bcb_bank
        jmp set_bank

; sp -> row A of the loaded page
page_line
        asl
        asl
        asl
        asl
        asl                 ; C = bit 8 (rows 8..11)
        php
        clc
        adc #<inv_text
        sta sp
        lda #>inv_text
        adc #0
        plp
        adc #0
        sta sp+1
        rts

; load page A of bank $36 and add its rows to window w_i
page_window
        ldx #$36
        jsr page_load
page_lines
        lda #0
        sta pg_i
pgw_l   lda pg_i
        cmp pg_n
        bcs pgw_r
        jsr page_line
        jsr win_line
        inc pg_i
        bne pgw_l
pgw_r   rts
pg_i    dta 0

; alert with the one or two rows of VRAM line A
fluff_alert
        sta jk_line
        lda #0
        sta sa_hdr
        sta jk_i
        ldx #24
        jsr win_new
        lda #90
        sta sa_life
fla_l   jsr sb_clear
        lda #$35
        jsr set_bank
        lda jk_line         ; sp = window + line*64 + row*32
        lsr
        lsr
        ora #>MEMW
        sta sp+1
        lda jk_line
        lsr
        ror
        ror
        and #$c0
        ldx jk_i
        beq fla_r
        ora #$20
fla_r   sta sp
        jsr sb_str
        jsr fl_bank
        lda sb_n
        beq fla_n
        lda jk_i
        jsr win_linebuf
fla_n   inc jk_i
        lda jk_i
        cmp #2
        bne fla_l
        jsr sa_fin
        lda #20             ; after the menus have closed
        sta wn_dly,x
        rts

; run routine X (OV_...) of src/quest.asm with the VBXE window closed
OV_ROOMS = 0
OV_CAST = 3
OV_BUMP = 6
OV_GATE = 9
OV_PICK = 12
OV_MAGE = 15
OV_JUNK = 18
OV_TILE = 21
OV_FIX = 24
ovl     stx ov_j+1
        jsr ov_shut
ov_j    jsr $9000
        php
        jsr fl_bank
        plp
        rts

; verse page A -> inventory text RAM; called with the window closed, and it is
; closed again on return.  VRAM $2a000: two bytes per page, its place in the
; window (from $a000 on: in bank $35, $1000 lower), then the pages.
VERSES  = $2a
verse_page
        pha
        jsr memo_flush
        ldx #VERSES
        jsr vp_bank
        pla
        asl
        tay
        lda MEMW,y
        sta ptr
        lda MEMW+1,y
        cmp #$a0
        bcc vp_1
        sbc #$10
        ldx #$35
        jsr vp_bank
vp_1    sta ptr+1
        ldy #0
vp_l    lda (ptr),y
        sta inv_text,y
        iny
        bne vp_l
ov_shut ldy #VB_BANK
        lda #0
        sta (vb),y
        rts
vp_bank pha                     ; bank X, keeps A
        txa
        jsr set_bank
        pla
        rts

; the colours of the portraits (entries 32..63) and event pictures (176..207)
pics_pal
        lda #$0d
        jsr set_bank
        ldy #VB_PSEL
        lda #1
        sta (vb),y
        ldx #0
        lda #32
        jsr pp_col
        lda #176
        jsr pp_col
        jmp fl_bank
pp_col  ldy #VB_CSEL
        sta (vb),y
pp_l    ldy #VB_CR
pp_3    lda MEMW+$f00,x
        sta (vb),y
        inx
        iny
        cpy #VB_CR+3
        bne pp_3
        cpx #96
        beq pp_r
        cpx #192
        bne pp_l
pp_r    rts

; picture A (event 8..15) stands on the newest window
pic_on  sta talk_face
        ldx w_i
        stx talk_w
        rts

; one pot broken (A = 1) or monster killed (A = 2)
q_tick  cmp q_kind
        bne qt_r
        lda q_cnt
        beq qt_r
        dec q_cnt
        bne qt_r
        lda q_st
        cmp #2
        bne qt_r
        mwa #s_q_ready sp
        lda #0
        ldx #70
        jsr show_alert_str
        lda #40
        ldx w_i
        sta wn_dly,x
qt_r    rts
q_st    dta 0
q_kind  dta 0               ; 1 pots, 2 monsters, 3 junk, 4 food, 5 a rhyme, 6 a thing a monster has
q_cnt   dta 0
q_npc   dta 0
q_key   dta 0               ; the hero holds this floor's key
q_trait dta 0               ; 3: the next found item is blessed
talk_w  dta $ff             ; window with a portrait on top
talk_face dta 0               ; 0..7 characters, 8..15 events, 16.. visitors
vis_n   dta 0               ; visitor on this floor (1..3), where and how far
vis_x   dta 0
vis_y   dta 0
vis_st  dta 0               ; 0 not met, 1 asked, $80 paid

; use the junk in slot X: it is gone, and one of its four effects happens
junk_use
        ldy it_id,x
        sty jk_id
        lda iname_lo,y      ; (it may be what kills the hero)
        sta hit_name
        lda iname_hi,y
        sta hit_name+1
        lda #1
        jsr discard_item
        lda floater_delay
        clc
        adc #20
        sta floater_delay
        lda #30
        sta sleep
        lda #4
        jsr intrnd
        sta tmp
        lda jk_id
        asl
        asl
        ora tmp
        tay
        lda fx_tab,y
        sta jk_fx
        beq jk_nil
        tax
        lda fx_snd-1,x
        jsr sfx
        ldx jk_fx
        jsr fx_run
        bcs jk_nil          ; it could not happen
        lda #2
        jsr intrnd
        clc
        adc jk_fx
        adc jk_fx
        sec
        sbc #2
        jmp fluff_alert
jk_nil  lda #37
        jsr sfx
        ldy jk_id
        lda i_line,y
        jmp fluff_alert
jk_id   dta 0
jk_fx   dta 0
jk_i    dta 0
jk_line dta 0

; effect X (1..12, LD.JUNK_EFFECTS): C=1 when it could not happen
fx_run  lda fx_hi-1,x
        pha
        lda fx_lo-1,x
        pha
        ldx pl
        rts
fx_lo   dta <(fx_heal-1),<(fx_hurt-1),<(fx_poison-1),<(fx_dizzy-1),<(fx_freeze-1),<(fx_blind-1)
        dta <(fx_forget-1),<(fx_xp-1),<(fx_maxhp-1),<(fx_hop-1),<(fx_monster-1),<(fx_food-1)
fx_hi   dta >(fx_heal-1),>(fx_hurt-1),>(fx_poison-1),>(fx_dizzy-1),>(fx_freeze-1),>(fx_blind-1)
        dta >(fx_forget-1),>(fx_xp-1),>(fx_maxhp-1),>(fx_hop-1),>(fx_monster-1),>(fx_food-1)
fx_snd  dta 43,44,44,44,44,44,42,45,45,63,57,43

fx_heal lda #3
        dta $2c
fx_hurt lda #$ff
        stx chp_de
        ldy #$ff
        sty chp_se
        jsr change_hp
        clc
        rts
fx_poison
        lda e_pois,x
        clc
        adc #3
        sta e_pois,x
        clc
        rts
fx_dizzy
        lda #4
        sta e_conf,x
        clc
        rts
fx_freeze
        lda #3
        sta e_para,x
        clc
        rts
fx_blind
        lda #P_BLIND_TURNS
        sta pl_blind
        clc
        rts
fx_forget
        jsr forget_map
        clc
        rts
fx_xp   lda #2
        jsr give_xp
        clc
        rts
fx_maxhp
        inc e_hpmax,x
        inc e_hp,x
        clc
        rts
fx_hop  lda e_logic,x       ; (blink makes its user chase)
        pha
        jsr blink
        ldx pl
        pla
        sta e_logic,x
        jsr update_fog
        clc
        rts
; the first monster of the pots, on a free neighbouring tile
fx_monster
        lda #P_POT_MOB_A
fx_mob  sta fxm_id              ; monster A appears beside the hero
        lda #4
        sta jk_i
fxm_l   ldx pl
        ldy jk_i
        lda e_tx,x
        clc
        adc dirx,y
        sta a0
        lda e_ty,x
        clc
        adc diry,y
        sta a1
        ldy a0
        ldx a1
        jsr walk_move
        bcs fxm_ok
        dec jk_i
        bne fxm_l
fx_no   sec
        rts
fxm_ok  lda fxm_id
        jsr make_mob
        bcs fx_no
        jsr addhash
        clc
        rts
fxm_id  = $1e83                 ; (after itp_vr in late.asm)
fx_food mwa #list_food sp
        lda #list_food_n
        jsr get_depth_item
        cmp #0
        beq fx_no
        ldx #0
        jsr make_item
        lda #1
        jsr give_item       ; the junk has left a free slot
        clc
        rts
