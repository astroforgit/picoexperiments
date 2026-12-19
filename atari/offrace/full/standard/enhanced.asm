; Main memory while extended RAM is mapped. ANTIC always reads main RAM.
curve   :42 dta 0
hillrows :42 dta 0
grade dta $ff
oldcurve dta $ff
yaw dta 2
frameid dta 0
oldframe dta $ff
artread dta 0,0
temperature dta 0
steerpower dta 5
shiftlen dta 3
thud dta 0
resetenhanced lda #$ff
        sta oldframe
        sta grade
        sta oldcurve
        lda #2
        sta yaw
        lda #5
        sta steerpower
        lda #3
        sta shiftlen
        lda #0
        sta thud
        sta temperature
        rts
; Cache the exact masked pose in two page-aligned strips. Both the
; blitter and its unbanked destination remain untouched by the copy.
preparepose
        lda frameid
        cmp oldframe
        jeq samepose
        sta oldframe
        lda artread
        sta src
        lda artread+1
        sta src+1
        lda $d301
        pha
        lda truck
        and #2
        asl
        clc
        adc #$e7
        sta $d301
        ldx #96
        lda frameid
        and #3
        cmp #3
        bne copycar
        ldx #112
copycar txa
        clc
        adc src
        sta alpha
        lda src+1
        adc #0
        sta alpha+1
        txa
        tay
        dey
getbody
        .rept 8
        lda (src),y
        sta $8600,y
        lda (alpha),y
        sta $8700,y
        dey
        .endr
        bpl getbody
        pla
        sta $d301
samepose rts
carart  lda #0
        sta src
        sta alpha
        lda #$86
        sta src+1
        lda #$87
        sta alpha+1
        rts
; Apply gradient to acceleration only. Top speed still respects damage.
pushgas lda damage+5
        cmp #7
        bcc power
        lda speed
        cmp #53
        bcs noaccel
power   lda tick
        and #2
        beq accelerate
        lda damage
        cmp #5
        bcs noaccel
        lda grade
        cmp #10
        bcs noaccel
accelerate inc speed
        lda grade
        cmp #3
        bcs noaccel
        lda tick
        and #6
        bne noaccel
        lda speed
        cmp vmax
        bcs noaccel
        cmp #53
        bcs noaccel
        inc speed
noaccel rts
        icl 'extras.asm'
        icl 'fastpaint.asm'
        .if *>$8600
        .error "resident enhancement overflow"
        .endif
        org $87ac
