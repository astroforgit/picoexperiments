; Further truck follows its own line. At each overtake the trailing
; edge of that projection becomes the new near driver's starting depth.
farvisible dta 0
nearz dta 0
farz dta 0
packcars
        lda #0
        sta farvisible
        lda fine
        sta nearz
        ldx place
        cpx #17
        beq firstpair
        tax
        lda gapdepth,x
        sta farz
        txa
        sec
        sbc farz
        clc
        adc #38
        sta nearz
        jmp havegap
firstpair sec
        sbc #26
        bcc solo
        sta farz
havegap lda place
        cmp #3
        bcc solo
        lda farz
        sta fine
        lda place
        and #1
        beq farside
        lda #64
farside sta lane
        lda #4
        sta kind
        inc farvisible
        jsr object
solo    lda nearz
        sta fine
        rts

; The starting gate scrolls out of view. The finish stripe approaches
; the wheels during the last 2048 distance units.
gantry  lda dist+2
        beq starting
        cmp #1
        jne nogate
        lda dist+1
        cmp #248
        jcc nogate
        ; Project the last 2,048 units through the same depth map as traffic.
        and #7
        :3 asl
        sta stripey
        lda dist
        :5 lsr
        ora stripey
        tax
        ldy bottoms,x
        sty stripey
        lda #$cc
        cpy #16
        bcc smallchecks
        lda #$f0
smallchecks sta lineink
        jsr finishrow
        inc stripey
        lda lineink
        eor #$ff
        sta lineink
        jmp finishrow
starting lda dist+1
        cmp #4
        jcs nogate
        asl
        asl
        sta stripey
        lda dist
        lsr
        lsr
        lsr
        lsr
        lsr
        lsr
        ora stripey
        tax
        clc
        adc #23
        sta stripey
        txa
        lsr
        eor #7
        ldx #0
signboard sta signy
        tay
        lda rowlo,y
        sta dst
        lda rowhi,y
        clc
        adc back
        sta dst+1
        lda #9
        sta row
boardline ldy #13
        .rept 14
        lda $7000,x
        sta (dst),y
        inx
        iny
        .endr
        jsr nextband
        dec row
        bne boardline
        lda stripey
        sec
        sbc signy
        sec
        sbc #9
        bcc nopoles
        sta row
        beq nopoles
stand   ldy #13
        lda #$30
        sta (dst),y
        ldy #26
        sta (dst),y
        jsr nextband
        dec row
        bne stand
nopoles jsr waveflags
        ldy stripey
        lda rowlo,y
        sta dst
        lda rowhi,y
        clc
        adc back
        sta dst+1
        ldy #13
checker lda #$cc
        sta (dst),y
        tya
        clc
        adc #40
        tay
        lda #$33
        sta (dst),y
        tya
        sec
        sbc #39
        tay
        cpy #27
        bne checker
nogate  rts
stripey dta 0
signy dta 0
nextband lda dst
        clc
        adc #40
        sta dst
        bcc banddone
        inc dst+1
banddone rts
waveflags lda tick
        and #24
        asl
        asl
        tax
        lda #80
        sta dst
        lda back
        sta dst+1
        lda #8
        sta row
wave
        .rept 4
        lda $70fc,x
        ldy #9+#
        sta (dst),y
        ldy #27+#
        sta (dst),y
        inx
        .endr
        jsr nextband
        dec row
        bne wave
        rts
