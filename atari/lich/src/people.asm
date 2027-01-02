; ------------------------------------------------------------------
; Missions, second part: what the characters say and do.  This code runs in the
; VBXE window from VRAM bank $29: call it with X = OV_... and jsr ovl.  Nothing
; called from here may touch the window (no blits, no set_bank; verse_page
; gives it back).
; ------------------------------------------------------------------
        org $9000,$a000
ov2_tab jmp quest_bump
        jmp quest_gate
        jmp quest_pick
        jmp quest_mage
        jmp quest_turn
        jmp quest_down
        jmp quest_kiss
        jmp quest_stairs

; Z=1 when entity X is the visitor
is_guest
        lda vis_n
        beq iv2_no
        lda e_tx,x
        cmp vis_x
        bne iv2_r
        lda e_ty,x
        cmp vis_y
iv2_r   rts
iv2_no  lda #1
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
        lda e_id,x
        cmp #ID_GRAVE
        jeq grave
        jsr is_guest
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
        jeq qb_mob
        cmp #7
        beq qb_race
        cmp #9
        beq qb_run
        cmp #3
        jcs qb_ask
qb_2    lda q_kind
        cmp #3
        jcs qb_f
        lda q_cnt
        jeq quest_pay
        jne qb_none
qb_race lda #0                  ; back from the gate in time?
        ldx q_race
        sta q_race
        cpx #2
        jeq quest_pay
        sta q_t                 ; the way to the gate, there and back twice
        ldy ent_n
qb_rl   dey
        cpy #$ff                ; (there may be more than 128)
        beq qb_rd
        ldx ent_list,y
        lda e_id,x
        cmp #10
        beq qb_rg
        cmp #12
        bne qb_rl
qb_rg   sty q_i
        jsr far_from
        ldy q_i
        cmp q_t
        bcc qb_rl
        sta q_t
        bcs qb_rl
qb_rd   lda q_t
        cmp #46
        bcc qb_r1
        lda #45
qb_r1   asl
        asl
        adc #RACE_STEPS
        adc q_pat
        bcc qb_r2
        lda #250
qb_r2   sta q_cnt
        inc q_race
        jne qb_ask
; the thief runs: a monster stands where the character was
qb_run  ldx in_e
        lda e_tx,x
        sta a0
        lda e_ty,x
        sta a1
        jsr delhash
        jsr ent_del
        lda #ID_THIEF
        sta fxm_id
        jsr fxm_ok
        jmp qb_ask
qb_f    cmp #7
        beq qb_race
        cmp #8
        jcs qb_ask
        cmp #5
        jeq qb_ask
        jcs qb_fet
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
        jeq qb_take
qb_n    inx
        cpx #8
        bne qb_l
; nothing of the kind, or too few killed: if none is left on the floor outside
; the locked chambers either, the character is content with the good will
qb_none ldy ent_n
qb_nl   dey
        cpy #$ff                ; (there may be more than 128)
        jeq quest_pay
        ldx ent_list,y
        cpx pl
        beq qb_nl
        sty q_i
        lda q_kind
        cmp #3
        lda e_fl,x
        bcs qb_nb
        and #F_MOB              ; a living monster
        beq qb_nn
        lda e_hp,x
        beq qb_nn
        bpl qb_nv
        bmi qb_nn
qb_nb   and #F_USED             ; something to open
        bne qb_nn
        lda e_id,x
        ldy #qb_box_n-1
qb_nc   cmp qb_box,y
        beq qb_nv
        dey
        bpl qb_nc
        bmi qb_nn
qb_nv   lda e_tx,x
        sta a0
        lda e_ty,x
        sta a1
        ldx v_n
qb_nw   dex
        bmi qb_ask0
        jsr near_v
        bcc qb_nw
qb_nn   ldy q_i
        jmp qb_nl
qb_ask0 jmp qb_ask
qb_box  dta 4,6,18,21,56,57,58,59,60
qb_box_n = *-qb_box
qb_fet  ldx #7                  ; the thing that a monster has swallowed
qb_fl   lda it_on,x
        beq qb_fn
        lda it_id,x
        cmp #ITEM_FETCH
        jeq qb_take
qb_fn   dex
        bpl qb_fl
