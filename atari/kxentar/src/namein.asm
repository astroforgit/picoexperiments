; 93(x, y, prompt message, buffer, max): the name entry box (the PC's at
; 240,160 168x78).  Letters, Space and Delete edit, Return or fire accepts.
h_93    lda ha+6
        sta ni_bf
        lda ha+7
        sta ni_bf+1
        lda ha+8
        sta ni_max
        lda ha+4                ; the prompt -> TEXTBUF
        sta ha
        lda ha+5
        sta ha+1
        jsr h_88
        jsr ni_wid
        ldx #9                  ; the box
ni_b    lda ni_box,x
        sta ha,x
        dex
        bpl ni_b
        jsr h_42
        ldx #9
ni_o    lda ni_out,x
        sta ha,x
        dex
        bpl ni_o
        jsr h_44
        lda #7                  ; black on white, like the PC
        sta dbg
        lda #0                  ; (after a popup: white text)
        sta dfg
        lda #<248               ; the prompt's lines
        sta dcx
        sta dleft
        lda #>248
        sta dcx+1
        sta dleft+1
        lda #168
        sta dcy
        lda #0
        sta dcy+1
        lda #<TEXTBUF
        sta p1
        lda #>TEXTBUF
        sta p1+1
ni_pl   jsr ni_get
        bne ni_pc
        jsr ni_get              ; end of a line: another one?
        beq ni_ed
        cmp #'^'                ; (the input field's template)
        beq ni_ed
        pha
        lda #$0a
        jsr dputc
        pla
ni_pc   jsr dputc
        jmp ni_pl
ni_ed   lda ni_bf
        sta p2
        lda ni_bf+1
        sta p2+1
        jsr h_6d
        lda #0
        sta ni_held
ni_draw lda #7                  ; the name and a cursor
        sta rcol
        lda #<256
        sta rx0
        sta dcx
        sta dleft
        lda #>256
        sta rx0+1
        sta dcx+1
        sta dleft+1
        lda #<399
        sta rx1
        lda #>399
        sta rx1+1
        lda #104
        sta ry0
        lda #111
        sta ry1
        jsr rect_fill
        lda #208
        sta dcy
        ldy #0
ni_dl   sty ni_n
        lda (p2),y
        beq ni_cur
        jsr dputc
        ldy ni_n
        iny
        bne ni_dl
ni_cur  lda #$db                ; a block
        jsr dputc
ni_wait jsr wait_frame
        lda dbg_key             ; (tests)
        and #$10
        bne ni_x
        lda TRIG0
        beq ni_x
        lda SKSTAT
        and #4
        beq ni_dn
        lda #0
        sta ni_held
        beq ni_wait
ni_dn   lda ni_held
        bne ni_wait
        inc ni_held
        lda KBCODE
        cmp #$0c                ; Return
        beq ni_x
        and #$3f
        cmp #$34                ; Delete
        bne ni_ch
        ldy ni_n
        beq ni_wait
        dey
        lda #0
        sta (p2),y
        jmp ni_draw
ni_ch   tax
        lda ni_asc,x
        beq ni_wait
        ldy ni_n
        cpy ni_max
        bcs ni_wait
        bit KBCODE              ; Shift: upper case
        bvc *+4
        and #$df
        sta (p2),y
        iny
        lda #0
        sta (p2),y
        jmp ni_draw
ni_x    lda #0
        sta hret
        sta hret+1
        jmp h_6d

ni_get  ldy #0
        lda (p1),y
        inc p1
        bne *+4
        inc p1+1
        cmp #0
        rts

; the box as wide as the prompt's longest line (at least the PC's 168)
ni_wid  lda #<TEXTBUF
        sta p1
        lda #>TEXTBUF
        sta p1+1
        lda #19                 ; (19 * 8 + 16 = 168)
        sta ni_l
        ldx #0
nq_1    jsr ni_get
        beq nq_e
        inx
        bne nq_1
nq_e    cpx ni_l
        bcc *+5
        stx ni_l
        jsr ni_get              ; end of a line: another one?
        beq nq_x
        cmp #'^'
        beq nq_x
        ldx #1
        bne nq_1
nq_x    lda #0                  ; w = 8 * n + 16
        sta ni_box+5
        lda ni_l
        asl
        rol ni_box+5
        asl
        rol ni_box+5
        asl
        rol ni_box+5
        clc
        adc #16
        sta ni_box+4
        bcc *+5
        inc ni_box+5
        clc                     ; x1 = 240 + w - 1
        lda ni_box+4
        adc #<239
        sta ni_out+4
        lda ni_box+5
        adc #>239
        sta ni_out+5
        rts
ni_l    dta 0

ni_box  dta a(240),a(160),a(168),a(78),a(7)
ni_out  dta a(240),a(160),a(407),a(237),a(1)
ni_max  dta 0
ni_bf   dta a(0)
ni_n    dta 0
ni_held dta 0
; keyboard codes -> lower case letters / space
ni_asc  dta c'lj',0,0,0,c'k',0,0,c'o',0,c'pu',0,c'i',0,0
        dta c'v',0,c'c',0,0,c'bxz',0,0,0,0,0,0,0,0
        dta 0,c' ',0,c'n',0,c'm',0,0,c'r',0,c'ey',0,c'twq'
        dta 0,0,0,0,0,0,0,0,c'fhd',0,0,c'gsa'
