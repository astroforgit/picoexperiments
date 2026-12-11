; ------------------------------------------------------------ overlay hosts
; (overlay 0; RAM stubs in src/far.asm)

; cf(): the hero faces up or moves up; d0(): down (f_30c9 / f_30df)
o_cf    lda ACT0+A_FR
        and #6
        beq oy_1
        lda ACT0+A_MV
        and #1
        bne oy_1
        beq oy_0
o_d0    lda ACT0+A_FR
        and #6
        cmp #2
        beq oy_1
        lda ACT0+A_MV
        and #2
        bne oy_1
oy_0    lda #0
        beq *+4
oy_1    lda #1
        sta hret
        rts

; 7f(): redraw, the party not half way, wait one step (f_32f1); d1(): the
; hero one cell down first
o_d1    inc G_BASE+$57c
        bne o_7f
        inc G_BASE+$57d
o_7f    lda G_BASE+$1330
        ora #1
        sta G_BASE+$1330
        lda #$fe
        and ACT0+A_F2
        sta ACT0+A_F2
        lda #$fe
        and ACT0+18+A_F2
        sta ACT0+18+A_F2
        lda #$fe
        and ACT0+36+A_F2
        sta ACT0+36+A_F2
        jsr rcall
        dta a(h_7e)
        lda G_BASE+$800
        sta ha
        lda G_BASE+$801
        sta ha+1
        jsr rcall
        dta a(h_1b)
        rts

; db(n, on): party member n (1 Rolf, else Luna) joins / leaves (f_33bf)
o_db    lda ha
        cmp #1
        bne odb_l
        ldx #$47a-$442
        ldy #$10c-$10c
        beq odb_1
odb_l   ldx #$4b2-$442
        ldy #$133-$10c
odb_1   lda ha+2
        ora ha+3
        beq odb_off
        lda #1
        sta G_BASE+$10c,y
        lda G_BASE+$442+$0e,x
        ora #$80
        sta G_BASE+$442+$0e,x
        lda #0
        sta ha+1
        jsr rcall
        dta a(h_d)
        jmp odb_x
odb_off lda #0
        sta G_BASE+$10c,y
        lda G_BASE+$442+$0e,x
        and #$7f
        sta G_BASE+$442+$0e,x
        lda #0
        sta ha+1
        jsr rcall
        dta a(h_e)
odb_x   lda G_BASE+$1330
        ora #$40
        sta G_BASE+$1330
        rts

; 57(n): status picture n (1..6; else 1) into page 3: ETC $175 + n - 1
o_57    ldx ha
        dex
        lda ha+1
        bne o57_0
        cpx #6
        bcc o57_1
o57_0   ldx #0
o57_1   cpx G_BASE+$136c
        bne o57_2
        lda G_BASE+$136d
        bne o57_2
        rts
o57_2   stx G_BASE+$136c
        lda #0
        sta G_BASE+$136d
        txa
        pha
        lda #3
        sta ha
        lda #0
        sta ha+1
        jsr rcall
        dta a(h_aa)
        pla
        clc
        adc #<$175
        sta ha
        lda #>$175
        adc #0
        sta ha+1
        jsr rcall
        dta a(h_52)
        jsr rcall
        dta a(h_ab)
        rts

; 14(x1, y1, x2, y2, x, y): copy map cells x1..x2, y1..y2 to (x, y) (f_5d6d)
o_14    lda ha                  ; source
        sta oa_x1
        lda ha+2
        sta oa_y1
        ldx G_BASE+$7c6
        jsr o14_a
        ldx #2
o14_s   lda va0,x
        sta bcb,x
        dex
        bpl o14_s
        lda ha+10               ; destination
        sta ha+2
        lda ha+8
        sta ha
        lda ha+10
        ldx G_BASE+$7c6
        jsr o14_a
        ldx #2
