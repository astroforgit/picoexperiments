; Text pictures (scenes.json, see tools/cutscenes.py): a picture the
; cartridge does not carry but has a text -> the text in an 80-line window
; at the bottom (40, y, 560, 80), white, drawn like a dialogue page but
; without waiting for a key; the picture's area stays blank.
; From pic_show: t1:t0 = the picture number * 4.  -> carry clear when
; shown (the caller must not blank the screen), set when there is no text.

o_ptx   lsr t1
        ror t0
        lsr t1
        ror t0
        ldx #PT_N
px_l    dex
        bpl px_c
        sec                     ; no text: carry set (black, as missing)
        rts
px_c    lda pt_nl,x
        cmp t0
        bne px_l
        lda pt_nh,x
        cmp t1
        bne px_l
        lda #40                 ; the window is the picture's rectangle
        sta G_BASE+$13e6        ; (G+13E6.., host ef shows it)
        lda #<560
        sta G_BASE+$13ea
        lda #>560
        sta G_BASE+$13eb
        lda #80
        sta G_BASE+$13ec
        lda #5
        sta G_BASE+$13ee
        lda #70
        sta G_BASE+$13f0
        lda #0
        sta G_BASE+$13e7
        sta G_BASE+$13ed
        sta G_BASE+$13ef
        sta G_BASE+$13f1
        lda pt_yl,x
        sta G_BASE+$13e8
        lda pt_yh,x
        sta G_BASE+$13e9
        stx t0                  ; message PTEXT_ID + x of the system bank
        lda #>PTEXT_ID
        sta t1
        lda #40
        sta dl_wx
        lda #0
        sta dl_wx+1
        sta dl_wh+1
        lda pt_yl,x
        sta dl_wy
        lda pt_yh,x
        sta dl_wy+1
        lda #<560
        sta dl_ww
        lda #>560
        sta dl_ww+1
        lda #80
        sta dl_wh
        lda #<MSGBUF
        sta p1
        sta dl_buf
        lda #>MSGBUF
        sta p1+1
        sta dl_buf+1
        jsr rcall
        dta a(msg_sys)
        lda G_BASE+$134a        ; white, whoever spoke last
        pha
        lda G_BASE+$134c
        pha
        lda #7
        sta G_BASE+$134a
        lda #0
        sta G_BASE+$134c
        lda #1
        sta dl_nw
        jsr rcall
        dta a(txt_colour)
        jsr rcall
        dta a(dlg_text)
        lda #0
        sta dl_nw
        pla
        sta G_BASE+$134c
        pla
        sta G_BASE+$134a
        clc                     ; shown: carry clear
px_x    rts

; dc(name): capitalised (moved here from dialog.asm: RAM is full)
o_dc    lda ha
        sta p0
        lda ha+1
        sta p0+1
        ldy #0
        lda (p0),y
        beq hdc_x
        cmp #'a'
        bcc hdc_n
        cmp #'z'+1
        bcs hdc_n
        sbc #$1f                ; (C = 0: - $20)
        sta (p0),y
hdc_n   iny
        lda (p0),y
        beq hdc_x
        cmp #'A'
        bcc hdc_n
        cmp #'Z'+1
        bcs hdc_n
        adc #$20
        sta (p0),y
        bne hdc_n
hdc_x   rts

