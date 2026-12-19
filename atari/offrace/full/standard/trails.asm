; These 400 resident bytes used to hold the player mask. Add a second
; layer of particles with a wider arc and a wind trail behind the truck.
trailfx lda speed
        cmp #14
        bcc tailend
        lda flight
        bne tailend
        lda truckx
        lsr
        lsr
        lsr
        sta sprayx
        cmp #2
        bcc tailend
        cmp #30
        bcs tailend
        lda back
        clc
        adc #5
        sta dst+1
        lda #80
        sta dst
        lda #$aa
        ldx splash
        bne mist
        ldx mire
        bne sludge
        ldx course
        cpx #3
        beq mist
        cpx #2
        bne jet
sludge  lda #$00
        beq jet
mist    lda #$ff
jet     sta jetcolor
        lda tick
        lsr
        and #7
        tax
        lda #6
        sta row
fleck   lda scatter,x
        clc
        adc sprayx
        tay
        jsr spatter
        tya
        clc
        adc #9
        tay
        jsr spatter
        inx
        dec row
        bne fleck
tailend rts
scatter dta 79,119,38,159,78,198,118,39,79,119,38,159,78,198
speck dta $0c,$30,$03,$cc,$c0,$3c,$0c,$03,$0c,$30,$03,$cc,$c0,$3c
jetcolor dta 0
spatter lda (dst),y
        eor jetcolor
        and speck,x
        eor (dst),y
        sta (dst),y
        rts
; Draw on top of the player only. Brake lamps track the same sub-byte
; alignment as the rear body. A damaged motor emits drifting smoke.
taildetail lda PORTA
        and #1
        bne exhausttest
        lda carrow
        clc
        adc #9
        tay
        lda rowlo,y
        clc
        adc pos
        sta dst
        lda rowhi,y
        adc back
        sta dst+1
        lda frameid
        and #3
        tax
        ldy lampbyte,x
        lda (dst),y
        ora lampbit,x
        sta (dst),y
        tya
        clc
        adc #4
        tay
        lda (dst),y
        ora lampbit,x
        sta (dst),y
exhausttest lda damage
        cmp #5
        bcc clearsmoke
        lda back
        clc
        adc #5
        sta dst+1
        lda #0
        sta dst
        lda tick
        lsr
        and #7
        tax
        lda #4
        sta row
smoking lda smokes,x
        clc
        adc pos
        tay
        lda (dst),y
        and smokeink,x
        sta (dst),y
        inx
        dec row
        bne smoking
clearsmoke rts
lampbyte dta 0,0,1,1
lampbit dta $0c,$03,$c0,$30
smokes dta 201,200,161,120,81,160,119,201,201,200,161
smokeink dta $c3,$33,$0f,$3f,$c3,$fc,$f0,$30,$c3,$33,$0f
