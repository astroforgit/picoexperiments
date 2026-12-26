; ------------------------------------------------------------------
; Missions: characters who speak in verse, their gifts and the locked
; chamber.  This code and its texts live in the RAM hidden under the VBXE
; window ($9000-$9fff), so they run with the window closed: call them with
; X = OV_... and jsr ovl.  Nothing called from here may touch the window
; (no blits, no set_bank).  The room generator lives here for its size.
;
; q_st: 0 none, 1 not met, 2 asked, 3 paid, $80 no room for a mission
; ------------------------------------------------------------------
        org $9000
ov_tab  jmp gl_gen_ov
        jmp quest_cast
        jmp quest_bump
        jmp quest_gate
        jmp quest_pick
        jmp quest_mage
        jmp quest_junk

; ---------------------------------------------------------- placing
; All rooms stand: once per floor, put the character somewhere open (with three
; pots, if pots are to be broken), and ask for the locked chamber (C=1).
quest_room
        lda q_st
        jne qr_no
        ldx pl_depth
        lda npc_of,x
        jeq qr_no
        sta q_npc
        tax
        lda npc_kind,x
        beq qr_fail
        pha
        jsr find_open
        pla
        bcc qr_fail
        sta q_kind
        lda m_code+ID_NPC
        jsr mset
        ldx q_npc
        lda npc_goal,x
        sta q_cnt
        lda #1
        sta q_st
        lda #3
        sta q_i
        lda q_kind              ; who wants pots broken or junk brings some pots
        cmp #1
        beq qr_pot
        cmp #3
        bne qr_v
qr_pot  lda #128            ; any floor tile: pots can always be broken
        jsr intrnd
        tay
        lda #32
        jsr intrnd
        tax
        jsr mget
        jsr is_floor
        bne qr_pot
        stx q_x
        jsr pot_code        ; (keeps Y)
        ldx q_x
        jsr mset
        dec q_i
        bne qr_pot
qr_v    ldx pl_depth            ; a visitor stands somewhere open too
        lda vis_of,x
        beq qr_v1
        pha
        jsr find_open
        pla
        bcc qr_v1
        sta vis_n
        sty vis_x
        stx vis_y
        lda m_code+ID_NPC
        jsr mset
qr_v1   lda #RT_VAULT
        jsr pool_add
        sec
        rts
qr_fail lda #$80
        sta q_st
qr_no   clc
        rts

; Y, X = a random floor tile with floor on all eight sides, so that filling
; it can never cut the floor in two.  C=0: none found.
find_open
        lda #8
        sta q_t+1
        lda #0
        sta q_t
fop_l    lda #126
        jsr intrnd
        tay
        lda #30
        jsr intrnd
        tax
        sty q_y
        stx q_x
        lda #3
        sta q_r
fop_r    lda #3
        sta q_c
fop_c    jsr mget
        jsr is_floor
        bne fop_n
        iny
        dec q_c
        bne fop_c
        ldy q_y
        inx
        dec q_r
        bne fop_r
        iny
        ldx q_x
        inx
        stx q_x
        sec
        rts
fop_n    inc q_t
        bne fop_l
        dec q_t+1
        bne fop_l
        clc
        rts
q_x     = $1ec0                 ; low RAM zeroed by clear_ram
q_y     = q_x+1
q_r     = q_y+1
q_c     = q_r+1
q_t     = q_c+1                 ; 2 bytes
q_i     = q_t+2

; the chamber: a chest in the middle, and guards in the corners.  They are
; monsters of this floor or the next one, so the treasure has its price.
vault_fill
        lda m_code+5
        jsr rset
        ldx #0
        ldy #2
vf_l    lda m_enabled,y
        beq vf_n
        lda m_prop,y
        bne vf_n
        lda m_depth,y
        sec
        sbc pl_depth
        cmp #2                  ; 0 or 1 floors deeper
        bcs vf_n
        lda m_code,y
        sta pm_list,x
        inx
