; ------------------------------------------------------------ scrolling
; (overlay 1) When the view has moved by one cell, V_BG is shifted by one
; blit and the cell cache with it, so bg_build only draws the new row /
; column (and cells that really changed) instead of most of the 540.
; bg_vx / bg_vy (view.asm) hold the view V_BG was drawn for.  A shift of
; a cache that cc_clear emptied (or of a V_BG a battle drew over) is
; harmless: every cell is unknown and gets drawn.
; The copies overlap: they run backwards (x step -1 / y step -PW) when the
; picture moves right or down, so every byte is read before it is written.

o_bgs   sec                     ; the move since V_BG was drawn
        lda G_BASE+$7be
        sbc bg_vx
        sta bg_sx
        sec
        lda G_BASE+$7c0
        sbc bg_vy
        sta bg_sy
        lda G_BASE+$7be
        sta bg_vx
        lda G_BASE+$7c0
        sta bg_vy
        lda bg_sx               ; more than one cell (a new entry...):
        clc                     ; bg_build compares every cell anyway
        adc #1
        cmp #3
        bcs obs_x
        lda bg_sy
        clc
        adc #1
        cmp #3
        bcs obs_x
        lda #$ff                ; bg_build: only the new cells, when
        sta bg_br               ; nothing else asked for a redraw
        sta bg_bc
        lda bg_lost
        ora G_BASE+$1331
        bne obs_f
        lda G_BASE+$1330
        and #$18
        bne obs_f
        lda bg_sx
        ora bg_sy
        beq obs_f
        lda #0
        sta bg_full
obs_f   lda bg_sx
        beq obs_y
        bmi obs_l
        ldx #sht_r-sht          ; view right: the picture moves left
        jsr sh_go
        jsr csh_r
        lda #35*2
        sta bg_bc
        bne obs_y
obs_l   ldx #sht_l-sht
        jsr sh_go
        jsr csh_l
        lda #0
        sta bg_bc
obs_y   lda bg_sy
        beq obs_x
        bmi obs_u
        ldx #sht_d-sht          ; view down: the picture moves up
        jsr sh_go
        jsr csh_d
        lda #14
        sta bg_br
        rts
obs_u   ldx #sht_u-sht
        jsr sh_go
        jsr csh_u
        lda #0
        sta bg_br
obs_x   rts
bg_sx   = t5
bg_sy   = t6

; the V_BG copy of table entry X -> the blit list
sh_go   lda sht,x               ; source
        sta mbcb+0
        lda sht+1,x
        sta mbcb+1
        lda sht+2,x             ; destination
        sta mbcb+6
        lda sht+3,x
        sta mbcb+7
        lda #^V_BG
        sta mbcb+2
        sta mbcb+8
        lda sht+4,x             ; steps
        sta mbcb+3
        sta mbcb+9
        lda sht+5,x
        sta mbcb+4
        sta mbcb+10
        lda sht+6,x
        sta mbcb+5
        sta mbcb+11
        lda sht+7,x             ; size
        sta mbcb+12
        lda sht+8,x
        sta mbcb+13
        lda sht+9,x
        sta mbcb+14
        lda #$ff
        sta mbcb+15
        lda #0
        sta mbcb+16
        sta mbcb+20
        jsr bl_add
        lda #1                  ; (everyone else uses x step 1)
        sta mbcb+5
        sta mbcb+11
        rts
; source, destination (V_BG offsets), y step, x step, width - 1, height - 1
sht
sht_r   dta a(8), a(0), a(PW), 1, a(PW-9), PH-1
sht_l   dta a(PW-9), a(PW-1), a(PW), $ff, a(PW-9), PH-1
sht_d   dta a(8*PW), a(0), a(PW), 1, a(PW-1), PH-9
sht_u   dta a([PH-9]*PW), a([PH-1]*PW), a($10000-PW), 1, a(PW-1), PH-9

; the cell cache (15 rows of 72 bytes) shifted the same way; new cells
; $ffff (never a real cell: drawn by bg_build)
csh_r   jsr p0_cc
        ldx #15
csr_r   ldy #2
csr_l   lda (p0),y
        dey
        dey
        sta (p0),y
        iny
        iny
        iny
        cpy #72
        bcc csr_l
        lda #$ff
        ldy #70
        sta (p0),y
        iny
        sta (p0),y
        jsr p0_nx
        dex
        bne csr_r
        rts
csh_l   jsr p0_cc
        ldx #15
csl_r   ldy #69
csl_l   lda (p0),y
        iny
        iny
        sta (p0),y
        dey
        dey
        dey
        bpl csl_l
        lda #$ff
        ldy #0
        sta (p0),y
        iny
        sta (p0),y
        jsr p0_nx
        dex
        bne csl_r
        rts
csh_d   jsr p0_cc               ; rows 1..14 -> 0..13
        ldx #14
csd_r   clc
        lda p0
        adc #72
        sta p1
        lda p0+1
        adc #0
        sta p1+1
        jsr row_cp
        jsr p0_nx
        dex
        bne csd_r
        jmp row_ff
csh_u   lda #<(ccache+14*72)    ; rows 13..0 -> 14..1
        sta p0
        lda #>(ccache+14*72)
        sta p0+1
        ldx #14
csu_r   sec
        lda p0
        sbc #72
        sta p1
        lda p0+1
        sbc #0
        sta p1+1
        jsr row_cp
        lda p1
        sta p0
        lda p1+1
        sta p0+1
        dex
        bne csu_r
row_ff  lda #$ff                ; row p0 unknown
        ldy #71
rf_l    sta (p0),y
        dey
        bpl rf_l
        rts
row_cp  ldy #71                 ; row p1 -> row p0
rc_l    lda (p1),y
        sta (p0),y
        dey
        bpl rc_l
        rts
p0_cc   lda #<ccache
        sta p0
        lda #>ccache
        sta p0+1
        rts
p0_nx   clc
        lda p0
        adc #72
        sta p0
        bcc *+4
        inc p0+1
        rts

; ------------------------------------------------------------ 7d: scroll
; (moved here from view.asm: RAM is full; sc_f / sc_bit stay there)
o_7d    lda G_BASE+$14ca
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
        jsr rcall
        dta a(h_87)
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
