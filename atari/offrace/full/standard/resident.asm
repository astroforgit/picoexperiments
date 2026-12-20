oldlamp :6 dta $ff
surface dta 0
flight  dta 0
mire    dta 0
slide   dta 0
driftxe dta 0
sidehits dta 0
hardjumps dta 0
takeoff dta 0
dirtframes dta 0
dirtpart dta 0
wearflash dta 0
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
        jeq carart
        cmp #2
        bne normalart
        lda surface
        cmp #4
        bcc normalart
        ldy #2
        jmp xecall
normalart rts
xereset jsr resetenhanced
        lda #0
        sta flight
        sta mire
        sta slide
        sta sidehits
        sta hardjumps
        sta takeoff
        sta dirtframes
        sta dirtpart
        sta wearflash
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
xetires jsr trailfx
        jmp spray
gapdepth
        .rept 64
        dta [#*38+63]/64   ; round up so near depth never exceeds 63
        .endr

; Each row has its own perspective, bend and two-pixel scroll adjustment.
checkrow ldy stripey
        lda rowlo,y
        sta dst
        lda rowhi,y
        clc
        adc back
        sta dst+1
        lda curve,y
        asl
        asl
        bcc wholebyte
        ora #2
wholebyte sta lineshift
        lda hillrows,y
        sec
        sbc #$96
        tax
        lda roadright,x
        sec
        sbc lineshift
        cmp #160
        bcc rightok
        lda #159
rightok sta lineend
        lsr
        lsr
        sta lastbyte
        lda roadleft,x
        sec
        sbc lineshift
        bcs leftok
        lda #0
leftok  tax
        lsr
        lsr
        tay
        txa
        and #3
        tax
        ; Preserve the shoulder pixels in both partially covered bytes.
        lda (dst),y
        eor lineink
        and keepleft,x
        eor lineink
        sta (dst),y
        lda lineink
        iny
fillchecks cpy lastbyte
        beq lastcheck
        sta (dst),y
        iny
        bne fillchecks
lastcheck lda lineend
        and #3
        tax
        lda (dst),y
        eor lineink
        and keepright,x
        eor lineink
        sta (dst),y
        rts
keepleft dta 0,$c0,$f0,$fc
keepright dta $3f,$0f,$03,0
lineink dta 0
lineshift dta 0
lineend dta 0
lastbyte dta 0
