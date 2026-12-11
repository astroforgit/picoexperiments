; ------------------------------------------------------------ shop / inn
; (overlay 0) Text-field and money hosts used by SHOP, YADOYA, STATUS:
; the PC's far text library (ca5:0798 field print, ca5:0824 clear) and
; gold (dword G+7D2).  Text: 8-pixel cells at the cursor dcx / dcy.
GOLD    = G_BASE+$7d2
sh_fl   = ovar+126              ; 3a flags
sh_af   = ovar+127              ; 3a: pad after (pixels)
sh_pd   = ovar+128              ; pad being drawn
sh_y    = ovar+129
sh_p    = ovar+130              ; word: the string

; 3a(str, width, flags): str in a field (flags & 3: 0 left, 1 centre,
; 2 right; 4: pad in the background colour) -> the end of str
o_3a    lda ha+4
        sta sh_fl
        lda ha
        sta p2
        lda ha+1
        sta p2+1
        ldy #0
        lda (p2),y
        beq *+5
        iny
        bne *-5
        sty t2                  ; length
        tya
        asl
        asl
        asl
        sta t0
        lda #0
        rol
        sta t1                  ; text width
        sec
        lda ha+2
        sbc t0
        sta t0
        lda ha+3
        sbc t1
        bcs *+6
        lda #0
        sta t0
        lda t0                  ; pad (< 256)
        ldx #0
        stx sh_af
        lda sh_fl
        and #3
        bne o3a_1
        lda t0                  ; left: all after
        sta sh_af
        lda #0
        beq o3a_p
o3a_1   and #1
        bne o3a_2
        lda t0                  ; right: all before
        jmp o3a_p
o3a_2   lda t0                  ; centre
        lsr
        sta t1
        adc #0
        sta sh_af
        lda t1
o3a_p   ldx p2
        stx sh_p
        ldx p2+1
        stx sh_p+1
        jsr sh_pad
        jsr sh_str
        tya
        clc
        adc sh_p
        sta hret
        lda sh_p+1
        adc #0
        sta hret+1
        lda sh_af
; A pixels at the cursor: filled with dbg when sh_fl & 4, cursor moves
sh_pad  beq shp_x
        sta sh_pd
        sta t4
        lda sh_fl
        and #4
        beq shp_m
        lda dbg
        bmi shp_m
        jsr sh_fill
shp_m   clc
        lda dcx
        adc sh_pd
        sta dcx
        bcc *+5
        inc dcx+1
shp_x   rts
; rectangle dcx, dcy, t4 wide, 16 high in dbg (keeps p2)
sh_fill lda p2
        pha
        lda p2+1
        pha
        lda dcx
        sta ha
        lda dcx+1
        sta ha+1
        lda dcy
        sta ha+2
        lda dcy+1
        sta ha+3
        lda t4
        sta ha+4
        lda #0
        sta ha+5
        sta ha+7
        sta ha+9
        lda #16
        sta ha+6
        lda dbg
        sta ha+8
        jsr h_42
        pla
        sta p2+1
        pla
        sta p2
        rts

; 3c(width, keep): clear width pixels at the cursor; move on unless keep
o_3c    lda ha+2
        pha
        lda ha
        sta t4
        lda #4
        sta sh_fl
        lda dbg
        bmi *+5
        jsr sh_fill
        pla
        bne o3c_x
        clc
        lda dcx
        adc ha
        sta dcx
        lda dcx+1
        adc ha+1
        sta dcx+1
o3c_x   rts

; 46(x1, y1, x2, y2, n): a frame in the colour set by 45
o_46    lda dfg
        pha
        lda sh_c45
        sta dfg
        jsr h_44
        pla
        sta dfg
        rts

; b5(): text mode for the panel (f_36a3: G+1492 = 1, attribute 1) unless
; already, or 148A / 149A
o_b5    lda G_BASE+$148a
        ora G_BASE+$1492
        ora G_BASE+$149a
        bne ob5_x
        lda #1
        sta G_BASE+$1492
        sta ha
        lda #0
        sta ha+1
        jmp h_37
ob5_x   rts

; b8(str): str at the cursor (the PC: in the small font)
o_b8    lda ha
        sta sh_p
        lda ha+1
        sta sh_p+1
; the string at sh_p at the cursor -> Y = its length
sh_str  lda #0
        sta sh_y
shs_l   lda sh_p
        sta p2
        lda sh_p+1
        sta p2+1
        ldy sh_y
        lda (p2),y
        beq shs_x
        cmp #$eb                ; the PC's 2-byte symbols: EB A9 up,
        bne shs_c               ; EB AA down, others blank
        inc sh_y
        iny
        lda (p2),y
        ldx #$1e
        cmp #$a9
        beq shs_s
        inx
        cmp #$aa
        beq shs_s
        ldx #' '
