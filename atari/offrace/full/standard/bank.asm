; One 130XE extended bank, CPU only. ANTIC always reads main RAM.
        org $5000
xedispatch
        cpy #6
        jeq xeengine
        cpy #5
        jeq xeimpact
        cpy #1
        jeq xecontact
        cpy #2
        jeq xesprite
        cpy #3
        jeq xemotion
        cpy #4
        jeq xeshadow
; 17-bit distance / 2048, including the second half of the race.
        lda dist+2
        lsr
        lda dist+1
        ror
        lsr
        lsr
        sta lane
        lda course
        :6 asl
        ora lane
        tax
        lda routes,x
        and #$70
        sta lane
        lda routes,x
        and #7
        sta surface
        tax
        lda symbols,x
        sta kind
        rts
symbols dta 0,2,76,88,2,2,2,2
xecontact
        lda surface
        cmp #4
        bcc solid
        beq xelaunch
        cmp #6
        beq frozen
        bcs hole
        lda #28
        ldx items+4
        beq bog
        lda #12
bog     sta mire
        jsr deepmud
        lsr speed
        rts
frozen  lda speed
        cmp #12
        bcc doneice
        lda #22
        sta slide
        lda truckx
        cmp #128
        lda #2
        bcc skid
        lda #$fe
skid    sta driftxe
doneice rts
hole    lda speed
        cmp #32
        bcs solid
        lsr speed
        rts
xelaunch  lda speed
        cmp #24
        bcc crawl
        ldx #8
        cmp #48
        bcc lift
        ldx #12
lift    stx flight
        sta takeoff
        rts
crawl   lsr speed
        rts
solid   jsr impact
        lda #32
        sta hurt
        lsr speed
        rts
; One step per display update.
xemotion jsr enhancedtick
        jsr terrainwear
        lda mire
        beq dryxe
        dec mire
        lda speed
        cmp #18
        bcc dryxe
        dec speed
dryxe   lda slide
        beq steady
        dec slide
        lda speed
        cmp #8
        bcc steady
        lda truckx
        clc
        adc driftxe
        cmp #12
        bcc steady
        cmp #245
        bcs steady
        sta truckx
steady  rts
; Set up a short ground shadow for the unbanked drawing pass.
xeshadow jsr finalpose
        lda #25
        ldy flight
        sec
        sbc arcxe,y
        sta carrow
        rts
arcxe   dta 0,1,2,3,4,4,4,3,2,2,2,1,1
; Fetch an image only when the projected size or alignment changes.
xesprite lda surface
        sec
        sbc #4
        sta src
        asl
        adc src
        asl
        asl
        sta src
        txa
        sec
        sbc #16
        clc
        adc src
        cmp cached
        beq haveart
        sta cached
        lsr
        clc
        adc #$60
        sta src+1
        lda cached
        and #1
        clc
        ror
        ror
        sta src
        ldy #0
getink  lda (src),y
        sta $1f50,y
        iny
        cpy #64
        bne getink
getmask lda (src),y
        sta $9550-64,y
        iny
        bpl getmask
haveart lda #$50
        sta src
        sta alpha
        lda #$1f
        sta src+1
        lda #$95
        sta alpha+1
        rts
        icl 'wear-xe.asm'
routes  ins 'build/routes'
        icl 'summit.asm'
        .if *>$5a00
        .error "enhanced bank full"
        .endif
        org $5a00
profiles ins 'build/grades'
        .if *>$6000
        .error "XE code overflow"
        .endif
        org $6000
        ins 'build/terrain'
        .if *>$7800
        .error "XE graphics overflow"
        .endif
        org $7800
bendsxe ins 'build/curve'
bendlo  ins 'build/curvelo'
bendhi  ins 'build/curvehi'
waves   ins 'build/terrainwave'
        .if *>$8000
        .error "profile overflow"
        .endif
; Use a temporary copy outside the window before the normal XEX loads.
        org $2000
xeinit  lda #$50
        ldx #$80
        jsr xecopy
        lda $d301
        pha
        lda #$e3
        sta $d301
        lda #$80
        ldx #$50
        jsr xecopy
        pla
        sta $d301
        rts
xecopy  sta xefrom+2
        stx xeto+2
        ldx #48
        ldy #0
xefrom  lda $5000,y
xeto    sta $8000,y
        iny
        bne xefrom
        inc xefrom+2
        inc xeto+2
        dex
        bne xefrom
        rts
        ini xeinit