; 1c(timer): 1 when the time is up (h_19 / h_1a's timers)
o_1c    ldy #0                  ; 1c(timer): 1 when the time is up
        lda frames              ; (the count is 8 bits: going back = it
        sec                     ; went past 255, so the time is up)
        sbc (ha),y
        iny
        cmp (ha),y
        bcc o1c_w
        sta (ha),y
        iny
        cmp (ha),y
        bcs o1c_w
        lda #0
        beq o1c_r
o1c_w   lda #1
o1c_r   sta hret
        lda #0
        sta hret+1
        rts

; ------------------------------------------------------------ opening
; The PC dissolves these in and out; here they are plain copies / clears.
ed_r    = ovar+112              ; ed's rectangle (x, y, w, h words)
ef_r    = ovar+120              ; ef's: the last picture's (the opening
                                ; and ending: no shop / pop-up then)

; 75(): the memory page cleared
o_75    lda #0
        sta rx0
        sta rx0+1
        sta ry0
        sta rcol
        sta rcolb
        lda #<639
        sta rx1
        lda #>639
        sta rx1+1
        lda #199
        sta ry1
        lda gpage
        pha
        lda mempg
        sta gpage
        jsr rcall
        dta a(rect_fill)
        pla
        sta gpage
        rts

; ed(rect): the rectangle of the memory page onto the screen
o_ed    ldy #7
oed_c   lda (ha),y
        sta ed_r,y
        dey
        bpl oed_c
        ldx #ed_r-ovar
        jmp r_show
; ee(): ed's rectangle cleared on the screen
o_ee    ldx #ed_r-ovar
        jmp r_clr
; ef(table, out): the last picture's rectangle onto the screen (out = 0)
; or cleared (1); -> the table after this picture's entries (up to 5
; words, the last one $FFFF or with bit 15 set)
o_ef    lda ha
        sta p3
        sta hret
        lda ha+1
        sta p3+1
        sta hret+1
        ora p3
        beq oef_r
        ldx #5
oef_w   ldy #1
        lda (p3),y
        sta t2
        dey
        lda (p3),y
        and t2
        sta t3
        clc
        lda p3
        adc #2
        sta p3
        bcc *+4
        inc p3+1
        lda t3
        cmp #$ff
        beq oef_e
        lda t2
        bmi oef_e
        dex
        bne oef_w
oef_e   lda p3
        sta hret
        lda p3+1
        sta hret+1
oef_r   ldx #7
oef_c   lda G_BASE+$13e6,x
        sta ef_r,x
        dex
        bpl oef_c
        ldx #ef_r-ovar
        lda ha+2
        bne r_clr
        ; (falls into r_show)

; the rectangle at ovar + X: memory page -> the shown page (host 1000)
r_show  lda ovar+2,x            ; offset y * 80 + x / 8
        sta t0
        lda ovar+3,x
        sta t1
        jsr mul80
        lda ovar+1,x
        sta t2
        lda ovar,x
        lsr t2
        ror
        lsr t2
        ror
        lsr t2
        ror
        clc
        adc t0
        sta ha
        sta ha+8
        lda t1
        adc t2
        sta ha+1
        sta ha+9
        lda #2
        sta ha+2
        lda #0
        sta ha+3
        sta ha+5
        sta ha+11
        lda G_BASE+$1396
        sta ha+10
        lda ovar+5,x            ; width / 8
        sta t2
        lda ovar+4,x
        lsr t2
        ror
        lsr t2
        ror
        lsr t2
        ror
        sta ha+4
        lda ovar+6,x
        sta ha+6
        lda ovar+7,x
        sta ha+7
        jsr rcall
        dta a(h_1000)
        rts
; the rectangle at ovar + X cleared (colour 0) on the shown page
r_clr   lda ovar,x
        sta rx0
        clc
        adc ovar+4,x
        sta rx1
        lda ovar+1,x
        sta rx0+1
        adc ovar+5,x
        sta rx1+1
        lda rx1
        bne *+4
        dec rx1+1
        dec rx1
        lda ovar+3,x            ; lines: y / 2 .. (y + h + 1) / 2 - 1
        lsr                     ; (as pictures are halved: an odd
        lda ovar+2,x            ; height keeps its last line)
        ror
        sta ry0
        sec
        lda ovar+2,x
        adc ovar+6,x
        sta t0
        lda ovar+3,x
        adc ovar+7,x
        lsr
        lda t0
        ror
        sec
        sbc #1
        sta ry1
        lda #0
        sta rcol
        sta rcolb
        lda gpage
        pha
        lda G_BASE+$1396
        sta gpage
        jsr rcall
        dta a(rect_fill)
        pla
        sta gpage
        rts
; t0:t1 *= 80
mul80   lda t0                  ; * 16 -> t2:t3
        asl
        rol t1
        asl
        rol t1
        asl
        rol t1
        asl
        rol t1
        sta t0
        sta t2
        lda t1
        sta t3
        asl t0                  ; * 64
        rol t1
        asl t0
        rol t1
        clc
        lda t0
        adc t2
        sta t0
        lda t1
        adc t3
        sta t1
        rts

        icl '../gen/ptext.asm'
