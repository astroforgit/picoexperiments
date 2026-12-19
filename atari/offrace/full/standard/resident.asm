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
        dta [#*38]/64
        .endr