o14_d   lda va0,x
        sta bcb+6,x
        dex
        bpl o14_d
        lda G_BASE+$7c6         ; steps: the map row
        asl
        sta bcb+3
        sta bcb+9
        lda #0
        rol
        sta bcb+4
        sta bcb+10
        lda #1
        sta bcb+5
        sta bcb+11
        sec                     ; width (bytes) - 1
        lda ha+4
        sbc oa_x1
        asl
        ora #1
        sta bcb+12
        lda #0
        sta bcb+13
        sec
        lda ha+6
        sbc oa_y1
        sta bcb+14
        lda #$ff
        sta bcb+15
        lda #0
        sta bcb+16
        sta bcb+17
        sta bcb+18
        sta bcb+19
        sta bcb+20
        jsr rcall
        dta a(blit_go)
        lda G_BASE+$1330
        ora #1
        sta G_BASE+$1330
        rts
; va = V_MAP + (row A * X + ha) * 2 (ha: x, ha+2: y kept for the sizes)
o14_a   jsr mul8                ; t2:t3 = A * X
        clc
        lda t2
        adc ha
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
        rts
oa_x1   = ovar+20
oa_y1   = ovar+21

; d3(n): n gold (up to 99,999,999) (f_314e counts it up on the panel)
o_d3    clc
        lda G_BASE+$7d2
        adc ha
        sta G_BASE+$7d2
        lda G_BASE+$7d3
        adc ha+1
        sta G_BASE+$7d3
        lda G_BASE+$7d4
        adc #0
        sta G_BASE+$7d4
        lda G_BASE+$7d5
        adc #0
        sta G_BASE+$7d5
        ldx #3                  ; > $05F5E0FF -> it
od3_c   lda G_BASE+$7d2,x
        cmp od3_m,x
        bcc od3_x
        bne od3_s
        dex
        bpl od3_c
        rts
od3_s   ldx #3
od3_l   lda od3_m,x
        sta G_BASE+$7d2,x
        dex
        bpl od3_l
od3_x   rts
od3_m   dta $ff,$e0,$f5,$05

; d2(item, n): n more of item (up to 99)
o_d2    ldx ha
        clc
        lda G_BASE+$4ea,x
        adc ha+2
        bcs od2_m
        cmp #100
        bcc od2_s
od2_m   lda #99
od2_s   sta G_BASE+$4ea,x
        rts

; 94(n): system message n in a plain box, wait for a key (f_2f69)
o_94    lda ha                  ; the message's lines -> POPS
        sta ha+2
        lda ha+1
        sta ha+3
        lda #<POPS
        sta ha
        lda #>POPS
        sta ha+1
        jsr o_be
        lda #$ff
        sta pp_x
        sta pp_x+1
        sta pp_y
        sta pp_y+1
        sta pp_mk
        sta pp_mk+1
        lda #0
        sta pp_fl
        jsr pop_draw
        jsr rcall
        dta a(h_6e)
        jmp pop_back

; fb(item, n): found n of item (item 0: n gold) (f_3415, messages $1F4A..)
; fa / fc / fd / 101: the same with messages $1F40 / $1F54 / $1F5E / $1F68
fb_bs   = ovar+132              ; word: the message base
o_fa    ldx #<$1f40
        lda #>$1f40
        bne ofb_b
o_fc    ldx #<$1f54
        lda #>$1f54
        bne ofb_b
o_fd    ldx #<$1f5e
        lda #>$1f5e
        bne ofb_b
o_101   ldx #<$1f68
        lda #>$1f68
        bne ofb_b
o_fb    ldx #<$1f4a
        lda #>$1f4a
ofb_b   stx fb_bs
        sta fb_bs+1
        lda ha+2
        ora ha+3
        bne ofb_1
        lda #2                  ; nothing
        bne ofb_m
ofb_1   lda ha
        ora ha+1
        beq ofb_g
        lda ha                  ; the item's name -> DS:1C50 (@SS)
        clc
        adc #<$1388
        sta ha+4
        lda ha+1
        adc #>$1388
        sta ha+5
        lda ha
        pha
        lda ha+2
        pha
        lda ha+4
        sta ha
        lda ha+5
        sta ha+1
        jsr rcall
        dta a(h_88)
        ldy #0
