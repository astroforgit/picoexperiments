; ------------------------------------------------------------ items
; (overlay 0) Inventory hosts.  Counts: G+4EA + item (DS:13BC); the item
; table G+F18 + 8 * item (DS:1DEA): +0 kind bits (word), +2 / +3 two
; stats; names: messages $1388 + item.
INV     = G_BASE+$4ea
ITAB    = G_BASE+$f18
it_i    = ovar+112              ; item
it_e    = ovar+113              ; end
it_bt   = ovar+114              ; word: this row's bit
it_fl   = ovar+116              ; word: rows shown disabled (shifted)
it_n    = ovar+118              ; rows
it_t    = ovar+119              ; title (5: none)
it_sm   = ovar+120              ; word: show mask
it_em   = ovar+122              ; word: enable mask
it_dst  = ovar+124              ; word: POPS write pointer

; bf(dst, src): strcpy -> the address after it
o_bf    lda ha
        sta p3
        lda ha+1
        sta p3+1
        lda ha+2
        sta p2
        lda ha+3
        sta p2+1
        ldy #0
obf_l   lda (p2),y
        sta (p3),y
        beq obf_x
        iny
        bne obf_l
obf_x   iny
        tya
        clc
        adc p3
        sta hret
        lda p3+1
        adc #0
        sta hret+1
        rts

; a2(item): one used up (G+1382 $80 in a battle, else G+1330 $40 when gone)
o_a2    ldx ha
        lda INV,x
        beq oa2_x
        sec
        sbc #1
        sta INV,x
        bne oa2_x
        lda G_BASE+$1496
        beq oa2_m
        lda G_BASE+$1382
        ora #$80
        sta G_BASE+$1382
        rts
oa2_m   lda G_BASE+$1330
        ora #$40
        sta G_BASE+$1330
oa2_x   rts

; de(): 1 when there is gold (dword G+552)
o_de    lda G_BASE+$552
        ora G_BASE+$553
        ora G_BASE+$554
        ora G_BASE+$555
        beq *+4
        lda #1
        sta hret
        lda #0
        sta hret+1
        rts

; d5(first, end, kind mask): 1 if an item first..end-1 of that kind is owned
; dd() = d5($70, $80, G+1348)
o_dd    lda G_BASE+$1348
        sta ha+4
        lda G_BASE+$1349
        sta ha+5
        lda #$70
        sta ha
        lda #$80
        sta ha+2
        lda #0
        sta ha+1
        sta ha+3
o_d5    lda #0
        sta hret
        sta hret+1
        ldx ha
od5_l   cpx ha+2
        bcs od5_x
        jsr it_row
        ldy #0
        lda (p1),y
        and ha+4
        bne od5_c
        iny
        lda (p1),y
        and ha+5
        beq od5_n
od5_c   lda INV,x
        beq od5_n
        inc hret
        rts
od5_n   inx
        bne od5_l
od5_x   rts
; p1 = ITAB + 8 * X (keeps X)
it_row  txa
        sta p1
        lda #0
        asl p1
        rol
        asl p1
        rol
        asl p1
        rol
        sta p1+1
        clc
        lda p1
        adc #<ITAB
        sta p1
        lda p1+1
        adc #>ITAB
        sta p1+1
        rts

; 8a(first, end, show mask, enable mask, title, disabled): the owned items
; first..end-1 whose kind & show as a pop-up list (title: message $1482 +
; title, 5 none; rows "name  +a  b" or with no title "name  count"),
; item numbers -> G+DE8, count -> G+1342, enabled rows -> G+1344; then
; 9a / 9b(6) -> the row chosen (f_2dec, kx.exe 2ee4)
o_8a    lda ha
        sta it_i
        lda ha+2
        sta it_e
        lda ha+4
        sta it_sm
        lda ha+5
        sta it_sm+1
        lda ha+6
        sta it_em
        lda ha+7
        sta it_em+1
        lda ha+8
        sta it_t
        lda ha+10
        sta it_fl
        lda ha+11
        sta it_fl+1
        lda #0
        sta G_BASE+$1344
        sta G_BASE+$1345
        sta it_n
        sta it_bt+1
        lda #1
        sta it_bt
        lda #<POPS
        sta it_dst
        lda #>POPS
        sta it_dst+1
        lda it_t
        cmp #5
        beq o8a_l
        lda #<POPS              ; the title line
        sta ha
        lda #>POPS
        sta ha+1
        lda it_t
        clc
        adc #<$1482
        sta ha+2
        lda #>$1482
        adc #0
        sta ha+3
        jsr o_be
        lda hret
        sta it_dst
        lda hret+1
        sta it_dst+1
        asl it_bt
        inc it_n
