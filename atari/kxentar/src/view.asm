; The play area: 36 x 15 cells of 16 x 16 PC pixels at PC (32, 40), here
; 288 bytes x 120 lines at byte 16, line 20 of page 0.  Like the PC
; (f_6328, f_63a6, f_645f, f_5df8, f_65a1):
;   V_BG   map cells, redrawn where they changed (cell cache ccache)
;   V_WORK = V_BG with colours 8-15 shown as 0-7 (the PC's plane 3 is a
;            priority bit), then the actors' sprites; colour 8 in a sprite
;            is transparent
;   screen = V_WORK
; V_WORK holds colours XOR 8 so that the blitter's per-nibble transparency
; (mode 6, source 0) can skip sprite colour 8: sprites go in XOR 8 too and
; the copy to the screen undoes it.
;
; All blits of a redraw go into one chained list at V_BLST.

V_WORK  = $52000
V_BG    = $70000
V_BLST  = $7e000
PW      = 288
PH      = 120
PLAYX   = 16                ; bytes
PLAYY   = 20                ; lines


; ------------------------------------------------------------ blit list
; append mbcb (control | 8: another follows)
bl_add  lda blp+1
        ora blp
        bne bla_1
        jsr blit_wait           ; the list is free again
        lda #<MEMW
        sta blp
        lda #>MEMW
        sta blp+1
bla_1   lda #(V_BLST >> 12)
        jsr vsel
        lda mbcb+20
        ora #8
        sta mbcb+20
        ldy #20
bla_c   lda mbcb,y
        sta (blp),y
        dey
        bpl bla_c
        lda mbcb+20
        and #7
        sta mbcb+20
        clc
        lda blp
        adc #21
        sta blp
        bcc *+4
        inc blp+1
        lda blp+1               ; full (past MEMW + $1000 - 21): run it
        cmp #>(MEMW+$fec)
        bcc bla_x
        lda blp
        cmp #<(MEMW+$fec)
        bcs bl_run
bla_x   rts

; run the list (and start a new one)
bl_run  lda blp+1
        ora blp
        beq blr_x
        lda #(V_BLST >> 12)
        jsr vsel
        sec
        lda blp
        sbc #1
        sta blp
        bcs *+4
        dec blp+1
        ldy #0
        lda (blp),y
        and #$f7
        sta (blp),y
        jsr blit_wait
        ldy #VB_BL0
        lda #<V_BLST
        sta (VB),y
        iny
        lda #>V_BLST
        sta (VB),y
        iny
        lda #^V_BLST
        sta (VB),y
        ldy #VB_BLIT
        lda #1
        sta (VB),y
        lda #0
        sta blp
        sta blp+1
blr_x   rts

mbcb    dta 0,0,0, <SCRW,>SCRW, 1   ; source, step y, step x
        dta 0,0,0, <PW,>PW, 1       ; dest, step y, step x
        dta 7,0, 7                  ; width - 1, height - 1
        dta $ff, 0, 0, 0, 0, 0      ; and, xor, collision, zoom, pattern, control

; mbcb source = sheet cell A/X (index lo/hi) on the memory page + t6
cell_src
        sta t0
        stx t1
        lsr t1                  ; index / 8 -> / 5 = index / 40
        ror
        lsr t1
        ror
        lsr t1
        ror
        tax
        ldy div5,x              ; row
        lda t0                  ; column = index - 40 * row
        sec
        sbc mul40,y
        asl
        asl
        sta t0
        lda #0
        sta t1
        asl t0
        rol t1
        clc
        lda t0
        adc t6
        sta mbcb+0
        lda t1
        adc row2560,y
        sta mbcb+1
        lda mempg
        sta mbcb+2
        rts
