surface dta 0
flight  dta 0
mire    dta 0
slide   dta 0
driftxe dta 0
cached  dta $ff
carrow  dta 25
xecall  lda $d301
        pha
        lda #$e3
        sta $d301
        jsr xedispatch
        pla
        sta $d301
        rts
xeart   lda kind
        cmp #2
        bne normalart
        lda surface
        cmp #4
        bcc normalart
        ldy #2
        jmp xecall
normalart rts
xereset lda #0
        sta flight
        sta mire
        sta slide
        lda #$ff
        sta cached
        rts
xeground ldy #4
        jsr xecall
        lda flight
        beq xetires
        lda truckx
        lsr
        lsr
        lsr
        clc
        adc #3
        tay
        lda back
        clc
        adc #6
        sta dst+1
        lda #64
        sta dst
        lda #0
        .rept 4
        sta (dst),y
        iny
        .endr
        rts
xetires   jmp spray

; Select damage by contact. Rival collisions keep the general wear model.
xepart  lda kind
        cmp #18
        beq general
        ldx #2          ; barricade through the radiator
        lda surface
        cmp #2
        beq decided
        ldx #1          ; rocks and potholes strike the tyres
decided rts
general lda lane
        lsr
        lsr
        lsr
        lsr
        clc
        adc segment
        adc course
which   cmp #6
        bcc breakit
        sbc #6
        bcs which
breakit tax
        rts