o8a_l   lda it_i
        cmp it_e
        bcc *+5
        jmp o8a_e
        tax
        lda INV,x
        bne *+5
        jmp o8a_n
        jsr it_row
        ldy #0
        lda (p1),y
        and it_sm
        bne o8a_s
        iny
        lda (p1),y
        and it_sm+1
        bne o8a_s
        jmp o8a_n
o8a_s   lda it_i                ; the name
        clc
        adc #<$1388
        sta ha
        lda #>$1388
        adc #0
        sta ha+1
        jsr rcall
        dta a(h_88)
        ldx it_i
        jsr it_row
        lda it_dst              ; sprintf straight into POPS
        sta ha
        lda it_dst+1
        sta ha+1
        lda #$18
        sta ha+4
        lda #0
        sta ha+5
        sta ha+9
        sta ha+11
        lda #<TEXTBUF
        sta ha+6
        lda #>TEXTBUF
        sta ha+7
        lda it_t
        cmp #5
        beq o8a_c
        ldy #3                  ; "%-*s%+4i   %4u": +3, +2
        lda (p1),y
        sta ha+8
        dey
        lda (p1),y
        sta ha+10
        lda #<it_f1
        ldx #>it_f1
        bne o8a_p
o8a_c   ldx it_i                ; "%-*s%2u": the count
        lda INV,x
        sta ha+8
        lda #<it_f2
        ldx #>it_f2
o8a_p   sta ha+2
        stx ha+3
        jsr rcall
        dta a(h_1007)
        sec                     ; after its NUL
        lda ha
        adc hret
        sta it_dst
        lda ha+1
        adc hret+1
        sta it_dst+1
        ldx it_n                ; the row's item
        lda it_i
        sta G_BASE+$de8,x
        inc it_n
        ldx it_i
        jsr it_row
        ldy #0                  ; enabled: kind & enable mask, not disabled
        lda (p1),y
        and it_em
        bne o8a_y
        iny
        lda (p1),y
        and it_em+1
        beq o8a_b
o8a_y   lda it_fl
        and #1
        bne o8a_b
        lda G_BASE+$1344
        ora it_bt
        sta G_BASE+$1344
        lda G_BASE+$1345
        ora it_bt+1
        sta G_BASE+$1345
o8a_b   asl it_bt
        rol it_bt+1
o8a_n   lsr it_fl+1
        ror it_fl
        inc it_i
        jmp o8a_l
o8a_e   lda it_n
        sta G_BASE+$1342
        lda #0
        sta G_BASE+$1343
        ldy #0
        lda it_dst
        sta p3
        lda it_dst+1
        sta p3+1
        tya
        sta (p3),y
        lda #1                  ; 9a(mask) without a highlight, 9b(6, mask)
        sta G_BASE+$149a
        jsr o_b4
        lda G_BASE+$1344
        sta ha
        lda G_BASE+$1345
        sta ha+1
        jsr o_9a
        lda #0
        sta G_BASE+$149a
        lda #6
        sta ha
        lda #0
        sta ha+1
        lda G_BASE+$1344
        sta ha+2
        lda G_BASE+$1345
        sta ha+3
        jmp o_9b
it_f1   dta c'%-*s%+4i   %4u',0
it_f2   dta c'%-*s%2u',0