qb_mob  ldy ent_n               ; no such monster lives here: it comes
qb_ml   dey
        cpy #$ff                ; (there may be more than 128)
        beq qb_new
        ldx ent_list,y
        lda e_id,x
        cmp #ID_FETCH
        bne qb_ml
        lda e_hp,x
        beq qb_ml
        bmi qb_ml
        bpl qb_ask
qb_new  jsr let_loose
qb_ask  ldx q_kind              ; two heads and lost names: one of three riddles
        lda #VP_HEADS
        cpx #8
        beq qb_rid
        lda #VP_NAMES
        cpx #10
        beq qb_rid
        lda q_npc
        asl
        bne qb_say
qb_rid  clc
        adc q_var
qb_say  jsr talk
        jmp qb_r
qb_take lda #1
        jsr discard_item
quest_pay
        lda #3
        sta q_st
        ldx #0
        ldy q_kind
        cpy #10
        bne qp_key
        .if LOCKED_EXIT
        ldx #1                  ; (and one for the stairs)
        stx q_key
        .endif
        ldx #q_carry-q_key      ; (this one fits a gate upstairs)
qp_key  lda #1
        sta q_key,x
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
        sta q_t+1               ; chambers
        lda #0
        sta q_t
qbn_l   lda #128
        jsr intrnd
        sta a0
        lda #32
        jsr intrnd
        sta a1
        ldx v_n
qbn_v   dex
        bmi qbn_o
        jsr near_v
        bcs qbn_n
        bcc qbn_v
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
        lda vis_n
        cmp #5
        bne vi_ask
        ldx in_e                ; the moth will follow, and may be hurt
        lda e_fl,x
        ora #F_WALK
        sta e_fl,x
        lda #5
        sta e_hp,x
        sta e_hpmax,x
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
        jcc vi_f
        beq vi_u
        cpy #4
        beq vi_arm
        bcs vi_ask
vi_pan  lda it_on,x
        beq vi_pn
        lda it_id,x
        cmp #VIS_PAN
        bne vi_pn
        lda it_eq,x
        beq vi_take
vi_pn   dex
        bpl vi_pan
        jmi vi_ask
vi_arm  lda it_on,x             ; a weapon that rests
        beq vi_an
        lda it_type,x
        cmp #1
        bne vi_an
        lda it_eq,x
        beq vi_armd
vi_an   dex
        bpl vi_arm
        jmp vi_ask
vi_armd lda #1
        jsr discard_item
        lda #$80
        sta vis_st
        lda #1
        sta q_key2
        lda #45
        jsr sfx
        jmp vi_thx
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
        jmi vi_ask
vi_uf   ldx #7
vi_f    lda it_on,x             ; ...and other food
        beq vi_fn
        lda it_type,x
        bne vi_fn
        cpx q_c
        bne vi_take
vi_fn   dex
        bpl vi_f
        jmi vi_ask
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
        adc #VP_VISITORS-2
        jsr verse_page
        lda vis_n
        clc
        adc #15
        cmp #19
        bcc vi_p
        adc #$80+4-19-1         ; 4, 5: small pictures of the cartridge
vi_p    sta q_pic
        jsr tk_go
        lda vi_c
        sta q_c
        rts
vi_c    dta 0
q_pic   dta 0

; the last floor starts with the wizard's greeting
quest_mage
        lda q_st
        bmi qm_1
        bne qm_r
qm_1    ldy #NPC_MAGE
        beq qm_r
        sty q_npc
        tya
        asl
        jmp talk
qm_r    rts

; talk(A = page: character*2, +1 for the thanks): show the page (row count,
; rows ending in $ff) from the inventory text RAM with the portrait on top; a rhyme adds a menu of three answers below
talk    jsr verse_page
        ldx q_npc
        dex
        cpx #8
        bcc tk_p
        txa
        clc
        adc #$80-8
        tax
tk_p    stx q_pic
        lda #0
        sta q_ask
tk_go   mwa #(inv_text+1) sp
        ldx #46
        lda inv_text            ; bit 7: three answers follow
        bpl tk_y
        ldx #39
tk_y    lda #4
        jsr win_new
        lda inv_text
        and #$7f
        jsr tk_rows
        ldx w_i
        stx talk_w
        lda q_pic
        sta talk_face
        lda inv_text
        bmi tk_opt
        lda #0
        jmp add_modal           ; nothing special when it closes