shs_s   txa
shs_c   jsr dputc
        inc sh_y
        bne shs_l
shs_x   ldy sh_y
        rts

; 86(): the gold line "Gold  1,234" at (0x1A8, 0x166), 0xB0 wide, right
o_86    lda G_BASE+$1495
        bne *+3
        rts
        jsr o_b4
        lda #<$1a8
        sta dcx
        sta dleft
        lda #>$1a8
        sta dcx+1
        sta dleft+1
        lda #<$166
        sta dcy
        lda #>$166
        sta dcy+1
        lda #<$152c
        sta ha
        lda #>$152c
        sta ha+1
        jsr rcall
        dta a(h_88)
        lda #<sh_buf
        sta ha
        lda #>sh_buf
        sta ha+1
        lda #<sh_f86
        sta ha+2
        lda #>sh_f86
        sta ha+3
        lda #<TEXTBUF
        sta ha+4
        lda #>TEXTBUF
        sta ha+5
        ldx #3
o86_g   lda GOLD,x
        sta ha+6,x
        dex
        bpl o86_g
        jsr rcall
        dta a(h_1007)
        lda #<sh_buf
        sta ha
        lda #>sh_buf
        sta ha+1
        lda #$b0
        sta ha+2
        lda #0
        sta ha+3
        lda #6
        sta ha+4
        jmp o_3a
sh_f86  dta c'%s %,10lu',0
sh_buf  = TEXTBUF+$380          ; (free text buffer)

; 9c(page): the view (x 32..607, y 40..279) from the other page onto page
; 0 (page = 0), else page 0 onto page 1 (f_7e73)
o_9c    ldx #11
        lda #0
o9c_z   sta ha+1,x
        dex
        bpl o9c_z
        lda ha
        ora ha+1
        beq *+4
        lda #1
        eor #1
        sta ha+2                ; source page
        eor #1
        sta ha+10               ; destination
        lda #<$c84
        sta ha
        sta ha+8
        lda #>$c84
        sta ha+1
        sta ha+9
        lda #$48
        sta ha+4
        lda #$f0
        sta ha+6
        jsr h_1000
        jmp h_b0                ; (later text on the shown page)

; d4(n): pay n gold (f_31af: in steps, the gold line each time)
o_d4    sec
        lda GOLD
        sbc ha
        sta GOLD
        lda GOLD+1
        sbc ha+1
        sta GOLD+1
        lda GOLD+2
        sbc #0
        sta GOLD+2
        lda GOLD+3
        sbc #0
        sta GOLD+3
        bcs od4_x
        lda #0
        sta GOLD
        sta GOLD+1
        sta GOLD+2
        sta GOLD+3
od4_x   jmp o_86

; d6(): the inn: everyone's HP and MP full (+6 = +4, +A = +8)
o_d6    ldx #0
od6_l   lda G_BASE+$442+4,x
        sta G_BASE+$442+6,x
        lda G_BASE+$442+5,x
        sta G_BASE+$442+7,x
        lda G_BASE+$442+8,x
        sta G_BASE+$442+$a,x
        lda G_BASE+$442+9,x
        sta G_BASE+$442+$b,x
        txa
        clc
        adc #$38
        tax
        cpx #$38*3
        bne od6_l
        lda G_BASE+$1330
        ora #$40
        sta G_BASE+$1330
        rts

; 36(x, y, w, h): the text window (ENDING2's credits); 2d(): clear it
sh_win  = ovar+136              ; 4 words
o_36    ldx #7
o36_l   lda ha,x
        sta sh_win,x
        dex
        bpl o36_l
        rts
o_2d    ldx #7
o2d_l   lda sh_win,x
        sta ha,x
        dex
        bpl o2d_l
        lda dbg
        sta ha+8
        lda #0
        sta ha+9
        jmp h_42

; 6c(): a key's character, 0 if none (Esc $1B, Enter $0D, Space $20)
o_6c    jsr rcall
        dta a(key_new)
        ldx #0
        cmp #$60
        bcc *+4
        ldx #$1b
        and #$10
        beq *+4
        ldx #$0d
        stx hret
        lda #0
        sta hret+1
        rts

; f0(n): back to DOS - here the program starts again
o_f0    sei
        jsr rcall               ; (start resets the stack: no return)
        dta a(start)

; e6(): after a scene: the dialogue window gone, the map shown again
; (kx.exe 15c7)
o_e6    lda G_BASE+$1330        ; (f_61b4 / 61ed / 6e24: the view with
        and #$fd                ; its actors, drawn now)
        ora #1
        sta G_BASE+$1330
        jsr rcall
        dta a(view_upd)
        lda #1
        sta G_BASE+$1495
        lda #0
        sta G_BASE+$1497
        lda G_BASE+$1330
        and #$fe
        sta G_BASE+$1330
        rts
