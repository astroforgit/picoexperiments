        lda state
        cmp #1
        jne player
        .ifdef xe
        jsr racelines
        .endif
        lda dist+1
        and #7
        asl
        asl
        asl
        sta fine
        lda dist
        lsr
        lsr
        lsr
        lsr
        lsr
        ora fine
        sta fine
        lda dist+1
        and #8
        asl
        clc
        adc #80
        sta lane
        ldx course
        lda decor,x
        sta kind
        jsr object
        .ifdef xe
        ldy #0
        jsr xecall
        lda kind
        .else
        lda dist+1
        lsr
        lsr
        lsr
        ldx course
        clc
        adc offsets,x
        tax
        lda lanes,x
        sta lane
        txa
        and #15
        tax
        lda events,x
        .endif
        beq clearway
        sta kind
        lda lane
        sta hazardlane
        jsr object
        jmp cars
clearway lda #32
        sta hazardlane
cars        lda place
        cmp #1
        beq player
        lda lead+1
        asl
        asl
        sta fine
        lda lead
        lsr
        lsr
        lsr
        lsr
        lsr
        lsr
        ora fine
        sta fine
        .ifdef xe
        jsr packcars
        .endif
        lda place
        and #1
        asl
        asl
        asl
        asl
        asl
        ora #16             ; independent of carry returned by far sprite
        sta lane
        jsr choosepath
        lda #18
        sta kind
        jsr object