tk_opt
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
        ldx q_ask
        beq qk_m
        cmp #2                  ; the stairs: 2 = up
        bne qk_r
        sta go_up
qk_r    rts
qk_m    ldy q_npc
        ldx q_kind
        cpx #8
        bcc qk_1
        cpx #10                 ; the riddles have answers of their own
        ldy q_var
        bcc qk_h
        iny
        iny
        iny
qk_h    cmp rid_ans,y
        jeq quest_pay
        ldy q_var               ; wrong: another one next time
        iny
        cpy #3
        bcc qk_2
        ldy #0
qk_2    sty q_var
        cpx #10
        bcs qk_n
        lda #P_POT_MOB_B
        jsr fx_mob
        lda #44
        jsr sfx
        mwa #s_heads_no sp
        jmp qp_say
qk_n    mwa #s_names_no sp
        jmp qk_diz
qk_1    cmp npc_ans,y
        jeq quest_pay
        mwa #s_q_wrong sp
qk_diz
        ldx pl
        lda #4
        sta e_conf,x
        lda #44
        jsr sfx
qp_say  lda #0
        ldx #70
        jmp show_alert_str

; a gate in the way: X = in_e
quest_gate
        ldx in_e
        lda e_tx,x
        sta a0
        lda e_ty,x
        sta a1
        lda #0
        sta q_c                 ; 1 = belongs to the second chamber
        lda v_n
        cmp #2
        bcc qg_1
        ldx #1
        jsr near_v
        rol q_c
qg_1    ldx #0
        jsr near_v
        bcs qg_2                ; (a wall may be shared: either key will do)
        lda q_c
        bne qg_3
qg_2    lda #1
        ldx q_key
        bne qg_open
qg_3    lda q_c
        beq qg_no
        lda #2
        ldx q_key2
        beq qg_no
qg_open sta q_c
        and q_open
        bne qg_o1
        lda q_c
        ora q_open
        sta q_open
        lda #3              ; what is found first in there is blessed
        sta q_trait
qg_o1   ldx in_e
        jsr delhash
        jsr ent_del
        lda #61
        jsr sfx
        sec
        rts
qg_no   lda q_race              ; the race: touched, now back
        beq qg_n1
        lda #2
        sta q_race
        lda #36
        jsr sfx
        jsr sb_clear
        mwa #s_race_go sp
        jsr sb_str
        lda q_cnt
        jsr sb_num
        lda #0
        ldx #70
        jsr show_alert_sb
        clc
        rts
qg_n1   lda #37
        jsr sfx
        mwa #s_q_locked sp
        jsr qp_say
        clc
        rts

; C=1: a0, a1 is inside chamber X or in its wall (keeps X)
near_v  lda a0
        sec
        sbc v_x,x
        clc
        adc #2
        cmp #5
        bcs nv_no
        lda a1
        sec
        sbc v_y,x
        clc
        adc #2
        cmp #5
        bcs nv_no
        sec
        rts
nv_no   clc
        rts

; A = |dx| + |dy| from entity X to the hero
far_from
        ldy pl
far_y   lda e_tx,x
        sec
        sbc e_tx,y
        bcs ff_1
        eor #$ff
        adc #1
ff_1    sta q_c
        lda e_ty,x
        sec
        sbc e_ty,y
        bcs ff_2
        eor #$ff
        adc #1
ff_2    clc
        adc q_c
        rts

; ---------------------------------------------------------- gravestones
grave   ldy #2
gr_l    lda gv_x,y
        cmp e_tx,x
        bne gr_n
        lda gv_y,y
        cmp e_ty,x
        beq gr_y
gr_n    dey
        bpl gr_l
        iny
gr_y    tya
        clc
        adc #VP_GRAVES
bare    jsr verse_page          ; a page without a portrait
        jsr tk_go
        lda #$ff
        sta talk_w
        clc
        rts
; ---------------------------------------------------------- stairs up
quest_stairs
        ldx pl                  ; asked once per visit
        lda e_tx,x
        sta st_x
        lda e_ty,x
        sta st_y
        lda #1
        sta q_ask
        lda #VP_STAIRS
        jmp bare