ofb_c   lda TEXTBUF,y
        sta G_BASE+$d7e,y
        beq ofb_c1
        iny
        bne ofb_c
ofb_c1  pla
        sta ha+2
        pla
        sta ha
        lda #0
        sta ha+1
        sta ha+3
        jsr o_d2
        lda #1
        bne ofb_m
ofb_g   lda ha+2                ; n gold -> DS:1C50
        sta ha
        sta ha+4
        lda ha+3
        sta ha+1
        sta ha+5
        jsr o_d3
        lda #<(G_BASE+$d7e)
        sta ha
        lda #>(G_BASE+$d7e)
        sta ha+1
        lda #<ofb_f
        sta ha+2
        lda #>ofb_f
        sta ha+3
        jsr rcall
        dta a(h_1007)
        lda #0
ofb_m   clc
        adc fb_bs
        sta ha
        lda fb_bs+1
        adc #0
        sta ha+1
        jsr o_94
        lda #1
        sta G_BASE+$14a0
        rts
ofb_f   dta c'%u',0

; a1(n): n -> DS:1C50 (the @SS text) (kx.exe 3369)
o_a1    lda ha
        sta ha+4
        lda ha+1
        sta ha+5
        lda #<(G_BASE+$d7e)
        sta ha
        lda #>(G_BASE+$d7e)
        sta ha+1
        lda #<ofb_f
        sta ha+2
        lda #>ofb_f
        sta ha+3
        jsr rcall
        dta a(h_1007)
        rts

; b4(): after a full screen (PC: driver call), attribute bit 1 off once
o_b4    lda G_BASE+$1492
        beq ob4_x
        lda #0
        sta G_BASE+$1492
        sta ha+1
        lda #1
        sta ha
        jsr h_38
        lda #16
        sta G_BASE+$1376
        lda #0
        sta G_BASE+$1377
ob4_x   rts

; 98(): the hidden page onto the shown one (PC: a line-dissolve)
o_98    ldx #11
        lda #0
o98_z   sta ha,x
        dex
        bpl o98_z
        lda G_BASE+$1396
        sta ha+10
        eor #1
        sta ha+2
        lda #80
        sta ha+4
        lda #<400
        sta ha+6
        lda #>400
        sta ha+7
        jmp h_1000

; d7(hurt): bit n = party member n (Desmond, Rolf if G+10C, Luna if G+133)
; still standing (in a battle: actor not $2000), and with hurt != 0 only
; those with HP (+6) below max (+4) (kx.exe 323b)
o_d7    lda #1
        ldx G_BASE+$10c
        beq *+4
        ora #2
        ldx G_BASE+$133
        beq *+4
        ora #4
        sta t2                  ; members
        lda #0
        sta hret
        sta hret+1
        lda #1
        sta t3                  ; bit
        lda #<(G_BASE+$442)
        sta p1
        lda #>(G_BASE+$442)
        sta p1+1
        lda G_BASE+$13b4
        sta p2
        lda G_BASE+$13b5
        sta p2+1
od7_l   lsr t2
        bcc od7_n
        lda G_BASE+$1496
        beq od7_1
        ldy #1
        lda (p2),y
        and #$20
        bne od7_n
od7_1   lda ha
        ora ha+1
        beq od7_y
        ldy #6                  ; HP < max (signed)
        lda (p1),y
        ldy #4
        cmp (p1),y
        ldy #7
        lda (p1),y
        ldy #5
        sbc (p1),y
        bvc *+4
        eor #$80
        bpl od7_n
od7_y   lda hret
        ora t3
        sta hret
od7_n   asl t3
        clc
        lda p1
        adc #$38
        sta p1
        bcc *+4
        inc p1+1
        clc
        lda p2
        adc #$30
        sta p2
        bcc *+4
        inc p2+1
        lda t3
        cmp #8
        bne od7_l
        rts

