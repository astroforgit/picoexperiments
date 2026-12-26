; POKEY: channel 1 fans, 2 bolts, 3 bursts, 4 nectar; the title tune
snd_shot dta 0
snd_boom dta 0

sound   lda kstate
        bne so_quiet
        lda sp1
        asl
        asl
        asl
        sta t0
        lda sp0
        :5 lsr
        ora t0
        eor #$ff
        clc
        adc #90
        sta AUDF1
        lda #$82
        bne so_c1
so_quiet lda #0
so_c1   sta AUDC1
        lda snd_shot
        beq so_s
        dec snd_shot
        lda #14
        sec
        sbc snd_shot
        asl
        asl
        sta AUDF1+2
        lda snd_shot
        lsr
        ora #$a0
so_s    sta AUDC1+2
        lda snd_boom
        beq so_b
        dec snd_boom
        lda #70
        sec
        sbc snd_boom
        sta AUDF1+4
        lda snd_boom
        lsr
        lsr
        cmp #11
        bcc so_b1
        lda #11
so_b1   ora #$80
so_b    sta AUDC1+4
        lda kstate
        bne so_off
        lda fuelling
        beq so_low
        lda #120                ; rises while the tank fills
        sec
        sbc fuel1
        sta AUDF1+6
        lda tick
        and #4
        beq so_off
        lda #$a5
        bne so_4
so_low  lda fuel1
        cmp #24
        bcs so_off
        lda tick
        and #31
        cmp #6
        bcs so_off
        lda #50
        sta AUDF1+6
        lda #$a6
        bne so_4
so_off  lda #0
so_4    sta AUDC1+6
        rts

silence ldx #7
        lda #0
si_l    sta AUDF1,x
        dex
        bpl si_l
        rts

; title tune: a new note every 9 frames
tune    dec tu_t
        bpl tu_env
        lda #8
        sta tu_t
        ldx tu_p
        inx
        cpx #32
        bcc tu_1
        ldx #0
tu_1    stx tu_p
        lda tu_hi,x
        sta AUDF1
        txa
        lsr
        lsr
        tax
        lda tu_lo,x
        sta AUDF1+2
tu_env  lda tu_t
        lsr
        ora #$a0
        ldx AUDF1
        sta AUDC1
        lda tu_p
        and #3
        cmp #2
        lda #$a2
        bcc tu_b
        lda #$a1
tu_b    sta AUDC1+2
        rts
tu_t    dta 0
tu_p    dta 31
tu_hi   dta 121,96,81,64,72,81,96,81,108,81,72,53,60,72,81,72
        dta 96,81,60,47,53,60,81,60,91,72,60,53,64,72,91,108
tu_lo   dta 243,243,217,217,193,193,182,162
