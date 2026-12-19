; Service menu. The static sheet is copied only on entry. Refreshing
; damage and the cursor does not require swapping RAM under the OS.
workshop lda page
        cmp #4
        beq tiles
        rts
tiles   lda card
        cmp #12
        beq redrawbars
        lda #12
        sta card
        ldx #0
tilecopy lda partsheet,x
        sta screen+$400,x
        lda partsheet+256,x
        sta screen+$500,x
        lda partsheet+512,x
        sta screen+$600,x
        lda partsheet+744,x
        sta screen+$400+744,x
        inx
        bne tilecopy
redrawbars
        ldx #5
nextbar lda damage,x
        asl
        asl
        clc
        adc damage,x
        sta gauge+1
        lda #$55
        cpx choice
        bne inactive
        lda #$ff
inactive sta mark+1
        ldy meterpos,x
        lda #5
        sta meterlen
        txa
        pha
gauge   ldx #0
barbyte lda gaugeink,x
        sta screen+$400+800,y
        sta screen+$400+840,y
mark    lda #$55
        sta screen+$400,y
        sta screen+$400+960,y
        iny
        inx
        dec meterlen
        bne barbyte
        pla
        tax
        dex
        bpl nextbar
        rts
meterlen dta 0
meterpos dta 2,8,14,20,26,32
gaugeink ins 'build/meters'