vf_n    iny
        cpy #NENT+1
        bne vf_l
        stx q_c
        txa
        beq vf_r
        lda #P_VAULT_GUARDS
        sta q_i
vf_g    dec q_i
        bmi vf_r
        lda q_c
        jsr intrnd
        tax
        lda pm_list,x
        pha
        ldx q_i
        lda rcx
        clc
        adc vf_dx,x
        tay
        lda rcy
        clc
        adc vf_dy,x
        tax
        pla
        jsr mset
        jmp vf_g
vf_r    rts
vf_dx   dta $ff,1,1,$ff
vf_dy   dta $ff,1,$ff,1

; C=1: the collector still waits for junk and the bag holds none, so every
; empty box has some
quest_junk
        lda q_kind
        cmp #3
        bne qj_no
        lda q_st
        cmp #3
        beq qj_no
        ldx #7
qj_l    lda it_on,x
        beq qj_n
        lda it_type,x
        cmp #2
        beq qj_no
qj_n    dex
        bpl qj_l
        sec
        rts
qj_no   clc
        rts

; give the character on the map its own picture (a hand-made floor may
; hold one too: then the mission starts here, without a chamber)
quest_cast
        ldy #0
qc_l    cpy ent_n
        bcs qc_r
        ldx ent_list,y
        iny
        lda e_id,x
        cmp #ID_NPC
        bne qc_l
        sty q_i
        jsr is_vis
        bne qc_f
        ldy vis_n
        dey
        tya
        sta e_fbase,x
        lda #3
        bne qc_pg
qc_f    lda q_st
        bne qc_pic
        ldy pl_depth
        lda npc_of,y
        bne qc_1
        lda #1
qc_1    sta q_npc
        tay
        lda npc_kind,y
        beq qc_nx
        sta q_kind
        lda npc_goal,y
        sta q_cnt
        lda #1
        sta q_st
qc_pic  ldy q_npc
        dey
        tya
        sta e_fbase,x
        lda #2
qc_pg   sta e_pg,x
qc_nx   ldy q_i
        bne qc_l
qc_r    rts

; Z=1 when entity X is the visitor
is_vis  lda vis_n
        beq iv_no
        lda e_tx,x
        cmp vis_x
        bne iv_r
        lda e_ty,x
        cmp vis_y
iv_r    rts
iv_no   lda #1
        rts

; ---------------------------------------------------------- talking
; the hero bumps into the character; talking takes no turn (C=0)
quest_bump
        ldx pl              ; staggering into somebody is no conversation
        lda e_conf,x
        beq qb_go
        sec
        rts
qb_go   ldx in_e
        jsr is_vis
        jeq visit
        lda q_st
        jeq qb_r
        cmp #3
        jeq qb_thx
        cmp #2
        beq qb_2
        lda #2
        sta q_st
        lda q_kind          ; (pots and monsters may be done already)
        cmp #6
        beq qb_mob
        cmp #3
        bcs qb_ask
qb_2    lda q_kind
        cmp #3
        bcs qb_f
        lda q_cnt
        beq quest_pay
        bne qb_ask
qb_f    cmp #5
        beq qb_ask
        bcs qb_fet
        ldy #0              ; junk (3, type 2) or food (4, type 0)
        cmp #3
        bne qb_ty
        ldy #2
qb_ty   sty q_c
        ldx #0
qb_l    lda it_on,x
        beq qb_n
        lda it_type,x
        cmp q_c
        beq qb_take
qb_n    inx
        cpx #8
        bne qb_l
        jmp qb_ask
qb_fet  ldx #7                  ; the thing that a monster has swallowed
qb_fl   lda it_on,x
        beq qb_fn
        lda it_id,x
        cmp #ITEM_FETCH
        beq qb_take
qb_fn   dex
        bpl qb_fl
