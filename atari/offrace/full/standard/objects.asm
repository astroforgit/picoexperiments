object  lda fine
        lsr
        lsr
        sta depth
        ; Reverse the exact source shift used by the road row.
        .ifdef xe
        ldx fine
        ldy bottoms,x
        lda curve,y
        .else
        ldx bend
        lda curvelo,x
        clc
        adc #<curve
        sta p0
        lda curvehi,x
        adc #>curve
        sta p0+1
        ldx fine
        ldy bottoms,x
        lda (p0),y
        .endif
        tax
        asl
        asl
        asl
        sta objx
        lda #224
        cpx #64
        bcc alignedrow
        lda #220
alignedrow sec
        sbc objx
        sta objx
        ldx lane
        lda lane_lo,x
        clc
        adc #<lane0
        sta p0
        lda lane_hi,x
        adc #>lane0
        sta p0+1
        ldy fine
        lda objx
        clc
        adc (p0),y
        sta objx
        lda kind
        cmp #18
        bne notcar
        jsr approach
notcar  lda lane
        cmp #80
        bcs drawobj
        lda fine
        cmp #52             ; bumpers meet before the sprites overlap deeply
        bcc drawobj
        lda objx
        sec
        sbc truckx
        clc
        adc #32
        cmp #64
        bcs drawobj
        lda kind
        cmp #18
        beq rivalhit
        lda fine
        cmp #56
        bcc drawobj
        lda hurt
        bne drawobj
        lda passed
        bne drawobj
        inc passed
        lda kind
        cmp #88
        .ifdef xe
        beq shallow
        ldy #1
        jsr xecall
        jmp drawobj
shallow jsr wetroad
        .else
        bne hit
        jsr wetroad
        .endif
        jmp drawobj
rivalhit lda place
        cmp lastcar
        beq rebound
        sta lastcar
        lda hurt
        bne rebound
        jsr scrape
        jmp drawobj
rebound jsr bump            ; still solid during cooldown, no repeated wear
        jmp drawobj
hit     jsr impact
        lda #32
        sta hurt
        lsr speed
