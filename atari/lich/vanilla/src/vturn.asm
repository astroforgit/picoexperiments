; ------------------------------------------------------------------
; update_all of src/game.asm for the slower machine.  The entities near the camera, and those far
; away that still have something to do, are kept in a list, which the drawing uses too.  All
; of them are looked at when the monsters have just made their moves, when the camera has
; gone on, and at every fourth drawing between the turns.  Who is far away moves at once.
; ------------------------------------------------------------------
NEARX   = 13                ; (the picture shows 11 fields each way while it scrolls)
NEARY   = 10
MAXNEAR = 96
update_all
        lda near_ok
        beq ua_all
        lda phase
        beq ua_p0
        cmp #3
        bne ua_p
        cmp near_ph
        bne ua_all
        beq ua_p
ua_p0   lda frame30
        and #3
        beq ua_all
ua_p    lda camtx
        sec
        sbc near_cx
        clc
        adc #1
        cmp #3
        bcs ua_all
        lda camty
        sec
        sbc near_cy
        clc
        adc #1
        cmp #3
        bcs ua_all
        lda ent_n
        cmp near_en
        bne ua_all
        ldy #0
uq_l    cpy near_n
        bcs uq_r
        sty ua_i
        ldx near,y
        lda e_id,x              ; (still there?)
        beq uq_n
        jsr lu_upd
uq_n    ldy ua_i
        iny
        bne uq_l
uq_r    lda #1
        sta near_use
        rts

ua_all  lda #0
        sta near_n
        sta near_ok
        lda phase
        sta near_ph
        lda camtx
        sta near_cx
        sec
        sbc #NEARX
        sta ua_x
        lda camty
        sta near_cy
        sec
        sbc #NEARY
        sta ua_y
        ldy #0
ua_l    cpy ent_n
        bcs ua_r
        ldx ent_list,y
        lda e_tx,x
        sec
        sbc ua_x
        cmp #2*NEARX+1
        bcs ua_far
        lda e_ty,x
        sec
        sbc ua_y
        cmp #2*NEARY+1
        bcs ua_far
ua_near sty ua_i
        ldy near_n
        txa
        sta near,y
        cpy #MAXNEAR-1
        bcs ua_go1              ; (too many: the drawing looks at all)
        inc near_n
ua_go1  ldy ua_i
ua_go   sty ua_i
        stx ua_e
        jsr lu_upd
        ldy ua_i                ; (the list may lose the current one)
        lda ent_list,y
        cmp ua_e
        bne ua_l
ua_n    iny
        bne ua_l
ua_r    lda ent_n
        sta near_en
        lda near_n
        cmp #MAXNEAR-1
        bcs ua_rr
        lda #1
        sta near_ok
        sta near_use
ua_rr   rts
ua_far  lda e_fl,x
        and #F_PROP|F_ATKD
        beq ua_f1
        and #F_PROP
        bne ua_n
        beq ua_near
ua_f1   lda e_hitc,x
        bne ua_near
        lda e_hp,x
        beq ua_near
        bmi ua_near
        lda e_mt,x
        cmp #9
        bcs ua_n
        lda #9                  ; nobody sees it walk
        sta e_mt,x
        lda #0
        sta e_oxl,x
        sta e_oxh,x
        sta e_oyl,x
        sta e_oyh,x
        beq ua_n

; has everybody come to the end of the move (lu_on) and of the attack (lu_atk)?
ua_busy lda near_ok
        beq ub_all
        lda near_ph
        cmp #3
        bne ub_all
        ldy near_n
ub_l    dey
        bmi ub_r
        ldx near,y
        lda e_id,x
        beq ub_l
        jsr ub_one
        jmp ub_l
ub_all  ldy ent_n
ub_a    dey
        cpy #$ff
        beq ub_r
        ldx ent_list,y
        jsr ub_one
        jmp ub_a
ub_one  lda e_mt,x
        cmp #8
        bcs ub_1
        lda #0
        sta lu_on
ub_1    lda e_fl,x
        and #F_ATKD
        beq ub_r
        lda #1
        sta lu_atk