qb_mob  ldy ent_n               ; no such monster lives here: it comes
qb_ml   dey
        bmi qb_new
        ldx ent_list,y
        lda e_id,x
        cmp #ID_FETCH
        bne qb_ml
        lda e_hp,x
        beq qb_ml
        bpl qb_ask
        bmi qb_ml
qb_new  jsr let_loose
qb_ask  lda q_npc
        asl
        jsr talk
        jmp qb_r
qb_take lda #1
        jsr discard_item
quest_pay
        lda #3
        sta q_st
        lda #1
        sta q_key
        lda #45
        jsr sfx
        jsr qb_thx
        ldy q_npc
        ldx npc_gift,y
        beq qb_r
        jsr fx_run
        jmp qb_r
qb_thx  lda q_npc
        asl
        ora #1
        jsr talk
qb_r    clc
        rts

; monster ID_FETCH appears
let_loose
        lda #4                  ; anywhere out of sight, but not in the locked
        sta q_t+1               ; chamber (its middle is rcx, rcy: it was built last)
        lda #0
        sta q_t
qbn_l   lda #128
        jsr intrnd
        sta a0
        lda #32
        jsr intrnd
        sta a1
        sec
        sbc rcy
        clc
        adc #2
        cmp #5
        bcs qbn_o
        lda a0
        sbc rcx                 ; (C = 0: one less)
        clc
        adc #3
        cmp #5
        bcc qbn_n
qbn_o   ldy a0
        ldx a1
        jsr fog_get
        tay                     ; (the flags are those of X)
        beq qbn_n
        ldy a0
        jsr mget
        jsr is_floor
        bne qbn_n
        jsr walk_move
        lda #ID_FETCH
        sta fxm_id
        bcc qbn_n
        jsr fxm_ok
        jmp qbn_s
qbn_n   inc q_t
        bne qbn_l
        dec q_t+1
        bne qbn_l
        lda #ID_FETCH           ; no such place: beside the hero
        jsr fx_mob
qbn_s   lda #57
        jmp sfx

; Visitors trade once: the first gives junk for food, the second names an
; unknown thing for food and a turn (C=1), the third gives a turnip for a
; pan that is not in use.
visit   lda vis_st
        bmi vi_thx
        bne vi_try
        inc vis_st
vi_ask  lda #0
        dta $2c
vi_thx  lda #1
        jsr vi_talk
        clc
        rts
vi_try  ldx #$ff
        stx q_c
        ldx #7
        ldy vis_n
        cpy #2
        bcc vi_f
        beq vi_u
vi_pan  lda it_on,x
        beq vi_pn
        lda it_id,x
        cmp #VIS_PAN
        bne vi_pn
        lda it_eq,x
        beq vi_take
vi_pn   dex
        bpl vi_pan
        bmi vi_ask
vi_u    lda it_on,x             ; something unknown...
        beq vi_un
        lda it_idf,x
        bne vi_un
        stx q_c
        lda it_type,x           ; (better no food: that may be needed to pay)
        bne vi_uf
vi_un   dex
        bpl vi_u
        ldx q_c
        bmi vi_ask
vi_uf   ldx #7
vi_f    lda it_on,x             ; ...and other food
        beq vi_fn
        lda it_type,x
        bne vi_fn
        cpx q_c
        bne vi_take
vi_fn   dex
        bpl vi_f
        bmi vi_ask
vi_take lda #1
        jsr discard_item
        lda #$80
        sta vis_st
        ldy vis_n
        lda vis_gift,y
        beq vi_name
        ldx #0
        jsr make_item
        lda #1
        jsr give_item
        sty q_c
vi_name ldx q_c
        lda #1
        sta it_idf,x
        lda #45
        jsr sfx
        lda #1
        jsr vi_talk
        jsr sb_clear
        ldy q_c
        jsr sb_item_name
        ldy vis_n
        lda vis_hdr,y
        ldx #100
        jsr show_alert_sb
        ldx w_i                 ; below the verses
        lda #101
        sta wn_yh,x
        lda vis_n
        cmp #2
        beq vi_r
        clc
