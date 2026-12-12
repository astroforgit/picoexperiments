; ------------------------------------------------------------ battle field
; (overlay 1) The PC's battle display (f_6d18, f_6d49, f_6e2e, host 9d):
; 36 x 13 cells of 16 x 16 at PC (32, 40) like the map view (view.asm):
; ground cells from the battle map (G+13AA: width, height, cells) into
; V_BG, then V_WORK = V_BG & 7 ^ 8, the actors' sprites (compositions of
; sheet cells, colour 8 transparent), V_WORK -> the screen.
; Actors: 18 records of $30 bytes at G+13B2 (0-5 enemies, 6-8 the party,
; 9-17 effects): +0 flags ($E000: not shown), +2 x, +3 y (cells), +4 frame
; ($FF none, $C0+ fixed pictures), +5 frame offset, +7 number, +$0D show
; the number +$20 (1: as a loss), +$18 HP, +$1A MP, +$1C max HP, +$2A side.
BT_ROWS = 13

bf_r    = ovar+72               ; (overlay variables)
bf_c    = ovar+73
bf_p    = ovar+74               ; word
bf_i    = ovar+76
bf_a    = ovar+77               ; word: actor
bf_new  = ovar+79               ; 1: build the ground at the next 9d (da(0))

; e1(n): n - n / 16 + random(0 .. n / 8)
o_e1    lda ha+1
        sta t1
        lda ha
        lsr t1                  ; n / 8
        ror
        lsr t1
        ror
        lsr t1
        ror
        sta p0
        lda t1
        sta p0+1
        jsr rnd_n
        lda ha+1                ; n - n / 16
        sta t1
        lda ha
        lsr t1
        ror
        lsr t1
        ror
        lsr t1
        ror
        lsr t1
        ror
        sta t0
        sec
        lda ha
        sbc t0
        sta t0
        lda ha+1
        sbc t1
        sta t1
        clc
        lda t0
        adc hret
        sta hret
        lda t1
        adc hret+1
        sta hret+1
        rts

