;==============================================================================
; The packed title pose: hiding, unpacking and turning it (see title.asm)
;==============================================================================
; The pose arrives at $4000; spread it over the spare columns.
.proc hide_picture
        lda #0
        sta p0
        sta p1
        lda #CLEAN
        sta p1+1
        lda #$40
        sta p0+1
        ldx #8                  ; 2048 bytes fill them all
?byte   ldy #0
        lda (p0),y
        sta (p1),y
        jsr spare_next
        inc p0
        bne ?byte
        inc p0+1
        dex
        bne ?byte
        rts
.endp
.proc spare_next                ; p1 to the next spare byte
        inc p1
        beq ?page
        lda p1
        and #31
        cmp #4
        bne ?ok
        lda p1
        clc
        adc #24
        sta p1
?ok     rts
?page   inc p1+1
        rts
.endp

; tools/build.py pack(): 0-127 = that many bytes + 1 follow as they are;
; 128-255 = repeat (n-128)+3 bytes from (next byte)+1 back.
.proc unpack
        lda #0
        sta p0
        sta p1
        lda #CLEAN
        sta p1+1
        lda #>COLUMNS
        sta p0+1
?token  jsr ?get
        cmp #128
        bcs ?repeat
        tax
?plain  jsr ?get
        jsr ?put
        dex
        bpl ?plain
        bmi ?more
?repeat sbc #125
        tax
        jsr ?get
        eor #$FF
        clc
        adc p0
        sta p2
        lda p0+1
        adc #$FF
        sta p2+1
?copy   lda (p2),y
        jsr ?put
        inc p2
        bne ?same
        inc p2+1
?same   dex
        bne ?copy
?more   lda p0+1
        cmp #>[COLUMNS+4608]
        bcc ?token
        rts
?get    ldy #0
        lda (p1),y
        sta t0
        jsr spare_next
        lda t0
        rts
?put    sta (p0),y
        inc p0
        bne ?ok
        inc p0+1
?ok     rts
.endp

; Unpacked by columns of 192 lines; the screen wants lines of 40 bytes.
.proc turn_columns
        lda #0
        sta p1
        sta t0
        tay
        lda #>COLUMNS
        sta p1+1
?column clc
        lda t0
        adc #<PICTURE
        sta p0
        lda #>PICTURE
        sta p0+1
        ldx #192
?line   lda (p1),y
        sta (p0),y
        inc p1
        bne ?same
        inc p1+1
?same   clc
        lda p0
        adc #40
        sta p0
        bcc ?low
        inc p0+1
?low    dex
        bne ?line
        inc t0
        lda t0
        cmp #24
        bcc ?column
        rts
.endp
        ert [COLUMNS+4608]&255
