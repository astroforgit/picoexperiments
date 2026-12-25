;==============================================================================
; Title screen: one pose of the dance animation, the logo and the menu, 160x192 in
; four colours (ANTIC E). It is drawn into the screen rings, which the game
; needs later, so the packed pose waits in the columns of the clean ring that
; nothing is ever drawn into: bytes 28-31 and 0-3 of every line.
;==============================================================================
PICTURE = $4010                 ; 102 lines end exactly at $5000
COLUMNS  = $6000
T_LIST  = $5F00

.proc title                     ; returns the chosen line in menu_i
        jsr wait_shown
        jsr blank
        lda #0
        sta m_song
        sta fade
        jsr clear_rings.screens
        jsr unpack
        jsr turn_columns

        lda #$70                ; the display list
        sta T_LIST
        sta T_LIST+1
        sta T_LIST+2
        ldx #196
        lda #$0E
?lines  sta T_LIST+2,x
        dex
        bne ?lines
        lda #$4E
        sta T_LIST+3
        sta T_LIST+3+104
        lda #<PICTURE
        sta T_LIST+4
        lda #>PICTURE
        sta T_LIST+5
        lda #0
        sta T_LIST+4+104
        lda #$50
        sta T_LIST+5+104
        lda #$41
        sta T_LIST+199
        lda #<T_LIST
        sta T_LIST+200
        lda #>T_LIST
        sta T_LIST+201

        jsr ?items
        lda #1
        sta title_on
        lda #0
        sta ticks
?wait   jsr one_tick
        lda joynew
        and #$C0
        bne ?pick
        lda joynew
        and #12
        beq ?wait
        ldx menu_i
        and #4
        bne ?up
        inx
        cpx #4
        bcc ?set
        ldx #0
        beq ?set
?up     dex
        bpl ?set
        ldx #3
?set    stx menu_i
        lda #SFX_click
        sta fx_id
        jsr ?items
        jmp ?wait
?pick   lda #SFX_click
        sta fx_id
        lda #0
        sta title_on
        jsr blank
        jmp clear_rings.screens ; the game never clears the borders

?items  ldx #3                  ; the chosen line bright with an arrow
?item   cpx menu_i
        beq ?bright
        lda #<txt_m_none
        ldy #>txt_m_none
        jsr ?arrow
        lda #$AA
        bne ?draw
?bright lda #<txt_m_arrow
        ldy #>txt_m_arrow
        jsr ?arrow
        lda #$FF
?draw   jsr title_line
        dex
        bpl ?item
        rts
?arrow  sta p1
        sty p1+1
        lda #$FF
        sta t5
        lda #24
        jmp title_text
.endp

title_lo dta <txt_m1,<txt_m2,<txt_m3,<txt_m4,<txt_m2h
title_hi dta >txt_m1,>txt_m2,>txt_m3,>txt_m4,>txt_m2h
title_y  dta 104,122,140,158

; Line X of the title in colour mask A ($AA pink, $FF bright).
.proc title_line
        sta t5
        txa
        tay
        cpx #1                  ; the mode line has two names
        bne ?name
        lda hardmode
        beq ?name
        ldy #4
?name   lda title_lo,y
        sta p1
        lda title_hi,y
        sta p1+1
        lda #26
.endp                           ; falls into title_text
; String (p1) at byte column A, line title_y,x: 8 wide pixels a character.
.proc title_text
        clc
        adc #<PICTURE
        sta p2
        lda #>PICTURE
        sta p2+1
        ldy title_y,x
?down   clc
        lda p2
        adc #40
        sta p2
        bcc ?same
        inc p2+1
?same   dey
        bne ?down
        stx t6
?char   ldy #0
        lda (p1),y
        cmp #255
        beq ?done
        tax
        lda #<font
        sta p0
        lda #>font
        sta p0+1
?glyph  dex
        bmi ?found
        clc
        lda p0
        adc #15
        sta p0
        bcc ?glyph
        inc p0+1
        bne ?glyph
?found  lda p2+1
        pha
        lda p2
        pha
        ldx #0
?row    stx t0
        txa
        tay
        lda (p0),y
        pha
        lsr
        lsr
        lsr
        lsr
        tax
        lda twice,x
        and t5
        ldy #0
        sta (p2),y
        pla
        and #15
        tax
        lda twice,x
        and t5
        iny
        sta (p2),y
        clc
        lda p2
        adc #40
        sta p2
        bcc ?low
        inc p2+1
?low    ldx t0
        inx
        cpx #15
        bcc ?row
        pla
        clc
        adc #2
        sta p2
        pla
        adc #0
        sta p2+1
        inc p1
        bne ?char
        inc p1+1
        bne ?char
?done   ldx t6
        rts
.endp
twice   dta $00,$03,$0C,$0F,$30,$33,$3C,$3F,$C0,$C3,$CC,$CF,$F0,$F3,$FC,$FF

; Story and credits: the talk that starts at text A, on a page of its own.
.proc full_page
        pha
        lda #0
        sta cam
        sta cam+1
        sta ccam
        sta ccam+1
        sta r_n
        sta r_n+1
        lda #1
        sta page
        jsr render              ; two empty pictures' worth of settings
        jsr wait_shown
        lda #$90                ; the title's blue
        sta c_pf2
        sta c_pf2+8
        pla
        jsr talk
        lda #0
        sta page
        rts
.endp