; hret = random 0 .. p0 (the PC's f_9928: rnd * (p0 + 1) >> 16)
rnd_n   inc p0
        bne *+4
        inc p0+1
        jsr rnd16               ; t0:t1
        lda #0
        sta w0
        sta w1
        sta w2
        sta w3
        ldy #16
rn_l    asl w0
        rol w1
        rol w2
        rol w3
        asl t0
        rol t1
        bcc rn_n
        clc
        lda w0
        adc p0
        sta w0
        lda w1
        adc p0+1
        sta w1
        bcc rn_n
        inc w2
        bne rn_n
        inc w3
rn_n    dey
        bne rn_l
        lda w2
        sta hret
        lda w3
        sta hret+1
        rts

; da(n): party HP / MP (G+442 + $38 i, +6 / +$A) <-> actors 6-8 (+$18 /
; +$1A): n = 0 to the actors, else back
o_da    lda ha                  ; (0: a new battle, build the ground)
        ora ha+1
        bne oda_0
        lda #1
        sta bf_new
        sta bg_lost             ; (the map view's cells are gone)
        jsr rcall
        dta a(cc_clear)
oda_0   ldx #0
oda_l   lda G_BASE+$13b4        ; actor 6 + i
        clc
        adc oda_ao,x
        sta p1
        lda G_BASE+$13b5
        adc #0
        sta p1+1
        lda oda_po,x
        sta p2
        lda #>(G_BASE+$442)
        sta p2+1
        ldy #0
oda_f   sty t0
        lda oda_fa,y
        sta t1
        lda oda_fp,y
        tay
        lda ha
        ora ha+1
        bne oda_b
        lda (p2),y              ; party -> actor
        pha
        iny
        lda (p2),y
        ldy t1
        iny
        sta (p1),y
        dey
        pla
        sta (p1),y
        jmp oda_n
oda_b   sty t2                  ; actor -> party
        ldy t1
        lda (p1),y
        pha
        iny
        lda (p1),y
        ldy t2
        iny
        sta (p2),y
        dey
        pla
        sta (p2),y
oda_n   ldy t0
        iny
        cpy #2
        bne oda_f
        inx
        cpx #3
        bne oda_l
        rts
oda_ao  dta 0, $30, $60
oda_po  dta <(G_BASE+$442), <(G_BASE+$47a), <(G_BASE+$4b2)
oda_fa  dta $18, $1a
oda_fp  dta 6, $0a

; e2(): effects 9-17 off
o_e2    lda G_BASE+$13ba
        sta p1
        lda G_BASE+$13bb
        sta p1+1
        ldx #9
oe2_l   ldy #1
        lda (p1),y
        ora #$80
        sta (p1),y
        clc
        lda p1
        adc #$30
        sta p1
        bcc *+4
        inc p1+1
        dex
        bne oe2_l
        rts

; 9f(mask): enemy i's HP bar where mask bit 8 + i (f_1526, f_14be)
o_9f    lda G_BASE+$13b2
        sta bf_a
        lda G_BASE+$13b3
        sta bf_a+1
        lda #0
        sta bf_i
o9f_l   lsr ha+1
        bcc o9f_n
        lda bf_a
        sta p1
        lda bf_a+1
        sta p1+1
        ldy #1
        lda (p1),y
        and #$e0
        bne o9f_n
        jsr bf_ebar
o9f_n   clc
        lda bf_a
        adc #$30
        sta bf_a
        bcc *+5
        inc bf_a+1
        inc bf_i
        lda bf_i
        cmp #6
        bne o9f_l
        rts
; enemy (p1)'s bar at $F8, $FB + 5 * number: (HP + 1) / 2 of (max + 1) / 2
bf_ebar ldy #7
        lda (p1),y
        sta t0
        asl
        asl
        adc t0
        adc #$fb
        sta ha+2
        lda #0
        adc #0
        sta ha+3
        lda #4
        sta ha+6
        lda #0
        sta ha+7
        ldy #$1c                ; max: (m + 1) / 2
        jsr bf_half
        sta bf_p
        stx bf_p+1
        ldy #$18                ; now
        jsr bf_half
        sta t4
        stx t5
        lda #6                  ; colour (halved again over $158: 7)
        sta bf_c
        lda bf_p+1
        beq beb_1
        lda bf_p
        cmp #<$158
        bcc beb_1
        lsr bf_p+1
        ror bf_p
        inc bf_p
        lsr t5
        ror t4
        lda #7
        sta bf_c
beb_1   lda #<$f8
        sta ha
        lda #0
        sta ha+1
        lda t4
        ora t5
        beq beb_0
        lda t4
        sta ha+4
        lda t5
        sta ha+5
        lda bf_c
        sta ha+8
        jsr h_42
        clc
        lda ha
        adc t4
        sta ha
        lda ha+1
        adc t5
        sta ha+1
        sec
        lda bf_p
        sbc t4
        sta ha+4
        lda bf_p+1
        sbc t5
        sta ha+5
        bcc beb_x
        ora ha+4
        beq beb_x
        lda #2
        sta ha+8
        jmp h_42
beb_0   lda bf_p
        sta ha+4
        lda bf_p+1
        sta ha+5
        lda #0
        sta ha+8
        jmp h_42
beb_x   rts
; (word (p1),y + 1) / 2 -> A / X
bf_half lda (p1),y
        clc
        adc #1
        sta t0
        iny
        lda (p1),y
        adc #0
        lsr
        tax
        lda t0
        ror
        rts

; ------------------------------------------------------------ 9d: redraw
o_9d    lda bf_new                ; e2 (battle setup) or $8000: a new field
        bne o9d_0
        lda G_BASE+$1383
        bpl o9d_1
o9d_0   lda #0
        sta bf_new
        jsr bf_bg
o9d_1   jsr bf_comp
        jsr bf_nums
        lda G_BASE+$1382        ; $80: the command bar
        and #$80
        beq o9d_2
        jsr h_pncmd
        lda G_BASE+$133b
        bne o9d_2
        lda G_BASE+$133a
        cmp #8
        bcc o9d_2
        lda #$ff
        sta G_BASE+$133a
        sta G_BASE+$133b
o9d_2   lda G_BASE+$1382        ; $3F00: enemy bars
        ora G_BASE+$1383
        beq o9d_3
        lda G_BASE+$1383
        and #$3f
        beq o9d_4
        sta ha+1
        jsr o_9f
o9d_4   lda G_BASE+$1383
        bpl o9d_3
        jsr rcall
        dta a(h_72)
o9d_3   lda #0
        sta G_BASE+$1382
        sta G_BASE+$1383
        jsr rcall
        dta a(h_68)
        rts

; the ground cells -> V_BG
bf_bg   lda G_BASE+$13aa
        sta p2
        lda G_BASE+$13ab
        sta p2+1
        ldy #0                  ; row step = 2 * width
        lda (p2),y
        asl
        sta bf_p
        iny
        lda (p2),y
        rol
        sta bf_p+1
        clc
        lda p2
        adc #4
        sta p2
        bcc *+4
        inc p2+1
        lda #$ff
        sta mbcb+15
        lda #0
        sta mbcb+16
        sta mbcb+20
        sta mbcb+13
        sta t6
        lda #7
        sta mbcb+12
        sta mbcb+14
        lda #<SCRW
        sta mbcb+3
        lda #>SCRW
        sta mbcb+4
        lda #<PW
        sta mbcb+9
        lda #>PW
        sta mbcb+10
        lda #0
        sta bf_r
bfb_r   lda #0
        sta bf_c
        ldx bf_r                ; dest: V_BG + row * 8 * PW
        lda bgrow_l,x
        sta mbcb+6
        lda bgrow_h,x
        sta mbcb+7
        lda #^V_BG
        sta mbcb+8
        lda p2
        sta tp
        lda p2+1
        sta tp+1
bfb_c   ldy #0
        lda (tp),y
        pha
        iny
        lda (tp),y
        and #$0f
        tax
        pla
        jsr cell_src
        jsr bl_add
        clc
        lda mbcb+6
        adc #8
        sta mbcb+6
        bcc *+5
        inc mbcb+7
        clc
        lda tp
        adc #2
        sta tp
        bcc *+4
        inc tp+1
        inc bf_c
        lda bf_c
        cmp #36
        bne bfb_c
        clc
        lda p2
        adc bf_p
        sta p2
        lda p2+1
        adc bf_p+1
        sta p2+1
        inc bf_r
        lda bf_r
        cmp #BT_ROWS
        bne bfb_r
        jsr bl_run
        jmp blit_wait

; V_BG -> V_WORK, the actors, V_WORK -> the screen (view.asm compose)
bf_comp lda #<V_BG
        sta mbcb+0
        lda #>V_BG
        sta mbcb+1
        lda #^V_BG
        sta mbcb+2
        lda #<V_WORK
        sta mbcb+6
        lda #>V_WORK
        sta mbcb+7
        lda #^V_WORK
        sta mbcb+8
        lda #<PW
        sta mbcb+3
        sta mbcb+9
        lda #>PW
        sta mbcb+4
        sta mbcb+10
        lda #<(PW-1)
        sta mbcb+12
        lda #>(PW-1)
        sta mbcb+13
        lda #BT_ROWS*8-1
        sta mbcb+14
        lda #$77
        sta mbcb+15
        lda #$88
        sta mbcb+16
        lda #0
        sta mbcb+20
        jsr bl_add
        jsr bf_spr
        lda #<V_WORK
        sta mbcb+0
        lda #>V_WORK
        sta mbcb+1
        lda #^V_WORK
        sta mbcb+2
        lda #<(V_SCR0+PLAYY*SCRW+PLAYX)
        sta mbcb+6
        lda #>(V_SCR0+PLAYY*SCRW+PLAYX)
        sta mbcb+7
        lda #^(V_SCR0+PLAYY*SCRW+PLAYX)
        sta mbcb+8
        lda #<PW
        sta mbcb+3
        lda #>PW
        sta mbcb+4
        lda #<SCRW
        sta mbcb+9
        lda #>SCRW
        sta mbcb+10
        lda #<(PW-1)
        sta mbcb+12
        lda #>(PW-1)
        sta mbcb+13
        lda #BT_ROWS*8-1
        sta mbcb+14
        lda #$ff
        sta mbcb+15
        lda #$88
        sta mbcb+16
        lda #0
        sta mbcb+20
        jsr bl_add
        jsr bl_run
        jmp blit_wait

; the actors in the PC's order (DS:0DE4), earlier ones below
bf_spr  lda #0
        sta bf_i
bfs_l   ldx bf_i
        clc
        lda G_BASE+$13b2
        adc bf_ord,x
        sta bf_a
        lda G_BASE+$13b3
        adc bf_ordh,x
        sta bf_a+1
        jsr bf_one
        inc bf_i
        lda bf_i
        cmp #18
        bne bfs_l
        rts
bf_ord  dta <$0, <$30, <$120, <$60, <$90, <$150, <$c0, <$f0, <$180
        dta <$1b0, <$1e0, <$210, <$240, <$270, <$2a0, <$2d0, <$300, <$330
bf_ordh dta >$0, >$30, >$120, >$60, >$90, >$150, >$c0, >$f0, >$180
        dta >$1b0, >$1e0, >$210, >$240, >$270, >$2a0, >$2d0, >$300, >$330

; actor bf_a's sprite (f_6d60)
bfo_x   rts
bf_one  lda bf_a
        sta p1
        lda bf_a+1
        sta p1+1
        ldy #1
        lda (p1),y
        and #$e0
        bne bfo_x
        ldy #3
        lda (p1),y
        cmp #$12
        bcs bfo_x
        asl
        sta sp_hy
        ldy #2
        lda (p1),y
        cmp #36
        bcs bfo_x
        asl
        sta sp_hx
        ldy #4
        lda (p1),y
        cmp #$ff
        beq bfo_x
        cmp #$c0
        bcc bfo_s
        sbc #$c0                ; a fixed picture (DS:0DC8)
        asl
        tax
        lda bf_fix,x
        sta p1
        lda bf_fix+1,x
        sta p1+1
        jmp bfo_d
bfo_s   ldy #5                  ; f_6e10: 13A8 - $28 + word(13A8 - $28 + word(13A8) + 2 n)
        clc
        adc (p1),y
        cmp #$40
        bcs bfo_x
        asl
        sta t0
        sec
        lda G_BASE+$13a8
        sbc #$28
        sta p2
        lda G_BASE+$13a9
        sbc #0
        sta p2+1
        lda G_BASE+$13a8
        sta tp
        lda G_BASE+$13a9
        sta tp+1
        ldy #0
        clc
        lda (tp),y
        adc t0
        sta t0
        iny
        lda (tp),y
        adc #0
        sta t1
        clc
        lda p2
        adc t0
        sta tp
        lda p2+1
        adc t1
        sta tp+1
        ldy #0
        clc
        lda (tp),y
        adc p2
        sta p1
        iny
        lda (tp),y
        adc p2+1
        sta p1+1
bfo_d   ldy #0                  ; w, h, cells
        lda (p1),y
        sta sp_w
        ldy #2
        lda (p1),y
        sta sp_h
        clc
        lda p1
        adc #4
        sta sp_cp
        lda p1+1
        adc #0
        sta sp_cp+1
        lda #$ff
        sta mbcb+15
        lda #$88
        sta mbcb+16
        lda #6
        sta mbcb+20
        lda #0
        sta mbcb+13
        lda #<SCRW
        sta mbcb+3
        lda #>SCRW
        sta mbcb+4
        lda #<PW
        sta mbcb+9
        lda #>PW
        sta mbcb+10
        lda sp_hy
        sta sp_cy
        lda sp_h
        sta sp_rr
bfo_r   lda sp_hx
        sta sp_cx
        lda sp_w
        sta sp_cc
bfo_c   ldy #0
        lda (sp_cp),y
        sta t2
        iny
        lda (sp_cp),y
        and #$0f
        sta t3
        lda sp_cy               ; (rows past the field: not shown)
        cmp #BT_ROWS*2
        bcs bfo_n
        jsr spr_cell
bfo_n   clc
        lda sp_cp
        adc #2
        sta sp_cp
        bcc *+4
        inc sp_cp+1
        clc
        lda sp_cx
        adc #2
        sta sp_cx
        dec sp_cc
        bne bfo_c
        clc
        lda sp_cy
        adc #2
        sta sp_cy
        dec sp_rr
        bne bfo_r
        rts

; the fixed pictures (DS:0DC8): w, h, cells
bf_fix  dta a(bfx0), a(bfx1), a(bfx2), a(bfx3), a(bfx4), a(bfx5), a(bfx6)
        dta a(bfx7), a(bfx8), a(bfx9), a(bfx10), a(bfx11), a(bfx12), a(bfx13)
bfx0    dta a(2), a(2), a($24), a($25), a($4c), a($4d)
bfx1    dta a(2), a(2), a($74), a($75), a($9c), a($9d)
bfx2    dta a(2), a(2), a($26), a($27), a($4e), a($4f)
bfx3    dta a(2), a(2), a($382), a($383), a($3aa), a($3ab)
bfx4    dta a(2), a(2), a($384), a($385), a($3ac), a($3ad)
bfx5    dta a(2), a(2), a($76), a($77), a($9e), a($9f)
bfx6    dta a(2), a(2), a($38c), a($38d), a($3b4), a($3b5)
bfx7    dta a(2), a(2), a($38e), a($38f), a($3b6), a($3b7)
bfx8    dta a(2), a(2), a($390), a($391), a($3b8), a($3b9)
bfx9    dta a(3), a(3), a($395), a($396), a($397), a($3bd), a($3be), a($3bf), a($3e5), a($3e6), a($3e7)
bfx10   dta a(3), a(3), a($c4), a($c5), a($c6), a($ec), a($ed), a($ee), a($114), a($115), a($116)
bfx11   dta a(3), a(3), a($392), a($393), a($394), a($3ba), a($3bb), a($3bc), a($3e2), a($3e3), a($3e4)
bfx12   dta a(3), a(2), a($386), a($387), a($388), a($3ae), a($3af), a($3b0)
bfx13   dta a(3), a(2), a($389), a($38a), a($38b), a($3b1), a($3b2), a($3b3)

; numbers over the actors 0-8 (+$0D: 1 = a loss in colour 8 / 2)
bf_nums lda #0
        sta bf_i
        lda G_BASE+$13b2
        sta bf_a
        lda G_BASE+$13b3
        sta bf_a+1
bfn_l   lda bf_a
        sta p1
        lda bf_a+1
        sta p1+1
        ldy #1
        lda (p1),y
        and #$e0
        bne bfn_n
        ldy #$0d
        lda (p1),y
        beq bfn_n
        jsr bf_num
bfn_n   clc
        lda bf_a
        adc #$30
        sta bf_a
        bcc *+5
        inc bf_a+1
        inc bf_i
        lda bf_i
        cmp #9
        bne bfn_l
        rts
bf_num  ldy #2                  ; at (x * 16 + $20, y * 16 + $40)
        lda (p1),y
        cmp #$23
        bcc *+5
        jmp bnu_x
        sta t0
        lda #0
        asl t0
        rol
        asl t0
        rol
        asl t0
        rol
        asl t0
        rol
        sta ha+1
        clc
        lda t0
        adc #$20
        sta ha
        bcc *+4
        inc ha+1
        ldy #3
        lda (p1),y
        sta t0
        lda #0
        asl t0
        rol
        asl t0
        rol
        asl t0
        rol
        asl t0
        rol
        sta ha+3
        clc
        lda t0
        adc #$40
        sta ha+2
        bcc *+4
        inc ha+3
        jsr h_29
        ldy #$2a                ; colour: 3, or 6 for the other side
        lda (p1),y
        beq *+6
        lda #6
        bne *+4
        lda #3
        sta dfg
        lda #$ff                ; (no box behind the digits)
        sta dbg
        ldy #$20
        lda (p1),y
        sta bf_p
        iny
        lda (p1),y
        sta bf_p+1
        ldy #$0d
        lda (p1),y
        cmp #1
        bne bnu_p
        ldy #$2a                ; a loss: 8 / 2, negated
        lda (p1),y
        beq *+6
        lda #2
        bne *+4
        lda #8
        sta dfg
        sec
        lda #0
        sbc bf_p
        sta bf_p
        lda #0
        sbc bf_p+1
        sta bf_p+1
bnu_p   ldx #4                  ; "%+4i"
bnu_f   lda bnu_fmt,x
        sta TEXTBUF+$380,x
        dex
        bpl bnu_f
        lda #<(TEXTBUF+$380)
        sta ha
        lda #>(TEXTBUF+$380)
        sta ha+1
        lda bf_p
        sta ha+2
        lda bf_p+1
        sta ha+3
        lda #2
        sta hargc
        jsr rcall
        dta a(h_1005)
        lda #0                  ; (the usual background again)
        sta dbg
bnu_x   rts
bnu_fmt dta c'%+4i', 0