; d8(): Luna's spells usable: 1 (MP >= 5), 2 (MP >= 8 and not G+428)
o_d8    lda #0
        sta hret
        sta hret+1
        lda G_BASE+$133
        beq od8_x
        lda G_BASE+$4bd
        bmi od8_x
        bne od8_1
        lda G_BASE+$4bc
        cmp #5
        bcc od8_x
od8_1   lda #1
        sta hret
        lda G_BASE+$4bd
        bne od8_2
        lda G_BASE+$4bc
        cmp #8
        bcc od8_x
od8_2   lda G_BASE+$428
        bne od8_x
        lda #3
        sta hret
od8_x   rts

; d9(mask): pick a party member (91 over messages $1644..$1645 / 6 / 7);
; -1 with Desmond alone (0)
o_d9    lda G_BASE+$10c
        bne od9_1
        lda #0
        sta hret
        sta hret+1
        rts
od9_1   lda ha
        sta ha+6
        lda ha+1
        sta ha+7
        ldx #<$1645
        lda G_BASE+$133
        beq *+4
        ldx #<$1646
        lda ha
        and #8
        beq *+4
        ldx #<$1647
        stx ha+2
        lda #>$1645
        sta ha+3
        lda #<$1644
        sta ha
        lda #>$1644
        sta ha+1
        lda #1
        sta ha+4
        lda #0
        sta ha+5
        lda #$ff
        sta ha+8
        sta ha+9
        jmp o_91

; 8d / 8e / 8f(record): a party member's settings from its status line
; (kx.exe 2d5a / 2d88 / 2db7): 8d the gauge level 1..8 (+$12, out of
; battle +$11 too; 99($1590, 8)), 8e the tactics (+$13; 91($1586..$158B)),
; 8f the aim (+$14; 91($159A..$159D, mask $FFFE, mark aim + 1))
pr_rec  = ovar+70               ; word
o_8d    jsr pr_set
        lda #<$1590
        sta ha
        lda #>$1590
        sta ha+1
        lda #8
        sta ha+2
        lda #0
        sta ha+3
        jsr o_99
        lda hret+1
        bmi pr_x
        jsr pr_get
        ldx hret
        inx
        txa
        ldy #$12
        sta (p1),y
        ldy G_BASE+$1496
        bne pr_ok
        ldy #$11
        sta (p1),y
pr_ok   lda G_BASE+$1330
        ora #$40
        sta G_BASE+$1330
pr_x    rts
o_8e    jsr pr_set
        ldy #$13
        lda (p1),y
        ldx #<$1586
        ldy #<$158b
        jsr pr_91
        jsr o_91
        lda hret+1
        bmi pr_x
        jsr pr_get
        lda hret
        ldy #$13
        sta (p1),y
        jmp pr_ok
o_8f    jsr pr_set
        ldy #$14
        lda (p1),y
        clc
        adc #1
        ldx #<$159a
        ldy #<$159d
        jsr pr_91
        lda #$fe
        sta ha+6
        jsr o_91
        lda hret+1
        bmi pr_x
        lda hret
        beq pr_x
        jsr pr_get
        lda hret
        sec
        sbc #1
        ldy #$14
        sta (p1),y
        jmp pr_ok
; 91(X, Y (low bytes of $15xx), 1, $FFFF, mark A) (8e calls it, 8f patches
; the mask first)
pr_91   sta ha+8
        lda #0
        sta ha+9
        stx ha
        sty ha+2
        lda #$15
        sta ha+1
        sta ha+3
        lda #1
        sta ha+4
        lda #0
        sta ha+5
        lda #$ff
        sta ha+6
        sta ha+7
        rts
pr_set  lda ha
        sta pr_rec
        sta p1
        lda ha+1
        sta pr_rec+1
        sta p1+1
        rts
pr_get  lda pr_rec
        sta p1
        lda pr_rec+1
        sta p1+1
        rts