vi_r    rts
vis_hdr dta 0,5,3,5
vi_talk ldx q_c
        stx vi_c
        sta q_c
        lda vis_n
        asl
        adc q_c
        sbc #1                  ; (C=0: page = 2n + part - 2)
        jsr vis_page
        lda vis_n
        clc
        adc #15
        sta q_pic
        lda #0
        sta q_c
        jsr tk_go
        lda vi_c
        sta q_c
        rts
vi_c    dta 0
q_pic   dta 0

; the last floor starts with the wizard's greeting
quest_mage
        ldx pl_depth
        lda npc_of,x
        jeq qb_r
        ldy q_st
        bpl qm_1
        ldy #0
qm_1    cpy #0
        jne qb_r
        sta q_npc
        tay
        lda npc_kind,y
        jne qb_r
        jeq qb_ask

; talk(A = page: character*2, +1 for the thanks): copy the packed page (row
; count, rows ending in $ff) into the inventory text RAM and show it with
; the portrait on top; a rhyme adds a menu of three answers below
talk    sta q_c
        tay
        lda qp_lo,y
        sta ptr2
        lda qp_hi,y
        sta ptr2+1
        jsr memo_flush
        ldy #0
tk_cp   lda (ptr2),y
        sta inv_text,y
        iny
        bne tk_cp
        ldx q_npc
        dex
        stx q_pic
tk_go   mwa #(inv_text+1) sp
        ldy q_c
        ldx #46
        lda qp_opt,y
        beq tk_y
        ldx #39
tk_y    lda #4
        jsr win_new
        lda inv_text
        jsr tk_rows
        ldx w_i
        stx talk_w
        lda q_pic
        sta talk_face
        ldy q_c
        lda qp_opt,y
        jeq add_modal       ; (A = 0: nothing special when it closes)
        stx q_i
        lda wn_yh,x
        sec                 ; one row of air
        adc wn_hh,x
        tax
        lda #4
        jsr win_new
        lda #3
        jsr tk_rows
        lda #0
        jsr add_modal
        ldx w_i
        lda #3
        sta wn_sel,x
        lda #1
        sta wn_cur,x
        lda q_i
        sta wn_head,x
        rts
; add A rows from sp on to window w_i and finish it; sp -> the next row
tk_rows sta q_r
tk_l    jsr win_line
        ldy #0
tk_e    lda (sp),y
        iny
        cmp #$ff
        bne tk_e
        tya
        clc
        adc sp
        sta sp
        bcc tk_n
        inc sp+1
tk_n    dec q_r
        bne tk_l
        lda #120
        jmp win_finish

; an answer was chosen
quest_pick
        ldx modal_top
        lda wn_cur,x
        pha
        jsr close_modal_top
        pla
        ldy q_npc
        cmp npc_ans,y
        jeq quest_pay
        ldx pl
        lda #4
        sta e_conf,x
        lda #44
        jsr sfx
        mwa #s_q_wrong sp
qp_say  lda #0
        ldx #70
        jmp show_alert_str

; a gate in the way: X = in_e
quest_gate
        lda q_key
        beq qg_no
        ldx in_e
        jsr delhash
        jsr ent_del
        lda #61
        jsr sfx
        lda q_trait
        bne qg_y
        lda #3              ; what is found first in there is blessed
        sta q_trait
qg_y    sec
        rts
qg_no   lda #37
        jsr sfx
        mwa #s_q_locked sp
        jsr qp_say
        clc
        rts

; ---------------------------------------------------------- rooms
gl_gen_ov
        ; entry room
        lda #P_ENTRY_RND
        jsr intrnd
        clc
        adc #P_ENTRY_MIN
        sta u0
        lda #P_ENTRY_RND
        jsr intrnd
        clc
        adc #P_ENTRY_MIN
        sta u1
        lda #RT_ENTRY
        jsr make_room
        lda u0
        sta rm_w,x
        lda u1
        sta rm_h,x
        lda #RT_STORAGE
        jsr make_room
        ; for i=#rooms,size-1
        lda #2
        sta lp
