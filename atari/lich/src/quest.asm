; ------------------------------------------------------------------
; Missions, first part: placing the characters and their locked chambers
; (what they do is in people.asm).  This code lives in the RAM hidden under the VBXE
; window ($9000-$9fff), so they run with the window closed: call them with
; X = OV_... and jsr ovl.  Nothing called from here may touch the window
; (no blits, no set_bank).  The room generator lives here for its size.
;
; ------------------------------------------------------------------
        org $9000
ov_tab  jmp gl_gen_ov
        jmp quest_cast
        jmp quest_junk
        jmp auto_tile
        jmp wall_fix

; ---------------------------------------------------------- placing
; All rooms stand: once per floor, put the character somewhere open (with three
; pots, if pots are to be broken), and ask for the locked chamber (C=1).
quest_room
        lda q_st
        beq qr_1
        cmp #1                  ; some floors have a second chamber
        jne qr_no
        ldx pl_depth
        lda v2_of,x
        jeq qr_no
        lda v_n
        cmp #2
        jcs qr_no
        jcc qr_v1
qr_1    ldx pl_depth
        lda npc_of,x
        jeq qr_no
        sta q_npc
        tax
        lda npc_kind,x
        jeq qr_fail
        pha
        jsr find_open
        pla
        jcc qr_fail
        sta q_kind
        lda m_code+ID_NPC
        jsr mset
        ldx q_npc
        lda npc_goal,x
        sta q_cnt
        lda #1
        sta q_st
        lda #3
        jsr intrnd
        sta q_var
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
        beq qr_g0
        pha
        jsr find_open
        pla
        bcc qr_g0
        sta vis_n
        sty vis_x
        stx vis_y
        lda m_code+ID_NPC
        jsr mset
qr_g0   lda q_kind              ; three gravestones instead of a chamber
        cmp #10
        bne qr_v1
        lda #2
        sta q_i
qr_g    jsr find_open
        bcc qr_g1
        tya
        ldy q_i
        sta gv_x,y
        txa
        sta gv_y,y
        lda gv_x,y
        tay
        lda m_code+ID_GRAVE
        jsr mset
qr_g1   dec q_i
        bpl qr_g
        .if !LOCKED_EXIT        ; (the chamber has the stairs: every floor needs one)
        clc
        rts
        .endif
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
        ldx v_n
        lda rcx
        sta v_x,x
        lda rcy
        sta v_y,x
        .if LOCKED_EXIT         ; the stairs, in the corner that no guard takes;
        cpx #0                  ; no door comes beside them
        bne vf_ex
        ldy rcx
        iny
        ldx rcy
        dex
        lda #P_TILE_EXIT
        jsr mset
vf_ex   ldx v_n
        .endif
        inc v_n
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
        sbc fl_lev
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
        lda vis_n
        clc
        adc #12
        bne qc_who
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
qc_pic  lda q_npc
qc_who  tay                     ; 1..12 characters, 13..17 visitors
        lda who_fb,y
        sta e_fbase,x
        lda who_pg,y
        sta e_pg,x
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
gl_tr_d lda fl_lev
        cmp #P_SHRINE_FROM
        bcc gl_sh
        lda #RT_SHRINE
        jsr pool_add
gl_sh   lda fl_lev
        cmp #P_SMITHY_FROM
        bcc gl_sm
        lda #RT_SMITHY
        jsr pool_add
gl_sm   lda fl_lev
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
        .if LOCKED_EXIT         ; the open way down is gone, now that the chamber stands
        lda v_n
        beq gl_placed
        ldy ex_x
        ldx ex_y
        lda #T_FLOOR
        jsr mset
        .endif
gl_placed
        ; An empty enabled roster must not loop forever while filling the budget.
        ldy #2
gl_check
        lda m_prop,y
        bne gl_check_next
        lda m_enabled,y
        beq gl_check_next
        lda m_depth,y
        cmp fl_lev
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
ex_x    = door_tile+1           ; the open stairs (LOCKED_EXIT)
ex_y    = ex_x+1
door_x  = $1ea0                 ; 16 each, low RAM zeroed by clear_ram
door_y  = door_x+16


        icl 'rooms.asm'
        icl '../gen/quests.asm'
        .if * > $a000
        .error "missions overflow the RAM under the window"
        .endif
        .print "rooms end at ", *
