; Decide after both trucks have moved. Never rewind lead or kick the
; player out of the lane. A clean pass requires full body clearance.
traffic lda fine
        cmp #45
        bcc cleartraffic
        lda truckx
        sec
        sbc objx
        clc
        adc #40
        cmp #80
        bcs beside
        lda alongside
        bne sideswipe
        lda following
        bne tailing
        lda pace
        asl
        sta following
        lda speed
        sec
        sbc #4
        bcc tailing
        cmp following
        bcc tailing
        sta following
tailing rts
beside  lda #1
        sta alongside
        bne unhook
cleartraffic lda #0
        sta alongside
unhook  lda #0
        sta following
        rts
sideswipe jmp sidecontact
