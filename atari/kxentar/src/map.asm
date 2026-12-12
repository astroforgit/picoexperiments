; Map engine: scenes (KXSEQ), maps (KXMAP), actors and their movement
; scripts, events and the walking loop (host 8c).  The view is drawn by
; src/view.asm.  PC routines named in HOSTS.md ("Map engine").
;
; Actors live in G at ACT0 (the PC's DS:0x144c), 18 bytes each, up to 32;
; G+7BA points past the last one.  Pointers the PC keeps in G (sections
; G+14BC.., hero G+14CA) hold Atari addresses here.  All map coordinates
; fit in a signed byte (maps are at most 109 x 120 cells).

SEQBUF  = $6000             ; KXSEQ entry (<= 3.7 KB)
SEQB    = SEQBUF-$28        ; section offsets count from here
V_MAP   = $5b000            ; map cells, words (bit 15: wall)
ACT0    = G_BASE+$57a
ACTN    = 32

A_X     = 0                 ; actor fields
A_Y     = 2
A_W     = 4
A_H     = 6
A_FR    = 8                 ; frame: direction * 2 + step
A_FL    = 9                 ; $80 hidden, 1 active, 2 solid, 4 player
A_TY    = 10
A_SC    = 11                ; movement script, position
A_PS    = 12
A_DIR   = 14                ; current move and repeat count
A_CNT   = 15
A_F2    = 16                ; 1 half step, 2 second idle frame, $10
A_MV    = 17                ; directions of the last move (1 2 4 8)


.macro  GW8 addr            ; A = byte
        lda G_BASE+:addr
.endm

; ------------------------------------------------------------ helpers
; ap = actor A
act_ptr tax
        lda act_lo,x
        sta ap
        lda act_hi,x
        sta ap+1
        rts
act_lo  :ACTN dta <(ACT0+#*18)
act_hi  :ACTN dta >(ACT0+#*18)

; next actor: ap += 18; C = 1 at the end (G+7BA)
act_nxt clc
        lda ap
        adc #18
        sta ap
        bcc *+4
        inc ap+1
act_end lda ap+1
        cmp G_BASE+$7bb
        bne ae_x
        lda ap
        cmp G_BASE+$7ba
ae_x    rts

; open the stream of directory entry A of table X/Y; C = 1 if missing
dir_open
        stx p0
        sty p0+1
        sta t0
        lda #0
        sta t1
        asl t0
        rol t1
        asl t0
        rol t1
        clc
        lda p0
        adc t0
        sta p0
        lda p0+1
        adc t1
        sta p0+1
        lda #DIR_BANK
        sta cbank
        sta CARTSEL
        ldy #3
        lda (p0),y
        bne dop_1
        sec
        rts
dop_1    ldy #1
        lda (p0),y
        tax
        iny
        lda (p0),y
        sta t2
        ldy #0
        lda (p0),y
        ldy t2
        jsr sr_open
        clc
        rts

; t2:t3 = A * X
mul8    sta m8_a
        stx t2
        lda #0
        ldx #8
        lsr t2
m8_l    bcc m8_n
        clc
        adc m8_a
m8_n    ror
        ror t2
        dex
        bne m8_l
        sta t3
        rts
m8_a    dta 0

; window at map cell (row A, column t4); Y = 0
mcell   ldx G_BASE+$7c6
        jsr mul8
        clc
        lda t2
        adc t4
        sta t2
        bcc *+4
        inc t3
        asl t2
        rol t3
        lda t2
        sta va0
        clc
        lda t3
        adc #>V_MAP
        sta va1
        lda #^V_MAP
        adc #0
        sta va2
        jmp vseek

; vp += 2 (and the next window bank)
vadv2   clc
        lda vp
        adc #2
        sta vp
        bcc va2_x
        inc vp+1
        lda vp+1
        cmp #>(MEMW+$1000)
        bne va2_x
        jsr vnext
va2_x   rts

; (ap),y word += signed A
addw    ldx #0
        ora #0
        bpl aw_1
        dex
aw_1    clc
        adc (ap),y
        sta (ap),y
        iny
        txa
        adc (ap),y
        sta (ap),y
        rts

; ------------------------------------------------------------ 4f: scene
h_4f    lda ha
        sta G_BASE+$136e
        lda ha+1
        sta G_BASE+$136f
        lda ha
        ldx #<($8000+SEQ_DIR)
        ldy #>($8000+SEQ_DIR)
        jsr dir_open
        bcc s4_1
        rts
s4_1    lda #<SEQBUF
        sta p1
        lda #>SEQBUF
        sta p1+1
        ldx #$0f
        ldy #0
s4_c    jsr sr_get
        sta (p1),y
        iny
        bne s4_c
        inc p1+1
        dex
        bne s4_c
        ldx #0                  ; section pointers G+14BC..
s4_p    clc
        lda SEQBUF,x
        adc #<SEQB
        sta G_BASE+$14bc,x
        lda SEQBUF+1,x
        adc #>SEQB
        sta G_BASE+$14bd,x
        inx
        inx
        cpx #14
        bne s4_p
        lda G_BASE+$14c0        ; script 0: bytes 2 and 4 = $c1, $c3
        sta p1
        lda G_BASE+$14c1
        sta p1+1
        ldy #0
        lda (p1),y
        clc
        adc #<SEQB
        tax
        iny
        lda (p1),y
        adc #>SEQB
        stx p1
        sta p1+1
        ldy #2
        lda #$c1
        sta (p1),y
        ldy #4
        lda #$c3
        sta (p1),y
        ; actors from the people list (16 bytes each, $ff ends)
        lda G_BASE+$14c2
        sta mp
        lda G_BASE+$14c3
        sta mp+1
        lda #<ACT0
        sta ap
        lda #>ACT0
        sta ap+1
        lda #0
        sta s4_n
s4_a    lda G_BASE+$1493
        bne s4_nx
        ldy #1                  ; x, y
s4_xy   lda (mp),y
        dey
        sta (ap),y
        iny
        iny
        cpy #5
        bne s4_xy
        lda #0
        ldy #A_W
        sta (ap),y
        iny
        sta (ap),y
        iny
        sta (ap),y
        iny
        sta (ap),y
        ldx #11
s4_m    ldy pl_src,x
        lda (mp),y
        ldy pl_dst,x
        sta (ap),y
        dex
        bpl s4_m
s4_nx   inc s4_n
        jsr act_nxt
        clc
        lda mp
        adc #16
        sta mp
        bcc *+4
        inc mp+1
        ldy #0
        lda (mp),y
        cmp #$ff
        beq s4_e
        lda s4_n
        cmp #ACTN
        bcc s4_a
s4_e    lda ap
        sta G_BASE+$7ba
        lda ap+1
        sta G_BASE+$7bb
        lda s4_n
        sta G_BASE+$7bc
        lda #0
        sta G_BASE+$7bd
        jsr act_size
        lda G_BASE+$10c         ; companions not with the party: hidden
        bne s4_h2
        lda #1
        jsr act_ptr
        jsr act_hide
s4_h2   lda G_BASE+$133
        bne s4_h3
        lda #2
        jsr act_ptr
        jsr act_hide
s4_h3   lda #1
        sta map_seq
        rts
s4_n    dta 0
pl_src  dta 11,12,10,0,6,7,8,9,13,14,15,5
pl_dst  dta 4,6,8,9,10,11,12,13,14,15,16,17
map_seq dta 0                   ; a scene is loaded
map_ok  dta 0                   ; a map is loaded

act_hide
        ldy #A_FL
        lda (ap),y
        ora #$80
        sta (ap),y
        rts

; every actor's width and height from its sprite (f_57d3)
act_size
        lda #<ACT0
        sta ap
        lda #>ACT0
        sta ap+1
asz_l   jsr act_end
        bcs asz_x
        jsr act_def
        ldy #0
        lda (p1),y
        ldy #A_W
        sta (ap),y
        ldy #1
        lda (p1),y
        ldy #A_W+1
        sta (ap),y
        ldy #2
        lda (p1),y
        ldy #A_H
        sta (ap),y
        ldy #3
        lda (p1),y
        ldy #A_H+1
        sta (ap),y
        jsr act_nxt
        jmp asz_l
asz_x   rts

; p1 = sprite definition of actor ap: width, height (words), cells (f_57ef)
act_def lda #0
        sta t1
        ldy #A_TY
        lda (ap),y
        asl
        rol t1
        asl
        rol t1
        asl
        rol t1
        clc
        ldy #A_FR
        adc (ap),y
        bcc *+4
        inc t1
        clc
        adc G_BASE+$14be
        sta p1
        lda t1
        adc G_BASE+$14bf
        sta p1+1
        ldy #0
        lda (p1),y
        asl
        sta t0
        lda #0
        rol
        sta t1
        clc
        lda t0
        adc G_BASE+$14bc
        sta p1
        lda t1
        adc G_BASE+$14bd
        sta p1+1
        ldy #0
        lda (p1),y
        clc
        adc #<SEQB
        tax
        iny
        lda (p1),y
        adc #>SEQB
        sta p1+1
        stx p1
        rts

; ------------------------------------------------------------ 55: map
h_55    lda ha
        ldx #<($8000+MAP_DIR)
        ldy #>($8000+MAP_DIR)
        jsr dir_open
        bcc h55_0
        jmp h55_e
h55_0   lda #0
        ldx #3
h55_z   sta G_BASE+$7ca,x
        dex
        bpl h55_z
        jsr sr_get
        sta G_BASE+$7c6
        jsr sr_get
        sta G_BASE+$7c7
        jsr sr_get
        sta G_BASE+$7c8
        jsr sr_get
        sta G_BASE+$7c9
        lda G_BASE+$1493
        bne h55_1
        ldx G_BASE+$7c6
        dex
        stx G_BASE+$7ce
        lda #0
        sta G_BASE+$7cf
        sta G_BASE+$7d1
        ldx G_BASE+$7c8
        dex
        stx G_BASE+$7d0
h55_1   lda G_BASE+$7c6         ; cells to go
        ldx G_BASE+$7c8
        jsr mul8
        lda t2
        sta cnt0
        lda t3
        sta cnt1
        lda #<V_MAP
        sta va0
        lda #>V_MAP
        sta va1
        lda #^V_MAP
        sta va2
        jsr vseek
h55_l   jsr sr_get              ; cell, bit 14: repeated (count byte)
        sta t4
        jsr sr_get
        sta t5
        and #$40
        beq h55_s
        lda t5
        and #$bf
        sta t5
        jsr sr_get
        sta t6
        bne h55_r
h55_s   lda #1
        sta t6
h55_r   lda t4                  ; write it t6 times (no more than left)
        ldy #0
        sta (vp),y
        lda t5
        iny
        sta (vp),y
        jsr vadv2
        lda cnt0
        bne *+4
        dec cnt1
        dec cnt0
        lda cnt0
        ora cnt1
        beq h55_d
        dec t6
        bne h55_r
        beq h55_l
h55_d   lda #1
        sta map_ok
h55_e   lda ha
        sta G_BASE+$136a
        lda ha+1
        sta G_BASE+$136b
        jsr cc_clear
        lda G_BASE+$1330
        ora #$10
        sta G_BASE+$1330
        lda G_BASE+$1331
        ora #$01
        sta G_BASE+$1331
        rts

; ------------------------------------------------------------ f / 13: entry
; f(n): view, hero position and direction from entry n of section 5;
; 13(n): only the party and bounds
h_13    lda #1
        bne hf_0
h_f     lda #0
hf_0    sta t5
        lda ha
        ldx #18
        jsr mul8
        clc
        lda t2
        adc G_BASE+$14c6
        sta mp
        lda t3
        adc G_BASE+$14c7
        sta mp+1
        lda #<ACT0
        sta ap
        lda #>ACT0
        sta ap+1
        lda t5
        bne hf_1
        ldy #0
        lda (mp),y
        sta G_BASE+$7be
        iny
        lda (mp),y
        sta G_BASE+$7bf
        iny
        lda (mp),y
        sta G_BASE+$7c0
        iny
        lda (mp),y
        sta G_BASE+$7c1
        iny                     ; hero = entry + G+1390 / 1392
        lda (mp),y
        clc
        adc G_BASE+$1390
        ldy #A_X
        sta (ap),y
        ldy #5
        lda (mp),y
        adc G_BASE+$1391
        ldy #A_X+1
        sta (ap),y
        ldy #6
        lda (mp),y
        clc
        adc G_BASE+$1392
        ldy #A_Y
        sta (ap),y
        ldy #7
        lda (mp),y
        adc G_BASE+$1393
        ldy #A_Y+1
        sta (ap),y
        ldy #8
        lda (mp),y
        ldy #A_FR
        sta (ap),y
hf_1    ldx #0                  ; companions on the hero
hf_c    lda ACT0,x
        sta ACT0+18,x
        sta ACT0+36,x
        inx
        cpx #4
        bne hf_c
        lda ACT0+A_FR
        sta ACT0+18+A_FR
        sta ACT0+36+A_FR
        lda #$fe
        and ACT0+A_F2
        sta ACT0+A_F2
        lda #$fe
        and ACT0+18+A_F2
        sta ACT0+18+A_F2
        lda #$fe
        and ACT0+36+A_F2
        sta ACT0+36+A_F2
        ; trail: entries 0-9 = the hero, 10 = old entry 1
        ldx #4
hf_t0   lda trail+5,x
        sta trail+50,x
        dex
        bpl hf_t0
        jsr trail0
        ldx #0
hf_t    lda trail,x
        sta trail+5,x
        inx
        cpx #45
        bne hf_t
        ldy #10                 ; bounds G+7CA..7D1
        ldx #0
hf_b    lda (mp),y
        sta G_BASE+$7ca,x
        iny
        inx
        cpx #8
        bne hf_b
        lda G_BASE+$1330
        ora #8
        sta G_BASE+$1330
; 87: end of the view
h_87    clc
        lda G_BASE+$7be
        adc #$24
        sta G_BASE+$7c2
        lda G_BASE+$7bf
        adc #0
        sta G_BASE+$7c3
        clc
        lda G_BASE+$7c0
        adc #$0f
        sta G_BASE+$7c4
        lda G_BASE+$7c1
        adc #0
        sta G_BASE+$7c5
        rts

; trail[0] = hero frame, x, y (f_5c50)
trail0  lda ACT0+A_FR
        sta trail
        ldx #3
tr0_l   lda ACT0,x
        sta trail+1,x
        dex
        bpl tr0_l
        rts
; trail entries 0-9 -> 1-10 (f_5c64)
trail_sh
        ldx #49
trs_l   lda trail,x
        sta trail+5,x
        dex
        bpl trs_l
        rts
trail   :55 dta 0

; ------------------------------------------------------------ small hosts
; 11(actor, script): new movement script
h_11    lda ha
        jsr act_ptr
        ldy #A_SC
        lda ha+2
        sta (ap),y
        lda #0
        iny
        sta (ap),y
        ldy #A_DIR
        sta (ap),y
        iny
        sta (ap),y
        rts
; d(actor): show, e(actor): hide
h_d     lda ha
        jsr act_ptr
        ldy #A_FL
        lda (ap),y
        and #$7f
        sta (ap),y
        rts
h_e     lda ha
        jsr act_ptr
        jmp act_hide

; 12: the hero's area (section 6 rectangles: x0 y0 x1 y1 code) or -1
h_12    lda G_BASE+$14c8
        sta mp
        lda G_BASE+$14c9
        sta mp+1
h12_l   ldy #0
        lda (mp),y
        iny
        and (mp),y
        cmp #$ff
        beq h12_n
        ldy #0
        lda ACT0+A_X
        cmp (mp),y
        bmi h12_s
        ldy #4
        lda (mp),y
        cmp ACT0+A_X
        bmi h12_s
        ldy #2
        lda ACT0+A_Y
        cmp (mp),y
        bmi h12_s
        ldy #6
        lda (mp),y
        cmp ACT0+A_Y
        bmi h12_s
        ldy #8
        lda (mp),y
        sta hret
        iny
        lda (mp),y
        sta hret+1
        rts
h12_s   clc
        lda mp
        adc #10
        sta mp
        bcc h12_l
        inc mp+1
        bne h12_l
h12_n   lda #$ff
        sta hret
        sta hret+1
        rts

; 19(timer, ms) / 1a(timer): 1 when the time is up (and start again);
; 1b(ms): wait.  Timers: frame count, period in frames
h_19    jsr hms_fr
        ldy #2
        sta (ha),y
        lda frames
        ldy #0
        sta (ha),y
        tya                     ; (+1: host 1c's last count)
        iny
        sta (ha),y
        rts
h_1a    ldy #0
        lda frames
        sec
        sbc (ha),y
        ldy #2
        cmp (ha),y
        lda #0
        sta hret+1
        bcc h1a_x
        lda frames
        ldy #0
        sta (ha),y
        lda #1
h1a_x   sta hret
        rts
h_1b    lda ha
        sta t0
        lda ha+1
        sta t1
        jsr ms_fr
        tax
        beq h1b_x
h1b_l   jsr wait_frame
        dex
        bne h1b_l
h1b_x   rts
; A = ms (ha+2) / 20, at least 1
hms_fr  lda ha+2
        sta t0
        lda ha+3
        sta t1
ms_fr   ldx #0
mf_l    lda t0
        sec
        sbc #20
        tay
        lda t1
        sbc #0
        bcc mf_x
        sta t1
        sty t0
        inx
        bne mf_l
        dex
mf_x    txa
        bne *+4
        lda #1
        rts

; music: none
h_23
h_1d    rts

; ------------------------------------------------------------ collisions
; C = 1 if a wall is under the bottom row of actor ap (f_5bbd)
map_wall
        ldy #A_X
        lda (ap),y
        sta t4
        ldy #A_H
        lda (ap),y
        clc
        ldy #A_Y
        adc (ap),y
        sec
        sbc #1
        jsr mcell
        ldy #A_W
        lda (ap),y
        tax
        beq mw_n
mw_l    ldy #1
        lda (vp),y
        bmi mw_y
        jsr vadv2
        dex
        bne mw_l
mw_n    clc
        rts
mw_y    sec
        rts

; C = 1 and A = index if a solid actor overlaps ap (f_5be4); the party
; only meets actors 3 and up
act_hit lda #0
        ldx #<ACT0
        ldy #>ACT0
        lda ap+1
        cmp #>(ACT0+54)
        bne ah_0
        lda ap
        cmp #<(ACT0+54)
ah_0    lda #0
        bcs ah_1
        lda #3
        ldx #<(ACT0+54)
        ldy #>(ACT0+54)
ah_1    sta ah_i
        stx sp2
        sty sp2+1
        ldy #A_X                ; right and bottom edges of ap
        lda (ap),y
        ldy #A_W
        clc
        adc (ap),y
        sta ah_r
        ldy #A_Y
        lda (ap),y
        ldy #A_H
        clc
        adc (ap),y
        sta ah_b
ah_l    lda sp2+1
        cmp G_BASE+$7bb
        bne ah_2
        lda sp2
        cmp G_BASE+$7ba
ah_2    bcs ah_no
        lda sp2
        cmp ap
        bne ah_3
        lda sp2+1
        cmp ap+1
        beq ah_nx
ah_3    ldy #A_FL
        lda (sp2),y
        bmi ah_nx
        and #2
        beq ah_nx
        ldy #A_X                ; s.x < ap right, s.x + s.w > ap.x
        lda (sp2),y
        cmp ah_r
        bpl ah_nx
        ldy #A_W
        clc
        adc (sp2),y
        ldy #A_X
        sec
        sbc (ap),y
        beq ah_nx
        bmi ah_nx
        ldy #A_Y
        lda (sp2),y
        cmp ah_b
        bpl ah_nx
        ldy #A_H
        clc
        adc (sp2),y
        ldy #A_Y
        sec
        sbc (ap),y
        beq ah_nx
        bmi ah_nx
        lda ah_i
        sec
        rts
ah_nx   inc ah_i
        clc
        lda sp2
        adc #18
        sta sp2
        bcc ah_l
        inc sp2+1
        bne ah_l
ah_no   clc
        rts
ah_i    dta 0
ah_r    dta 0
ah_b    dta 0

; C = 1 if actor ap can not stand where it is (f_5ba5)
collide jsr map_wall
        bcs col_x
        jmp act_hit
col_x   rts

; move by mdx, mdy; C = 1 (and back) if blocked (f_5b8a)
try_mv  ldy #A_X
        lda mdx
        jsr addw
        ldy #A_Y
        lda mdy
        jsr addw
        jsr collide
        bcc tm_ok
        lda #0
        sec
        sbc mdx
        ldy #A_X
        jsr addw
        lda #0
        sec
        sbc mdy
        ldy #A_Y
        jsr addw
        sec
        rts
tm_ok   inc c14
        clc
        rts
mdx     dta 0
mdy     dta 0
c14     dta 0

; ------------------------------------------------------------ moves
; frame direction A (0 2 4 6), keep the step bit
set_dir sta t0
        ldy #A_FR
        lda (ap),y
        and #1
        ora t0
        sta (ap),y
        rts

; C = 1 unless y > G+7CC
chk_up  ldy #A_Y
        lda G_BASE+$7cc
        cmp (ap),y
        bmi cu_n
        sec
        rts
cu_n    clc
        rts
; C = 1 unless y < G+7D0 - 1
chk_dn  ldy #A_Y
        lda (ap),y
        clc
        adc #1
        cmp G_BASE+$7d0
        bmi cu_n
        sec
        rts
chk_lf  ldy #A_X
        lda G_BASE+$7ca
        cmp (ap),y
        bmi cu_n
        sec
        rts
chk_rt  ldy #A_X
        lda (ap),y
        clc
        adc #1
        cmp G_BASE+$7ce
        bmi cu_n
        sec
        rts

mu_r    rts
mv_up   lda #0
        jsr set_dir
        jsr chk_up
        bcs mu_r
        lda #1
        ldx #0
        ldy #$ff
        bne mv_v
mv_dn   lda #2
        jsr set_dir
        jsr chk_dn
        bcs mu_r
        lda #2
        ldx #0
        ldy #1
mv_v    jsr mv_try
        bcc mv_ok
        jsr mv_hero
        bcc mv_no
        ; blocked: step aside left (4) or right (8) first
        jsr chk_lf
        bcs mvv_2
        lda #$ff
        jsr side_x
        bcs mvv_2
        lda #4
        bne mv_or
mvv_2   jsr chk_rt
        bcs mv_no
        lda #1
        jsr side_x
        bcs mv_no
        lda #8
        bne mv_or

mv_lf   lda #4
        jsr set_dir
        jsr chk_lf
        bcs mv_ret
        lda #4
        ldx #$ff
        ldy #0
        beq mv_h
mv_rt   lda #6
        jsr set_dir
        jsr chk_rt
        bcs mv_ret
        lda #8
        ldx #1
        ldy #0
mv_h    jsr mv_try
        bcc mv_ok
        jsr mv_hero
        bcc mv_no
        jsr chk_up
        bcs mvh_2
        lda #$ff
        jsr side_y
        bcs mvh_2
        lda #1
        bne mv_or
mvh_2   jsr chk_dn
        bcs mv_no
        lda #1
        jsr side_y
        bcs mv_no
        lda #2
        bne mv_or

mv_no   lda #0
        ldy #A_MV
        sta (ap),y
        rts
mv_or   ldy #A_MV
        ora (ap),y
        sta (ap),y
mv_ok   ldy #A_F2               ; moved: half step drawn (f_5a77)
        lda (ap),y
        ora #$11
        sta (ap),y
mv_ret  rts

; A = move bits, X/Y = dx/dy: store and try
mv_try  stx mdx
        sty mdy
        ldy #A_MV
        sta (ap),y
        jmp try_mv
; C = 1 for the player not standing on an event rectangle
mv_hero ldy #A_FL
        lda (ap),y
        and #4
        beq mh_n
        jsr evt_rect
        and evt_hi
        cmp #$ff
        bne mh_n
        sec
        rts
mh_n    clc
        rts

; step aside by A in x (side_x) or y (side_y), then try the move again;
; C = 1 (and back) if that fails
side_x  sta sdm_d
        ldy #A_X
        jmp sdm_go
side_y  sta sdm_d
        ldy #A_Y
sdm_go   sty sdm_f
        jsr addw
        jsr collide
        bcs sdm_bk
        jsr try_mv
        bcc sdg_x
sdm_bk   lda #0
        sec
        sbc sdm_d
        ldy sdm_f
        jsr addw
        sec
sdg_x    rts
sdm_d    dta 0
sdm_f    dta 0

; diagonals: A = direction byte cl | ch << 4 ... (f_5ae8 and on)
mv_ul   lda #0
        ldx #4
        jsr set_dir2
        jsr chk_up
        bcs mv_ret
        jsr chk_lf
        bcs mv_ret
        lda #5
        ldx #$ff
        ldy #$ff
        bne mv_d
mv_ur   lda #0
        ldx #6
        jsr set_dir2
        jsr chk_up
        bcs mv_ret
        jsr chk_rt
        bcs mv_ret
        lda #9
        ldx #1
        ldy #$ff
        bne mv_d
md_r    rts
mv_dl   lda #2
        ldx #4
        jsr set_dir2
        jsr chk_dn
        bcs md_r
        jsr chk_lf
        bcs md_r
        lda #6
        ldx #$ff
        ldy #1
        bne mv_d
mv_dr   lda #2
        ldx #6
        jsr set_dir2
        jsr chk_dn
        bcs md_r
        jsr chk_rt
        bcs md_r
        lda #10
        ldx #1
        ldy #1
mv_d    pha
        stx mdx
        sty mdy
        jsr try_mv
        pla
        bcs md_x
        ldy #A_MV
        sta (ap),y
        jmp mv_ok
md_x    rts
; keep the facing if it is A or X, else face A (f_5dde)
set_dir2
        sta t0
        stx t1
        ldy #A_FR
        lda (ap),y
        and #6
        cmp t0
        beq sd2_1
        cmp t1
        beq sd2_1
        lda t0
sd2_1   jmp set_dir

; step frame after a move (f_597d)
anim_t  lda G_BASE+$1480
        ora c14
        beq at_x
fr_flip ldy #A_FR
        lda (ap),y
        eor #1
        sta (ap),y
at_x    rts

; ------------------------------------------------------------ actor step
; C = 1: second half of a step, nothing else this tick (f_5c3c)
half_chk
        ldy #A_F2
        lda (ap),y
        and #3
        beq hc_n
        lda (ap),y
        and #$fc
        sta (ap),y
        jsr fr_flip
        lda G_BASE+$14a6
        bne hc_n
        sec
        rts
hc_n    clc
        rts

; one tick of actor ap (f_588f)
act_step
as_top  ldy #A_CNT
        lda (ap),y
        bne as_cn
        jmp as_scr
as_cn
        jsr half_chk
        bcs as_x
        lda ap
        cmp G_BASE+$14ca
        bne as_1
        lda ap+1
        cmp G_BASE+$14cb
        bne as_1
        lda #1
        sta G_BASE+$1499
as_1    ldy #A_CNT
        lda (ap),y
        cmp #$0f
        beq as_2
        sec
        sbc #1
        sta (ap),y
as_2    lda #0
        sta c14
        ldy #A_DIR
        lda (ap),y
        and #15
        asl
        tax
        lda as_tab+1,x
        pha
        lda as_tab,x
        pha
as_x    rts
as_tab  dta a(as_stop-1,as_up-1,as_dn-1,as_lf-1,as_rt-1,as_idle-1,as_hero-1)
        dta a(as_f2-1,as_ul-1,as_ur-1,as_dl-1,as_dr-1)
        dta a(as_stop-1,as_stop-1,as_stop-1,as_stop-1)
as_up   jsr mv_up
        jmp anim_t
as_dn   jsr mv_dn
        jmp anim_t
as_lf   jsr mv_lf
        jmp anim_t
as_rt   jsr mv_rt
        jmp anim_t
as_ul   jsr mv_ul
        jmp anim_t
as_ur   jsr mv_ur
        jmp anim_t
as_dl   jsr mv_dl
        jmp anim_t
as_dr   jsr mv_dr
        jmp anim_t
as_stop lda #0
        ldy #A_PS
        sta (ap),y
        ldy #A_CNT
        sta (ap),y
        rts
as_idle lda G_BASE+$1480        ; (f_595f)
        bne ai_1
        lda G_BASE+$148f
        beq ai_2
        ldy #A_F2
        lda (ap),y
        and #$10
        beq ai_2
ai_1    jsr fr_flip
ai_2    ldy #A_F2
as_f2x  lda (ap),y
        eor #2
        sta (ap),y
        rts
as_f2   ldy #A_F2
        bne as_f2x

; next byte of the movement script
as_scr  jsr half_chk
        bcc as_s0
        rts
as_s0
        ldy #A_SC
        lda (ap),y
        asl
        tay
        lda G_BASE+$14c0
        sta tp
        lda G_BASE+$14c1
        sta tp+1
        lda (tp),y
        clc
        adc #<SEQB
        tax
        iny
        lda (tp),y
        adc #>SEQB
        stx tp
        sta tp+1
        ldy #A_PS
        lda (ap),y
        tay
        lda (tp),y
        cmp #$ff
        bne as_op
        ldy #A_PS               ; end: from the start (once)
        lda (ap),y
        tax
        lda #0
        sta (ap),y
        txa
        bne as_scr
        rts
as_op   tax
        ldy #A_PS
        lda (ap),y
        clc
        adc #1
        sta (ap),y
        txa
        and #15
        sta t5
        txa
        lsr
        lsr
        lsr
        lsr
        cmp #$0f
        bne as_o2
        lda t5                  ; $f0-$f7 frame, $f8 solid, $f9 not solid
        cmp #8
        bcs as_o1
        ldy #A_FR
        sta (ap),y
        rts
as_o1   bne as_o11
        ldy #A_FL
        lda (ap),y
        ora #2
        sta (ap),y
        rts
as_o11  cmp #9
        bne as_x2
        ldy #A_FL
        lda (ap),y
        and #$fd
        sta (ap),y
as_x2   rts
as_o2   cmp #$0c                ; $cn: follow the hero's trail
        bne as_o3
        lda t5
        asl
        asl
        adc t5
        tax                     ; entry n + 1
        lda trail+5,x
        ldy #A_FR
        sta (ap),y
        ldy #0
as_tr   lda trail+6,x
        sta (ap),y
        inx
        iny
        cpy #4
        bne as_tr
        lda G_BASE+$14ca
        sta tp
        lda G_BASE+$14cb
        sta tp+1
        ldy #A_F2
        lda (tp),y
        sta (ap),y
        rts
as_o3   cmp #$0e                ; $en: a random direction
        bne as_o4
        lda RANDOM
        and #3
        clc
        adc #1
as_o4   ldy #A_DIR
        sta (ap),y
        lda t5
        bne *+4
        lda #1
        ldy #A_CNT
        sta (ap),y
        jmp as_top

; the player's move (f_59b8)
as_hero jsr trail0
        lda G_BASE+$1498
        bne ah_9
        lda G_BASE+$132e
        and #15
        beq ah_none
        pha
        lda #0
        ldy #A_MV
        sta (ap),y
        ldy #A_F2
        lda (ap),y
        and #$fe
        sta (ap),y
        pla
        asl
        tax
        lda hk_tab+1,x
        pha
        lda hk_tab,x
        pha
        rts
as_herox
        ldy #A_MV
        lda (ap),y
        sta G_BASE+$149c
        beq ah_nm
        jsr mv_ok
        jmp ah_ev
ah_nm   lda G_BASE+$14a3
        bne ah_9
ah_ev   jsr evt_chk
        jmp ah_9
ah_none lda G_BASE+$14a3
        bne ah_9
        jsr evt_r
ah_9    jsr anim_t
        jsr trail_sh
        lda #0
        sta G_BASE+$132e
        sta G_BASE+$132f
        rts
hk_tab  dta a(hk_0-1,hk_up-1,hk_dn-1,hk_0-1,hk_lf-1,hk_ul-1,hk_dl-1,hk_0-1)
        dta a(hk_rt-1,hk_ur-1,hk_dr-1,hk_0-1,hk_0-1,hk_0-1,hk_0-1,hk_0-1)
hk_up   jsr as_up
        jmp as_herox
hk_dn   jsr as_dn
        jmp as_herox
hk_lf   jsr as_lf
        jmp as_herox
hk_rt   jsr as_rt
        jmp as_herox
hk_ul   jsr as_ul
        jmp as_herox
hk_ur   jsr as_ur
        jmp as_herox
hk_dl   jsr as_dl
        jmp as_herox
hk_dr   jsr as_dr
hk_0    jmp as_herox

; the player's tick: G+148B = moved (f_5862)
hero_step
        lda ap
        sta G_BASE+$14ca
        lda ap+1
        sta G_BASE+$14cb
        ldy #A_F2
        lda (ap),y
        sta hs_f2
        ldy #3
hs_s    lda (ap),y
        sta hs_xy,y
        dey
        bpl hs_s
        jsr act_step
        ldy #A_F2
        lda (ap),y
        eor hs_f2
        and #1
        sta t0
        ldy #3
hs_c    lda (ap),y
        cmp hs_xy,y
        beq hs_n
        lda #1
        sta t0
hs_n    dey
        bpl hs_c
        lda t0
        sta G_BASE+$148b
        lda G_BASE+$1498
        beq hs_x
        jmp evt_chk
hs_x    rts
hs_f2   dta 0
hs_xy   dta 0,0,0,0

; ------------------------------------------------------------ events
; A / evt_hi = actor in front of ap, or $ffff (f_5c76)
evt_ahead
        ldy #3
ea_s    lda (ap),y
        sta hs_xy,y
        dey
        bpl ea_s
        ldy #A_FR
        lda (ap),y
        lsr
        and #3
        sta t5
        tax
        lda dir_dx,x
        ldy #A_X
        jsr addw
        ldx t5
        lda dir_dy,x
        ldy #A_Y
        jsr addw
        jsr act_hit
        ldx #0
        bcs ea_1
        lda #$ff
        tax
ea_1    stx evt_hi
        pha
        ldy #3
ea_r    lda hs_xy,y
        sta (ap),y
        dey
        bpl ea_r
        pla
        rts
dir_dx  dta 0,0,$ff,1
dir_dy  dta $ff,1,0,0
evt_hi  dta 0

; A / evt_hi = event of the rectangle ap stands in, or $ffff (f_5c9e):
; section 4 (x0 y0 x1 y1 code words, code + 100), then the table at G+146A
; (x0 y0 x1 y1 directions code bytes)
evt_rect
        lda G_BASE+$14c4
        sta tp
        lda G_BASE+$14c5
        sta tp+1
er_l    ldy #0
        lda (tp),y
        iny
        and (tp),y
        cmp #$ff
        beq er_t
        ldy #A_X
        lda (ap),y
        ldy #0
        cmp (tp),y
        bcc er_n
        ldy #4
        lda (tp),y
        ldy #A_X
        cmp (ap),y
        bcc er_n
        ldy #A_Y
        lda (ap),y
        ldy #2
        cmp (tp),y
        bcc er_n
        ldy #6
        lda (tp),y
        ldy #A_Y
        cmp (ap),y
        bcc er_n
        ldy #9
        lda (tp),y
        tax
        dey
        lda (tp),y
        clc
        adc #100
        bcc *+3
        inx
        stx evt_hi
        rts
er_n    clc
        lda tp
        adc #10
        sta tp
        bcc er_l
        inc tp+1
        bne er_l
er_t    lda G_BASE+$146a
        sta tp
        lda G_BASE+$146b
        sta tp+1
        ora tp
        beq er_no
er_tl   ldy #0
        lda (tp),y
        cmp #$ff
        beq er_no
        ldy #A_X
        lda (ap),y
        ldy #0
        cmp (tp),y
        bcc er_tn
        ldy #2
        lda (tp),y
        ldy #A_X
        cmp (ap),y
        bcc er_tn
        ldy #A_Y
        lda (ap),y
        ldy #1
        cmp (tp),y
        bcc er_tn
        ldy #3
        lda (tp),y
        ldy #A_Y
        cmp (ap),y
        bcc er_tn
        ldy #A_FR
        lda (ap),y
        lsr
        and #3
        tax
        lda dir_bit,x
        ldy #4
        and (tp),y
        beq er_tn
        iny
        lda (tp),y
        ldx #0
        stx evt_hi
        rts
er_tn   clc
        lda tp
        adc #6
        sta tp
        bcc er_tl
        inc tp+1
        bne er_tl
er_no   lda #$ff
        sta evt_hi
        rts
dir_bit dta 1,2,4,8

; G+132C = new actor in front, else new rectangle event, else -1 (f_5d10)
evt_chk jsr evt_ahead
        ldx evt_hi
        cmp G_BASE+$7e4
        bne ec_1
        cpx G_BASE+$7e5
        beq ec_s
ec_1    sta G_BASE+$7e4
        stx G_BASE+$7e5
        cpx #$ff
        beq evt_r
        bne ec_set
ec_s    sta G_BASE+$7e4
        stx G_BASE+$7e5
evt_r   jsr evt_rect
        ldx evt_hi
        cmp G_BASE+$7e6
        bne er_1
        cpx G_BASE+$7e7
        bne er_1
        lda #$ff                ; the same as last time: none
        tax
        bne ec_set
er_1    sta G_BASE+$7e6
        stx G_BASE+$7e7
ec_set  sta G_BASE+$132c
        stx G_BASE+$132d
        rts
evt_clr lda #$ff                ; f_5d34
        sta G_BASE+$7e4
        sta G_BASE+$7e5
        sta G_BASE+$7e6
        sta G_BASE+$7e7
        rts

; ------------------------------------------------------------ c: tick
h_c     lda #0
        sta c14
        sta G_BASE+$148f
        inc G_BASE+$148e
        lda G_BASE+$148e
        cmp #8
        bcc hcn_0
        lda #0
        sta G_BASE+$148e
        inc G_BASE+$148f
hcn_0    lda #<ACT0
        sta ap
        lda #>ACT0
        sta ap+1
hcn_l    jsr act_end
        bcs hcn_e
        ldy #A_FL
        lda (ap),y
        bmi hcn_n
        lsr
        bcc hcn_n
        lda (ap),y
        and #4
        beq hcn_npc
        jsr hero_step
        jmp hcn_1
hcn_npc  jsr act_step
hcn_1    lda G_BASE+$1330
        ora #1
        sta G_BASE+$1330
hcn_n    jsr act_nxt
        jmp hcn_l
hcn_e   lda G_BASE+$132c
        sta hret
        lda G_BASE+$132d
        sta hret+1
        rts

; ------------------------------------------------------------ 8c: walking
; Until something happens; returns G+132C: an actor met (0-31), an event
; rectangle (100+), a command bar item (200+n), or 240: a battle.  One
; tick = G+800 ms (the PC's timer at DS:0x33A4).
h_8c    lda G_BASE+$14a0
        beq k8_0
        jsr h_6d
        lda #$ff
        sta G_BASE+$132c
        sta G_BASE+$132d
        jsr h_fe
        lda #0
        sta G_BASE+$14a0
k8_0    jsr k8_tset
k8_l    jsr wait_frame
        lda G_BASE+$1330
        ora G_BASE+$1331
        beq k8_1
        jsr h_7e
k8_1    jsr map_input
        jsr k8_done
        bcc k8_w
        jmp k8_x
k8_w    lda frames              ; tick due?
        sec
        sbc k8_t0
        cmp k8_per
        bcs k8_tick
        lda G_BASE+$132e
        ora G_BASE+$132f
        ora G_BASE+$1334
        ora G_BASE+$1335
        beq k8_l
        bne k8_w
k8_tick jsr k8_tset
        lda G_BASE+$426
        beq k8_2
        lda G_BASE+$29c
        beq k8_1a
        dec G_BASE+$426
k8_1a   lda G_BASE+$29c
        eor #1
        sta G_BASE+$29c
        jsr h_fe
k8_2    lda ACT0+A_F2           ; the hero half way: finish the step
        lsr
        bcc k8_3
        jsr h_c
        jmp k8_e
k8_3    lda G_BASE+$132e
        ora G_BASE+$132f
        beq k8_4
        lda #0
        sta G_BASE+$1334
        sta G_BASE+$1335
k8_4    jsr h_c
        lda #0
        sta G_BASE+$132e
        sta G_BASE+$132f
        lda G_BASE+$148b        ; moved: count towards a battle
        beq k8_e
        lda G_BASE+$14a1
        ora G_BASE+$20e
        ora G_BASE+$42e
        bne k8_e
        lda G_BASE+$1347
        bne k8_6
        lda G_BASE+$1346
        cmp #1
        bne k8_6
        lda G_BASE+$7ec
        ora G_BASE+$7ed
        beq k8_6
        lda G_BASE+$7ec
        bne *+5
        dec G_BASE+$7ed
        dec G_BASE+$7ec
        lda G_BASE+$7ec
        ora G_BASE+$7ed
        bne k8_e
k8_6    ldx #8
        lda G_BASE+$1347
        bne k8_7
        lda G_BASE+$1346
        cmp #2
        bne k8_7
        ldx #5
k8_7    txa
        clc
        adc G_BASE+$7f2
        sta G_BASE+$7f2
        bcc *+5
        inc G_BASE+$7f3
        lda G_BASE+$7f2
        cmp G_BASE+$7f0
        lda G_BASE+$7f3
        sbc G_BASE+$7f1
        bcc k8_e
        lda #$f0
        sta hret
        lda #0
        sta hret+1
        rts
k8_e    jsr k8_done
        bcs k8_x
        jmp k8_l
k8_x    lda G_BASE+$132c
        sta hret
        lda G_BASE+$132d
        sta hret+1
        rts
k8_tset lda frames
        sta k8_t0
        lda G_BASE+$800
        sta t0
        lda G_BASE+$801
        sta t1
        jsr ms_fr
        sta k8_per
        rts
k8_t0   dta 0
k8_per  dta 0

; C = 1: leave the loop (f_0914)
k8_done lda G_BASE+$132d
        bmi kd_n
        bne kd_c
        lda G_BASE+$132c
        cmp #$c8
        bcc kd_y
kd_c    lda G_BASE+$1498
        ora G_BASE+$426
        bne kd_n
kd_y    sec
        rts
kd_n    clc
        rts

; fe: forget the walking input (f_0908)
h_fe    lda #0
        sta G_BASE+$132e
        sta G_BASE+$132f
        sta G_BASE+$1334
        sta G_BASE+$1335
        rts

; the command bar and the walking keys (f_0aba)
map_input
        lda #0
        sta G_BASE+$1494
        ldx #$44
        lda G_BASE+$132b
        bmi mi_0
        ora G_BASE+$132a
        beq mi_0
        ldx #$47
mi_0    stx ha+2
        lda #0
        sta ha+3
        lda #<(G_BASE+$df8)
        sta ha
        lda #>(G_BASE+$df8)
        sta ha+1
        lda G_BASE+$133e
        sta ha+4
        lda G_BASE+$133f
        sta ha+5
        lda #$fe
        sta ha+6
        lda #$ff
        sta ha+7
        lda G_BASE+$1338
        sta ha+8
        lda G_BASE+$1339
        sta ha+9
        lda #5
        sta hargc
        jsr h_6a
        lda hret
        sta mi_k
        lda hret+1
        sta mi_k+1
        lda G_BASE+$132a
        sta G_BASE+$1338
        lda G_BASE+$132b
        sta G_BASE+$1339
        bmi mi_1                ; >= 8: the last command
        bne mi_08
        lda G_BASE+$132a
        cmp #8
        bcc mi_1
mi_08   lda G_BASE+$132a
        sta G_BASE+$133c
        lda G_BASE+$132b
        sta G_BASE+$133d
mi_1    lda mi_k+1              ; key & $31f
        and #3
        sta t0
        lda mi_k
        and #$1f
        ora t0
        beq mi_2
        lda #0
        sta G_BASE+$14a3
        jsr evt_clr
mi_2    lda mi_k
        and #$60
        beq mi_3
        ; Space / Esc: in and out of the command bar
        jsr hl_pos
        bcc mi_s1
        lda #0
        sta G_BASE+$1338
        sta G_BASE+$1339
        beq mi_s3
mi_s1   lda G_BASE+$133c
        sta G_BASE+$1338
        lda G_BASE+$133d
        sta G_BASE+$1339
        bmi mi_s2
        ora G_BASE+$1338
        bne mi_s3
mi_s2   lda #1
        sta G_BASE+$1338
        lda #0
        sta G_BASE+$1339
mi_s3   lda G_BASE+$1338
        sta ha
        lda G_BASE+$1339
        sta ha+1
        jmp h_96
mi_3    lda mi_k
        and #$10
        beq mi_4
        jsr hl_pos              ; Enter: the command
        bcc mi_e0
        clc
        lda G_BASE+$132a
        adc #$c8
        sta G_BASE+$132c
        lda G_BASE+$132b
        adc #0
        sta G_BASE+$132d
        rts
mi_e0   lda G_BASE+$132a
        ora G_BASE+$132b
        bne mi_x
        lda #1
        sta G_BASE+$1494
        jmp evt_clr
mi_4    lda mi_k+1              ; (mouse: none)
        and #7
        bne mi_x
        lda mi_k
        and #$0f
        beq mi_x
        jsr hl_pos
        bcs mi_x
        lda mi_k
        sta G_BASE+$132e
        lda mi_k+1
        sta G_BASE+$132f
mi_x    rts
mi_k    dta a(0)
; C = 1 if G+132A > 0
hl_pos  lda G_BASE+$132b
        bmi hp_n
        ora G_BASE+$132a
        beq hp_n
        sec
        rts
hp_n    clc
        rts