gl_more lda lp
        cmp num_rooms
        bcs gl_rd
        lda #>P_STORAGE_CHANCE
        ldx #<P_STORAGE_CHANCE
        jsr chance
        lda #RT_NA
        bcc gl_na
        lda #RT_STORAGE
gl_na   jsr make_room
        inc lp
        jmp gl_more
gl_rd   ; room pool
        lda #RT_EXIT
        ldx pl_depth
        cpx #P_LAST_FLOOR
        bcc gl_ex
        lda #RT_BOSS
gl_ex   jsr pool_add
        ldx pl_depth
        lda fl_treasure,x
        sta lp
gl_tr   lda lp
        beq gl_tr_d
        lda #RT_TREASURE
        jsr pool_add
        dec lp
        jmp gl_tr
gl_tr_d lda pl_depth
        cmp #P_SHRINE_FROM
        bcc gl_sh
        lda #RT_SHRINE
        jsr pool_add
gl_sh   lda pl_depth
        cmp #P_SMITHY_FROM
        bcc gl_sm
        lda #RT_SMITHY
        jsr pool_add
gl_sm   lda pl_depth
        cmp #P_POOL_FROM
        bcc gl_place
        lda #RT_POOL
        jsr pool_add
        ; place rooms until both lists are empty
gl_place
        lda n_rooms
        bne gl_p1
        lda n_pool
        beq gl_all
        lda rm_pool
        pha
        ldx #0
        jsr pool_del
        pla
        jsr make_room
gl_p1   lda #0
        sta lp
gl_iter lda lp
        cmp n_rooms
        bcs gl_place
        ldx lp
        lda #0
        sta pr_drop
        jsr place_room
        bcs gl_ok
        ; not placed: move it (a dropped room was already removed)
        lda pr_drop
        bne gl_iter
        ldx lp
        ; rnd_elem({1,2,2,2,3,4})
        jsr rnd16
        ldy #1
        cmp #P_MOVE_T1
        bcc gl_dir
        iny
        cmp #P_MOVE_T2
        bcc gl_dir
        iny
        cmp #P_MOVE_T3
        bcc gl_dir
        iny
gl_dir
        lda rm_x,x
        clc
        adc dirx,y
        sta rm_x,x
        lda rm_y,x
        clc
        adc diry,y
        sta rm_y,x
        inc lp
        jmp gl_iter
gl_ok   ldx lp
        jsr room_del
        jmp gl_iter
gl_all  jsr quest_room      ; the mission's chamber comes last
        bcs gl_place
gl_placed
        ; An empty enabled roster must not loop forever while filling the budget.
        ldy #2
gl_check
        lda m_prop,y
        bne gl_check_next
        lda m_enabled,y
        beq gl_check_next
        lda m_depth,y
        cmp pl_depth
        beq gl_mob1
        bcc gl_mob1
gl_check_next
        iny
        cpy #NENT+1
        bne gl_check
        jmp gl_mob1d
        ; mobs everywhere
gl_mob1 lda mobs_to_place
        cmp mobs_placed
        bcc gl_mob1d
        lda #128
        jsr intrnd
        tay
        lda #32
        jsr intrnd
        tax
        lda #0
        jsr place_mob
        jmp gl_mob1
gl_mob1d
        ldx #P_MIMIC_ID
        lda m_enabled,x
        beq gl_mob2d
        ; mimics: mobs_to_place = mobs_placed + depth - 3
        ldx pl_depth
        lda mobs_placed
        clc
        adc fl_mimic,x
        sta mobs_to_place
gl_mob2 lda mobs_to_place
        cmp mobs_placed
        bcc gl_mob2d
        lda #128
        jsr intrnd
        tay
        lda #32
        jsr intrnd
        sta tmp+7
        ldx #P_MIMIC_ID
        lda m_code,x
        ldx tmp+7
        jsr place_mob
        jmp gl_mob2