; c7(from, to, steps, delay): the palette fades between the current one
; and colour 7 (white): c7(7, pal) back from white, c7(pal, 7) to white
; (USEITEM's healing flash) - 8 steps, one a frame
c7_lv   = ovar+134
o_c7    lda ha+1
        beq oc7_b               ; from 7: back
        lda ha+3
        beq oc7_w
        jmp c7_pp               ; palette to palette
oc7_w   lda #0
        sta c7_lv
oc7_u   jsr c7_set
        inc c7_lv
        lda c7_lv
        cmp #9
        bne oc7_u
        rts
oc7_b   lda #8
        sta c7_lv
oc7_d   jsr c7_set
        dec c7_lv
        bpl oc7_d
        rts
; palette = pal_cur + (240 - pal_cur) * c7_lv / 8, then a frame
c7_set  ldx #47
c7s_l   sec
        lda #240
        sbc pal_cur,x
        lsr
        lsr
        lsr                     ; (240 - c) / 8
        sta t5
        lda pal_cur,x
        ldy c7_lv
c7s_m   dey
        bmi c7s_d
        clc
        adc t5
        jmp c7s_m
c7s_d   sta pal_tmp,x
        dex
        bpl c7s_l
        lda #<pal_tmp
        sta p0
        lda #>pal_tmp
        sta p0+1
        jsr rcall
        dta a(set_pal_p)
        jmp wait_frame

; c7(from, to, ...) with two palettes (16 PC words $0GRB): 8 steps, one
; a frame; the end one becomes pal_cur (ENDING2's credits)
c7_pp   lda #0
        sta c7_lv
c7p_l   ldx #0                  ; entry * 3
        ldy #0                  ; entry * 2
c7p_e   lda (ha),y              ; red
        lsr
        lsr
        lsr
        lsr
        sta t5
        lda (ha+2),y
        lsr
        lsr
        lsr
        lsr
        jsr c7_mix
        sta pal_tmp,x
        lda (ha),y              ; blue
        and #$0f
        sta t5
        lda (ha+2),y
        and #$0f
        jsr c7_mix
        sta pal_tmp+2,x
        iny
        lda (ha),y              ; green
        and #$0f
        sta t5
        lda (ha+2),y
        and #$0f
        jsr c7_mix
        sta pal_tmp+1,x
        iny
        inx
        inx
        inx
        cpx #48
        bne c7p_e
        lda #<pal_tmp
        sta p0
        lda #>pal_tmp
        sta p0+1
        jsr rcall
        dta a(set_pal_p)
        jsr wait_frame
        inc c7_lv
        lda c7_lv
        cmp #9
        bne c7p_l
        ldx #47
c7p_c   lda pal_tmp,x
        sta pal_cur,x
        dex
        bpl c7p_c
        jsr rcall
        dta a(pal_tog)
        rts
; t5 (from) .. A (to) at step c7_lv of 8, 0..15 -> * 17
c7_mix  sta t6
        sty t7
        sec
        sbc t5
        php
        bcs *+6
        eor #$ff
        adc #1
        sta t4                  ; |to - from|
        lda #0
        ldy c7_lv
c7m_m   dey
        bmi c7m_d
        clc
        adc t4
        jmp c7m_m
c7m_d   lsr
        lsr
        lsr
        plp
        bcs c7m_p
        eor #$ff
        sec
        adc t5
        jmp c7m_x
c7m_p   clc
        adc t5
c7m_x   sta t4
        asl
        asl
        asl
        asl
        ora t4
        ldy t7
        rts

; ea(n): sound effect n (KXEFF0 clip, src/sfx.asm) -> 1 if it plays
o_ea    lda #0
        sta IRQEN               ; (stop the last one)
        sta AUDC1
        sta hret
        sta hret+1
        lda ha+1
        bne oea_x
        ldx ha
        beq oea_x
        cpx #SFX_N
        bcs oea_x
        lda sfx_bk,x
        beq oea_x
        sei
        sta sf_bk+1
        lda sfx_lo,x
        sta sf_ad+1
        lda sfx_hi,x
        sta sf_ad+2
        lda sfx_nl,x
        sta sf_n
        lda sfx_nh,x
        sta sf_n+1
        lda #0
        sta AUDCTL
        lda #SFX_AUDF
        sta AUDF1
        lda #$18
        sta AUDC1
        sta STIMER
        lda #1
        sta IRQEN
        sta hret
        cli
oea_x   rts
        icl '../gen/sfx.asm'

; 72(): fade in to G+13F8 (pal_cur follows it: scripts may have set it)
o_72    jsr g_topal
        jsr rcall
        dta a(pal_fin)
        rts
g_topal ldx #0
        ldy #0
gtp_l   lda G_BASE+$13f8,y
        and #$f0
        sta t5
        lsr
        lsr
        lsr
        lsr
        ora t5
        sta pal_cur,x
        lda G_BASE+$13f8,y
        and #$0f
        sta t5
        asl
        asl
        asl
        asl
        ora t5
        sta pal_cur+2,x
        lda G_BASE+$13f9,y
        and #$0f
        sta t5
        asl
        asl
        asl
        asl
        ora t5
        sta pal_cur+1,x
        inx
        inx
        inx
        iny
        iny
        cpy #32
        bne gtp_l
        rts

; f5(offset): the screen shown from offset (QUAKE's shake: lines * 320);
; f9(): back to 0, and the memory page before f8.  The XDL entry's address (V_XDL+6)
o_f9    lda f8_pg             ; (the memory page before f8)
        beq of9_1
        sta mempg
        lda #0
        sta f8_pg
of9_1   lda #0
        sta ha
        sta ha+1
o_f5    lda #<(V_XDL+6)
        sta va0
        lda #>(V_XDL+6)
        sta va1
        lda #^(V_XDL+6)
        sta va2
        jsr rcall
        dta a(vseek)
        lda ha+1
        bpl *+8                 ; (down: the PC's line compare - none here)
        lda #0
        sta ha
        sta ha+1
        lda ha
        sta (vp),y
        iny
        lda ha+1
        sta (vp),y
        iny
        lda #0
        sta (vp),y
        rts
