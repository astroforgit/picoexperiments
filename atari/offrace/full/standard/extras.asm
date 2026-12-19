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

; Start at depth 40. The finish traverses all 64 depths.
racelines lda dist+2
        beq starting
        cmp #1
        bne noline
        lda dist+1
        cmp #248
        bcc noline
        and #7
        bcs projectline
starting lda dist+1
        cmp #3
        bcs noline
        adc #5
projectline :3 asl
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
        jsr checkrow
        inc stripey
        lda lineink
        eor #$ff
        sta lineink
        jmp checkrow
noline  rts
stripey dta 0