div5    :125 dta #/5
mul40   :25 dta <(#*40)
row2560 :25 dta >(#*2560)

; ------------------------------------------------------------ background
; cell cache: 540 words, $ffff = unknown
cc_clear
        lda #<ccache
        sta tp
        lda #>ccache
        sta tp+1
        ldx #4
        ldy #0
        lda #$ff
ccc_l   sta (tp),y
        iny
        bne ccc_l
        inc tp+1
        dex
        bne ccc_l
        ldy #1080-1024-1
ccc_r   sta (tp),y
        dey
        bpl ccc_r
        rts

; redraw the cells of the view that changed (f_6328 + f_63a6)
bg_build
        lda G_BASE+$7c6         ; columns: 36, the map, the bounds
        ldx #36
        jsr bg_min
        sec
        lda G_BASE+$7ce
        sbc G_BASE+$7be
        clc
        adc #1
        jsr bg_min2
        stx bg_cw
        txa
        asl
        sta bg_cw2
        lda G_BASE+$7c8
        ldx #15
        jsr bg_min
        sec
        lda G_BASE+$7d0
        sbc G_BASE+$7c0
        clc
        adc #1
        jsr bg_min2
        stx bg_ch
        lda #<ccache
        sta bg_cp
        lda #>ccache
        sta bg_cp+1
        lda #0
        sta bg_r
        lda #$ff                ; the cell copies' fixed fields
        sta mbcb+15
        lda #0
        sta mbcb+16
        sta mbcb+20
        lda #7
        sta mbcb+12
        sta mbcb+14
        lda #0
        sta mbcb+13
        sta t6
        lda #<SCRW
        sta mbcb+3
        lda #>SCRW
        sta mbcb+4
        lda #<PW
        sta mbcb+9
        lda #>PW
        sta mbcb+10
bg_row  ; this row's cells -> rowbuf (0 outside the map)
        ldx #71
        lda #0
bgr_z   sta rowbuf,x
        dex
        bpl bgr_z
        lda bg_r
        cmp bg_ch
        bcs bg_cmp
        lda G_BASE+$7be
        sta t4
        clc
        lda G_BASE+$7c0
        adc bg_r
        jsr mcell
        ldx #0
bgr_l   cpx bg_cw2
        bcs bg_cmp
        ldy #0
        lda (vp),y
        sta rowbuf,x
        iny
        lda (vp),y
        and #$0f
        sta rowbuf+1,x
        stx t5
        jsr vadv2
        ldx t5
        inx
        inx
        bne bgr_l
bg_cmp  lda bg_cp               ; changed cells -> list
        sta tp
        lda bg_cp+1
        sta tp+1
        ldx bg_r
        lda bgrow_l,x
        sta bg_d
        lda bgrow_h,x
        sta bg_d+1
        ldy #0
bgc_l   lda rowbuf,y
        cmp (tp),y
        bne bgc_ch
        iny
        lda rowbuf,y
        cmp (tp),y
        bne bgc_c1
        iny
        bne bgc_nx
bgc_c1  dey
bgc_ch  lda rowbuf,y
        sta (tp),y
        tax
        iny
        lda rowbuf,y
        sta (tp),y
        iny
        sty bg_y
        stx t0
        tax
        lda t0
        jsr cell_src
        lda bg_y                ; dest: row base + column * 8
        sec
        sbc #2
        asl
        asl
        sta t0
        lda #0
        rol
        sta t1
        clc
        lda t0
        adc bg_d
        sta mbcb+6
        lda t1
        adc bg_d+1
        sta mbcb+7
        lda #^V_BG
        sta mbcb+8
        jsr bl_add
        ldy bg_y
bgc_nx  cpy #72
        bcc bgc_l
        clc
        lda bg_cp
        adc #72
        sta bg_cp
        bcc bgc_nr
        inc bg_cp+1
bgc_nr  inc bg_r
        lda bg_r
        cmp #15
        bcs bg_x
        jmp bg_row
bg_x    rts
; X = min(X, A) ; bg_min2: also bg_cw2 = 2 * result
bg_min  stx t0
        cmp t0
        bcs bgm_x
        tax
bgm_x   rts
bg_min2 cmp #$80
        bcs bgm2_0
        stx t0
        cmp t0
        bcs bgm2_x
        tax
        jmp bgm2_x
bgm2_0  ldx #0
bgm2_x  rts
bg_r    dta 0
bg_cw   dta 0
bg_cw2  dta 0
bg_ch   dta 0
bg_cp   dta a(0)
bg_d    dta a(0)
bg_y    dta 0
bgrow_l :15 dta <(V_BG+#*8*PW)
bgrow_h :15 dta >(V_BG+#*8*PW)
rowbuf  :72 dta 0
bg_lost dta 0                   ; 1: V_BG holds something else (battle)

; ------------------------------------------------------------ sprites
; every visible actor, the last first (f_5df8)
spr_all lda G_BASE+$7ba
        sta ap
        lda G_BASE+$7bb
        sta ap+1
spa_l   lda ap
        cmp #<ACT0
        bne spa_1
        lda ap+1
        cmp #>ACT0
        beq spa_x
spa_1   sec
        lda ap
        sbc #18
        sta ap
        bcs *+4
        dec ap+1
        ldy #A_FL
        lda (ap),y
        bmi spa_l
        and #2
        beq spa_l
        jsr spr_one
        jmp spa_l
spa_x   rts

; actor ap's sprite into V_WORK (f_5e1b, f_6057): half cells (8 PC pixels)
so_x0   rts
spr_one ldy #A_X                ; position relative to the view, in cells
        lda (ap),y
        sec
        sbc G_BASE+$7be
        cmp #$f8                ; -8 .. 39
        bcs so_1
        cmp #40
        bcs so_x0
so_1    asl
        sta sp_hx
        ldy #A_Y
        lda (ap),y
        sec
        sbc G_BASE+$7c0
        cmp #$f8
        bcs so_2
        cmp #20
        bcs so_x0
so_2    asl
        sta sp_hy
        ldy #A_F2               ; half way: back by half a cell
        lda (ap),y
        lsr
        bcc so_3
        ldy #A_FR
        lda (ap),y
        and #6
        sta t0
        ldy #A_FL
        lda (ap),y
        and #4
        beq so_d
        ldy #A_MV
        lda (ap),y
        and #15
        beq so_d
        tax
        lda mv_half,x
        sta t0
so_d    lda t0
        lsr
        tax
        clc
        lda sp_hx
        adc half_dx,x
        sta sp_hx
        clc
        lda sp_hy
        adc half_dy,x
        sta sp_hy
so_3    jsr act_def             ; cells, row by row
        ldy #0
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
        lda #$ff                ; fixed fields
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
so_r    lda sp_hx
        sta sp_cx
        lda sp_w
        sta sp_cc
so_c    ldy #0
        lda (sp_cp),y
        sta t2
        iny
        lda (sp_cp),y
        and #$0f
        sta t3
        jsr spr_cell
        clc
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
        bne so_c
        clc
        lda sp_cy
        adc #2
        sta sp_cy
        dec sp_rr
        bne so_r
so_x    rts
mv_half dta 2,0,2,2,4,14,12,4,6,8,10,6,2,0,2,2
half_dx dta 0,0,1,$ff,$ff,$ff,1,1
half_dy dta 1,$ff,0,0,1,$ff,$ff,1
sp_hx   dta 0
sp_hy   dta 0
sp_w    dta 0
sp_h    dta 0
sp_cx   dta 0
sp_cy   dta 0
sp_cc   dta 0
sp_rr   dta 0

; cell t2/t3 at half cell (sp_cx, sp_cy), clipped to 72 x 30 half cells
sc_no0  rts
spr_cell
        lda sp_cx               ; x: first half 0 / 1, last 0 / 1
        bpl sc_x0
        cmp #$ff
        bne sc_no0
        lda #1
        bne sc_x1
sc_x0   cmp #72
        bcs sc_no0
        lda #0
sc_x1   sta sc_q0
        lda sp_cx
        cmp #71
        bne sc_x2
        lda #0
        beq sc_x3
sc_x2   lda #1
sc_x3   sta sc_q1
        lda sp_cy
        bpl sc_y0
        cmp #$ff
        bne sc_no0
        lda #1
        bne sc_y1
sc_y0   cmp #30
        bcs sc_no0
        lda #0
sc_y1   sta sc_r0
        lda sp_cy
        cmp #29
        bne sc_y2
        lda #0
        beq sc_y3
sc_y2   lda #1
sc_y3   sta sc_r1
        lda sc_q0               ; source offset: q0 * 4 + r0 * 4 lines
        asl
        asl
        sta t6
        lda t2
        ldx t3
        jsr cell_src
        lda sc_r0
        beq sc_s1
        clc                     ; + 4 * 320
        lda mbcb+1
        adc #5
        sta mbcb+1
sc_s1   sec                     ; width 4 or 8 bytes, height 4 or 8 lines
        lda sc_q1
        sbc sc_q0
        asl
        asl
        ora #3
        sta mbcb+12
        sec
        lda sc_r1
        sbc sc_r0
        asl
        asl
        ora #3
        sta mbcb+14
        clc                     ; dest: (cy + r0) * 4 * 288 + (cx + q0) * 4
        lda sp_cy
        adc sc_r0
        tax
        clc
        lda sp_cx
        adc sc_q0
        asl
        asl
        sta t0
        lda #0
        rol
        sta t1
        clc
        lda t0
        adc hrow_l,x
        sta mbcb+6
        lda t1
        adc hrow_h,x
        sta mbcb+7
        lda #^V_WORK
        sta mbcb+8
        jmp bl_add
sc_no   rts
sc_q0   dta 0
sc_q1   dta 0
sc_r0   dta 0
sc_r1   dta 0
hrow_l  :30 dta <(V_WORK+#*4*PW)
hrow_h  :30 dta >(V_WORK+#*4*PW)

; ------------------------------------------------------------ frame
; V_BG -> V_WORK, the sprites, V_WORK -> the screen
compose lda #<V_BG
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
        lda #PH-1
        sta mbcb+14
        lda #$77
        sta mbcb+15
        lda #$88
        sta mbcb+16
        lda #0
        sta mbcb+20
        jsr bl_add
        jsr spr_all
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
        lda #PH-1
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

; ------------------------------------------------------------ 7e: redraw
; G+1330: $20 whole screen, $10/$08/$04 view moved, $100 map, $01 actors,
; $40 status panel
h_7e    lda #1
        sta G_BASE+$1495
        lda #0
        sta G_BASE+$148c
        sta G_BASE+$139a
        sta G_BASE+$139b
        lda G_BASE+$1330
        and #$bf
        ora G_BASE+$1331
        beq r7_1
        jsr view_upd
r7_1    lda G_BASE+$1330
        and #$60
        beq r7_2
        jsr h_80
r7_2    lda G_BASE+$1330
        and #$20
        beq r7_3
        lda G_BASE+$1496
        bne r7_3
        jsr h_72
r7_3    lda #0
        sta G_BASE+$1330
        sta G_BASE+$1331
        sta G_BASE+$1497
        rts

; f_0d0d
view_upd
        lda G_BASE+$1330
        and #$20
        beq vu_1
        jsr h_73
        jsr h_71
        lda #0                  ; page 0 shown and drawn on
        sta G_BASE+$1396
        sta G_BASE+$1397
        jsr h_ad
        lda G_BASE+$14a6
        bne vu_1
        lda #0
        sta G_BASE+$1485
        ldx #<$182
        lda G_BASE+$16
        cmp #$4a
        bne vu_0
        ldx #<$187
vu_0    lda #>$182
        jsr pic_show
        jsr pg_copy01
vu_1    lda map_ok
        and map_seq
        beq vu_x
        lda G_BASE+$14a4
        ora G_BASE+$14a6
        bne vu_2
        lda G_BASE+$149c
        bne vu_s
        lda G_BASE+$1330
        and #4
        beq vu_2
vu_s    jsr h_7d
vu_2    lda bg_lost             ; (a battle drew over V_BG)
        bne vu_b
        lda G_BASE+$1330
        and #$1c
        beq vu_3
vu_b    lda #0
        sta bg_lost
        jsr h_87
        jsr bg_build
vu_3    lda G_BASE+$1330
        and #$bf
        ora G_BASE+$1331
        beq vu_x
        jmp compose
vu_x    rts

; page 0 -> page 1 (host 79(0x7d00, 0): every use copies VGA page 0 to 1)
h_79
pg_copy01
        lda #0
        ldx #2
pc_l    sta mbcb+0,x
        sta mbcb+6,x
        dex
        bpl pc_l
        lda #^V_PAGE1
        sta mbcb+8
        lda #<SCRW
        sta mbcb+3
        sta mbcb+9
        lda #>SCRW
        sta mbcb+4
        sta mbcb+10
        lda #<(SCRW-1)
        sta mbcb+12
        lda #>(SCRW-1)
        sta mbcb+13
        lda #SCRH-1
        sta mbcb+14
        lda #$ff
        sta mbcb+15
        lda #0
        sta mbcb+16
        sta mbcb+20
        jsr bl_add
        jmp bl_run

; status panel: TODO (host 80)

; ------------------------------------------------------------ 7d: scroll
; the view follows the hero (G+149C = directions it moved), one cell at a
; time near the edges (8 cells across, 4 up and down)
h_7d    lda G_BASE+$14ca
        sta sp2
        lda G_BASE+$14cb
        sta sp2+1
        lda #0
        sta sc_f
        lda #8
        sta sc_bit
s7_l    lda G_BASE+$149c
        and sc_bit
        bne s7_go
        jmp s7_n
s7_go
        lda sc_f
        and #$f0
        sta sc_f
        lda G_BASE+$7ca         ; 1: room on the left
        cmp G_BASE+$7be
        bpl s7_1
        lda #1
        jsr sc_or
s7_1    ldy #A_X                ; 4: hero near the left edge
        lda (sp2),y
        sec
        sbc G_BASE+$7be
        sec
        sbc #9
        bpl s7_2
        lda #4
        jsr sc_or
s7_2    lda G_BASE+$7ce         ; 2: room on the right
        cmp G_BASE+$7c2
        bmi s7_3
        lda #2
        jsr sc_or
s7_3    lda G_BASE+$7c2         ; 8: hero near the right edge
        sec
        ldy #A_X
        sbc (sp2),y
        sec
        sbc #9
        bpl s7_4
        lda #8
        jsr sc_or
s7_4    lda sc_bit
        cmp #1
        beq s7_up
        cmp #2
        beq s7_dn
        cmp #4
        beq s7_lf
        ; right
        lda sc_f
        and #$0a
        cmp #$0a
        bne s7_n
        lda G_BASE+$7ce
        sec
        sbc #$23
        sta t0
        lda G_BASE+$7be
        cmp t0
        bpl s7_n
        inc G_BASE+$7be
        lda #$10
        bne s7_or
s7_lf   lda sc_f
        and #5
        cmp #5
        bne s7_n
        lda G_BASE+$7ca
        cmp G_BASE+$7be
        bpl s7_n
        dec G_BASE+$7be
        lda #$20
        bne s7_or
s7_up   lda G_BASE+$7cc         ; room above, hero within 4 of the top
        cmp G_BASE+$7c0
        bpl s7_n
        ldy #A_Y
        lda (sp2),y
        sec
        sbc G_BASE+$7c0
        sec
        sbc #5
        bpl s7_n
        dec G_BASE+$7c0
        lda #$80
        bne s7_or
s7_dn   lda G_BASE+$7d0         ; room below, hero within 4 of the bottom
        cmp G_BASE+$7c4
        bmi s7_n
        lda G_BASE+$7c4
        sec
        ldy #A_Y
        sbc (sp2),y
        sec
        sbc #5
        bpl s7_n
        lda G_BASE+$7d0
        sec
        sbc #$0e
        sta t0
        lda G_BASE+$7c0
        cmp t0
        bpl s7_n
        inc G_BASE+$7c0
        lda #$40
s7_or   jsr sc_or
        jsr h_87
s7_n    lsr sc_bit
        beq s7_e
        jmp s7_l
s7_e
        lda sc_f
        and #$f0
        beq s7_x
        ldx #0                  ; scrolled: the party is not half way
s7_p    lda ACT0+A_F2,x
        and #$fe
        sta ACT0+A_F2,x
        lda ACT0+A_FR,x
        eor #1
        sta ACT0+A_FR,x
        txa
        clc
        adc #18
        tax
        cpx #54
        bne s7_p
        lda G_BASE+$1330
        ora #4
        sta G_BASE+$1330
s7_x    rts
sc_or   ora sc_f
        sta sc_f
        rts
sc_f    dta 0
sc_bit  dta 0
ccache  :1080 dta 0             ; the view's cells as drawn (36 x 15 words)