ub_r    rts
ua_i    dta 0
ua_e    dta 0
ua_x    dta 0
ua_y    dta 0
near_ph dta 0
near_cx dta 0
near_cy dta 0
near_en dta 0

; ------------------------------------------------------------------
; What the hero sees: update_fog of src/entity.asm with the same result, but the lines to the
; 49 fields within his sight are ready (sight_tab: tools/build.py), so each field that could be in
; the way is looked at only once.
; ------------------------------------------------------------------
FOR     = SIGHT+1               ; the square around him that can change
uf_blk  = PCSBUF                ; 7 x 7 fields: 0 open, 1 in the way
update_fog
        ldx pl
        ldy e_id,x
        lda m_sight,y
        cmp #SIGHT
        bne uf_sl
        lda pl_blind
        beq uf_fast
uf_sl   jmp update_fog_slow
uf_fast lda #0
        sta see_i
        lda e_ty,x
        sec
        sbc #SIGHT-1
        sta see_y
        lda e_tx,x
        sec
        sbc #SIGHT-1
        sta see_x0
seb_row lda see_x0
        sta see_x
        ldx see_y
        cpx #32
        jcs seb_out
        lda row_lo,x
        sta tp
        sta dp
        lda row_hi,x
        sta tp+1
        clc
        adc #>(OCC-TMAP)
        sta dp+1
        lda #2*SIGHT-1
        sta see_n
seb_c   ldy see_x
        bmi seb_bl
        lda (tp),y
        tax
        lda tile_flags,x
        and #2
        bne seb_bl
        lda (dp),y              ; somebody there: does he hide what is behind?
        cmp #$ff
        beq seb_st
        ldx see_y
        jsr walk_los
        lda #0
        rol
        eor #1
        dta $2c
seb_bl  lda #1
        dta $2c
seb_st  lda #0
        ldx see_i
        sta uf_blk,x
        inc see_i
        inc see_x
        dec see_n
        bne seb_c
seb_rn  inc see_y
        lda see_i
        cmp #[2*SIGHT-1]*[2*SIGHT-1]
        bne seb_row
        ; the fields
        ldx pl
        lda e_ty,x
        sec
        sbc #FOR
        sta see_y
        lda e_tx,x
        sec
        sbc #FOR
        sta see_x0
        ldy #0
        lda #2*FOR+1
        sta see_r
sef_row ldx see_y
        cpx #31
        bcs sef_y0
        lda row_lo,x
        sta fp
        lda row_hi,x
        clc
        adc #>(FOG-TMAP)
        sta fp+1
sef_y0  lda see_x0
        sta see_x
        lda #2*FOR+1
        sta see_c
sef_c   lda sight_tab,y
        iny
        tax                     ; number of fields on the way, or $80: out of sight, $ff: and as it was
        bmi sef_far
        beq sef_see
        sta see_n
sef_w   ldx sight_tab,y
        iny
        lda uf_blk,x
        bne sef_hid
        dec see_n
        bne sef_w
sef_see lda #0
        beq sef_set
sef_hid tya                     ; the rest of the way
        clc
        adc see_n
        tay
        dey
sef_old lda #1
sef_set sta see_new
        lda see_y
        cmp #31
        bcs sef_n
        sty see_p
        ldy see_x
        cpy #127
        bcs sef_ny
        lda (fp),y
        beq sef_0
        lda see_new              ; not in sight until now: only new sight counts
        bne sef_ny
        beq sef_wr
sef_0   lda see_new
        beq sef_ny
sef_wr  sta (fp),y
        lda #1
        sta view_dirty
sef_ny  ldy see_p
sef_n   inc see_x
        dec see_c
        bne sef_c
        inc see_y
        dec see_r
        jne sef_row
        rts
sef_far cpx #$80
        beq sef_old
        bne sef_n
seb_out lda see_i                ; (above or below the map: no line goes there)
        clc
        adc #2*SIGHT-1
        sta see_i
        jne seb_rn
see_i   dta 0
see_x   dta 0
see_y   dta 0
see_x0  dta 0
see_n   dta 0
see_c   dta 0
see_r   dta 0
see_p   dta 0
see_new dta 0
        icl 'sightdata.asm'