; ---------------------------------------------------------- after the monsters
quest_turn
        lda q_race
        beq qu_1
        dec q_cnt
        bne qu_1
        lda #0
        sta q_race
        lda q_pat               ; the counter gets more patient
        cmp #200
        bcs qu_0
        adc #25
        sta q_pat
qu_0    lda #37
        jsr sfx
        mwa #s_race_no sp
        jsr qp_say
qu_1    lda q_kind              ; the thief is caught, or fell otherwise
        cmp #9
        bne qu_2
        lda q_st
        cmp #2
        bne qu_2
        ldy ent_n
qu_t    dey
        cpy #$ff                ; (there may be more than 128)
        beq qu_t1
        ldx ent_list,y
        lda e_id,x
        cmp #ID_THIEF
        bne qu_t
        lda e_hp,x
        beq qu_t
        bpl qu_2
        bmi qu_t
qu_t1   jsr quest_pay
qu_2    jsr moth
        jcs qu_r
        ldy pl                  ; she flies to where the hero has been
        lda e_tx,y
        cmp tr_x
        bne qu_3
        lda e_ty,y
        cmp tr_y
        beq qu_4
qu_3    ldy tr_x
        ldx tr_y
        jsr walk_move
        bcc qu_4
        ldx q_i
        jsr delhash
        lda tr_x
        sec
        sbc e_tx,x
        sta a4
        lda tr_y
        sec
        sbc e_ty,x
        sta a5
        lda tr_x
        sta e_tx,x
        sta vis_x
        lda tr_y
        sta e_ty,x
        sta vis_y
        jsr addhash
        lda a4                  ; one step: glide
        jsr qu_abs
        sta a6
        lda a5
        jsr qu_abs
        clc
        adc a6
        cmp #1
        bne qu_4
        lda #$f8
        sta a6
        ldx q_i
        jsr move_anim
qu_4    ldy ent_n               ; whoever hunts next to her hurts her
qu_m    dey
        cpy #$ff                ; (there may be more than 128)
        beq qu_r
        ldx ent_list,y
        lda e_fl,x
        and #F_MOB
        beq qu_m
        lda e_logic,x
        cmp #L_CHASE
        bne qu_m
        lda e_hp,x
        beq qu_m
        bmi qu_m
        sty q_t
        ldy q_i
        jsr far_y
        ldy q_t
        cmp #1
        bne qu_m
        lda #44
        jsr sfx
        ldx q_i
        dec e_hp,x
        bne qu_r
        jsr delhash
        jsr ent_del
        lda #$80
        sta vis_st
        mwa #s_moth_no sp
        jsr qp_say
qu_r    ldy pl
        lda e_tx,y
        sta tr_x
        lda e_ty,y
        sta tr_y
        rts
qu_abs  cmp #0
        bpl qu_a1
        eor #$ff
        clc
        adc #1
qu_a1   rts
; C=0: the moth follows the hero, X = q_i = her entity
moth    lda vis_n
        cmp #5
        bne mo_no
        lda vis_st
        cmp #1
        bne mo_no
        ldy ent_n
mo_l    dey
        cpy #$ff                ; (there may be more than 128)
        beq mo_no
        ldx ent_list,y
        lda e_id,x
        cmp #ID_NPC
        bne mo_l
        jsr is_guest
        bne mo_l
        stx q_i
        clc
        rts
mo_no   sec
        rts
; the hero goes down: is she near?
quest_down
        lda #0
        sta q_moth
        jsr moth
        bcs qd_r
        jsr far_from
        cmp #3
        bcs qd_r
        jsr delhash
        jsr ent_del
        lda #$80
        sta vis_st
        ldx pl
        inc e_hpmax,x
        inc e_hpmax,x
        inc e_hp,x
        inc e_hp,x
        inc q_moth
qd_r    rts
quest_kiss
        lda #0
        sta q_moth
        sta q_ask
        lda #VP_VISITORS+9
        jsr verse_page
        lda #$85
        sta q_pic
        lda #45
        jsr sfx
        jmp tk_go

        icl '../gen/people.asm'
        .if * > $a000
        .error "the characters do not fit into their bank"
        .endif
        .print "characters end at ", *