gl_mob2d
        rts

; add type A to room_pool
pool_add
        ldx n_pool
        sta rm_pool,x
        inc n_pool
        rts
; delete room_pool entry X
pool_del
pd_l    inx
        cpx n_pool
        bcs pd_d
        lda rm_pool,x
        sta rm_pool-1,x
        jmp pd_l
pd_d    dec n_pool
        rts

; make_room(type A) -> X = new room
make_room
        sta tmp+7
        ldx n_rooms
        stx tmp+6
        lda #12
        sta rm_x,x
        sta rm_y,x
        lda #P_ROOM_W_RND
        jsr intrnd
        clc
        adc #P_ROOM_W_MIN
        sta rm_w,x
        lda #P_ROOM_H_RND
        jsr intrnd
        clc
        adc #P_ROOM_H_MIN
        sta rm_h,x
        lda #0
        sta rm_oob,x
        lda tmp+7
        sta rm_typ,x
        lda #P_NFLOORW
        jsr intrnd
        tay
        lda floor_weights,y
        sta rm_flr,x
        lda tmp+7
        cmp #RT_BOSS
        bne mr_1
        lda #P_BOSS_W
        sta rm_w,x
        lda #P_BOSS_H
        sta rm_h,x
mr_1    lda tmp+7
        cmp #RT_VAULT
        bne mr_2
        lda #5
        sta rm_w,x
        sta rm_h,x
mr_2    inc n_rooms
        rts


; doors on the wall a0,a1 .. a2,a3; dc += candidates, one door placed
door_side
        lda #0
        sta nd
        lda a0
        cmp a2
        bne ds_h
        ; vertical wall: neighbours left/right, door tile T_DOORV
        lda m_code+8        ; vertical door
        sta door_tile
ds_vl   ldy a0
        iny
        ldx a1
        jsr mget
        jsr is_floor
        bne ds_vn
        ldy a0
        dey
        ldx a1
        jsr mget
        jsr is_floor
        bne ds_vn
        ldx nd
        lda a0
        sta door_x,x
        lda a1
        sta door_y,x
        inc nd
ds_vn   lda a1
        cmp a3
        beq ds_done
        inc a1
        jmp ds_vl
ds_h    lda m_code+7    ; horizontal door
        sta door_tile
ds_hl   ldy a0
        ldx a1
        inx
        jsr mget
        jsr is_floor
        bne ds_hn
        ldy a0
        ldx a1
        dex
        jsr mget
        jsr is_floor
        bne ds_hn
        ldx nd
        lda a0
        sta door_x,x
        lda a1
        sta door_y,x
        inc nd
ds_hn   lda a0
        cmp a2
        beq ds_done
        inc a0
        jmp ds_hl
ds_done lda dc
        clc
        adc nd
        sta dc
        ; place_a_door
        lda nd
        beq ds_ret
        jsr intrnd
        tax
        lda door_x,x
        pha
        lda door_y,x
        pha
        ldx u7
        lda rm_typ,x
        cmp #RT_VAULT
        bne ds_open
        ldx #10             ; every way into the chamber is a gate
        lda door_tile
        cmp m_code+8
        bne ds_g
        ldx #12
ds_g    lda m_code,x
        bne ds_t
ds_open lda #>P_DOOR_CHANCE
        ldx #<P_DOOR_CHANCE
        jsr chance
        lda door_tile
        bcs ds_t
        lda #T_FLOOR
ds_t    sta tmp+7
        pla
        tax
        pla
        tay
        lda tmp+7
        jmp mset
ds_ret  rts
nd      = q_i+1
door_tile = nd+1
door_x  = $1ea0                 ; 16 each, low RAM zeroed by clear_ram
door_y  = door_x+16


        icl '../gen/quests.asm'
        .if * > $a000
        .error "missions overflow the RAM under the window"
        .endif
        .print "missions end at ", *
