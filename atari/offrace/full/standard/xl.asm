stock = 1
screen = $4000
menuorg = $8a10
; 4x4 Off-Road Racing • stock 64K XL/XE, PAL, BASIC off
PORTA = $d300
TRIG0 = $d010
CONSOL = $d01f
AUDF1 = $d200
AUDC1 = $d201
p0 = $80
src = $82
dst = $84
back = $86
row = $87
wid = $88
sprheight = $89
stage = $8a
pos = $8b
mask = $8c
phase = $8d
        .ifdef xe
        icl 'bank.asm'
        icl 'poses.asm'
        .endif
        icl 'opening.asm'

        org $2000
        jmp start
        icl 'physics.asm'
start   cld
        lda #0
        sta $22f
        sta $d400
        sta $d208
        sta $d01d
        sta $26f
        sta $2c8
        sta $2c6
        sta stage
        lda #14
        sta $2c5
        lda #3
        sta $d20f
        lda #$40
        sta back
restorexl
        lda #<dl
        sta $230
        lda #>dl
        sta $231
        lda #<dli
        sta $200
        lda #>dli
        sta $201
        jmp garage
reset   lda #0
        ldx #passed-state
clear   sta state,x
        dex
        bpl clear
        lda #128
        sta truckx
        lda #16
        sta bend
        lda #17
        sta place
        lda #1
        sta state
        jsr setuptruck
        .ifdef xe
        jsr newfield
        jsr xereset
        .else
        jsr newfield
        .endif
loop    lda state
        cmp #2
        jeq results
        jsr manager
        lda $14
        sta began
running jsr drive
        lda state
        cmp #1
        bne display
        jsr drive
        .ifdef xe
display ldy #3
        jsr xecall
        jsr engine
        .else
display jsr engine
        .endif
        jsr road
        jsr weather
        jsr world
; Only change LMS addresses during a vertical blank.
wait    lda $14
        sec
        sbc began
        cmp #2
        bcc wait
        lda back
        sta roadadr+1
        eor #8
        sta back
        ldx course
        lda skylo,x
        sta skyadr
        lda skyhi,x
        sta skyadr+1
        jsr lighting
        lda #$22
        sta $22f
        lda #$c0
        sta $d40e
        jsr hud
        jmp loop
began   dta 0

; DLI palette transitions after title, skyline, dirt track and dashboard.
dli     pha
        txa
        pha
        ldx stage
        lda bg,x
        sta $d40a
        sta $d01a
        lda pf0,x
        sta $d016
        lda pf1,x
        sta $d017
        lda pf2,x
        sta $d018
        inx
        txa
        and #3
        sta stage
        pla
        tax
        pla
        rti
bg      dta $02,$00,0,0
pf0     dta $9c,$24,$ac,$0e
pf1     dta $46,$28,$64,$0e
pf2     dta $0e,$0e,$0e,0
skylo   dta 0,$c0,0,$c0
skyhi   dta $50,$55,$60,$65
ground  dta $1a,$38,$c6,$9a
hills   dta $26,$34,$c6,$86
        .align $100
dl      dta $70,$70,$70,$c2,a(title)
        dta $4e
skyadr  dta a($5000)
        :34 dta $0e
        dta $8e,$4d
roadadr dta a($4000)
        :40 dta $0d
        dta $8d,$4e,a($5b80)
        :25 dta $0e
        dta $4e,a($6b80)
        :24 dta $0e
        dta $8e,$42,a(status),$41,a(dl)
        icl 'traffic.asm'
        .if *>$2400
        .error "traffic overlap"
        .endif
        .align $100
title   :40 dta 0
status  dta d'P17 G1 00:00 00 MPH  000% FUEL 00 CANS 0'
        icl 'distance.asm'
        .if *>$2500
        .error "distance overlap"
        .endif
        .align $100
names   dta d' BAJA        ',d' DEATH VALLEY',d' GEORGIA     ',d' MICHIGAN    '
msgs    dta d'  SELECT COURSE   FIRE RACE'
        dta d'     4X4 OFF-ROAD RACING   '
        dta d'         FINISH            '
        dta d'         CRASH!            '
        dta d'         OFF ROAD          '
        dta d'    LOW FUEL - DOWN TO PIT '
        dta d'     GAS CAN USED +2 SEC   '
        dta d'    LOW FUEL - AUTO CAN    '
namepos dta 0,13,26,39
msgpos  dta 0,27,54,81,108,135,162,189

; 42 rows of ANTIC D. Pre-shifted sources share a page for each row.
        .ifdef xe
road
        .else
road    ldx bend
        lda curvelo,x
        clc
        adc #<curve
        sta p0
        lda curvehi,x
        adc #>curve
        sta p0+1
        .endif
        lda dist+1
        and #1
        tax
        lda striplo,x
        sta pattern+1
        lda striphi,x
        sta pattern+2
        lda dist
        lsr
        lsr
        lsr
        lsr
        lsr
        lsr
        tax
        lda phases,x
        sta phase
        lda #0
        sta dst
        sta row
        lda back
        sta dst+1
        lda #$96
        sta src+1
        .ifdef xe
line    ldy row
        lda hillrows,y
        sta src+1
        lda curve,y
        .else
line    ldy row
        lda (p0),y
        .endif
        ldx phase
pattern ora stripes,x
        sta src
        ldy #0
        icl 'build/copy.asm'
        inc phase
        .ifndef xe
        inc src+1
        .endif
        clc
        lda dst
        adc #40
        sta dst
        bcc nextrow
        inc dst+1
nextrow inc row
        lda row
        cmp #42
        jne line
        rts
striplo dta <stripes,<(stripes+168)
striphi dta >stripes,>(stripes+168)
phases  dta 0,42,84,126
stripes ins 'build/phase'

world
        icl 'world.asm'
        .ifdef xe
player  jsr xeground
        jsr preparepose
        .else
player  jsr spray
        .endif
        lda #0
        sta kind
        lda truckx
        clc
        adc #10
        sta pos
        lsr
        and #3
        tax
        lda pos
        lsr
        lsr
        lsr
        sta pos
        .ifdef xe
        ldy carrow
        jsr paint
        jmp taildetail
        .else
        ldy #25
        jmp paint
        .endif
        icl 'objects.asm'
drawobj ldy depth
        lda kind
        cmp #2
        bne rival
        lda #16
        bne addsize
rival   cmp #18
        bne addsize
        lda #4
addsize clc
        adc sizeid,y
        tax
; Projected center uses signed coordinates around 128, including wrapped verges.
        lda objx
        lsr
        lsr
        sta pos
        lda lane
        cmp #80
        bcc center
        cmp #96
        bcs rightside
        lda pos
        cmp #50
        bcc center
        lda #0
        sta pos
        beq center
rightside lda pos
        cmp #12
        bcs center
        lda #63
        sta pos
center  lda widths,x
        sta wid
        lda pos
        clc
        adc #8
        sec
        sbc wid
        lsr
        sta pos
        bcc side
        inx
side    ldy fine
        lda bottoms,y
        .ifdef xe
        ; A downhill projection can put the rival under the bonnet before
        ; we reach it. Apply the same limit on approach and when pulling out.
        cmp #25
        bcc heightok
        ldy kind
        cpy #18
        bne heightok
        ldy fine
        cmp rivalfloor,y
        bcc heightok
        lda rivalfloor,y
        .endif
heightok sec
        sbc heights,x
        bcs onscreen
        lda #0
onscreen tay
paint   lda pos
        clc
        adc widths,x
        cmp #41
        bcs skip
        lda rowlo,y
        clc
        adc pos
        sta dst
        lda rowhi,y
        adc back
        sta dst+1
        lda src0,x
        sta src
        lda src1,x
        sta src+1
        lda widths,x
        sta wid
        lda heights,x
        sta sprheight
        lda src
        sta alpha
        lda src+1
        clc
        adc #9
        sta alpha+1
        .ifdef xe
        jsr xeart
        jmp fastpaint
        .else
paintrow ldy wid
        dey
pixel   lda (dst),y
        and (alpha),y
        sta color
        lda (src),y
        ora color
        sta (dst),y
        dey
        bpl pixel
        lda src
        clc
        adc wid
        sta src
        sta alpha
        bcc nd
        inc src+1
        inc alpha+1
nd      lda dst
        clc
        adc #40
        sta dst
        bcc nh
        inc dst+1
nh      dec sprheight
        bne paintrow
        .endif
skip    rts
alpha = $90
color = $8e
savey = $8f

hud     jsr instruments
        ldx course
        ldy namepos,x
        ldx #0
namecp  lda names,y
        sta title,x
        iny
        inx
        cpx #13
        bne namecp
        ldx state
        cpx #1
        bne label
        lda canflash
        beq checkgas
        dec canflash
        ldx #6
        bne label
checkgas lda fuel
        cmp #13
        bcs nofuelwarn
        ldx #5
        lda items+12
        beq label
        ldx #7
        bne label
nofuelwarn
        lda hurt
        beq shoulder
        ldx #3
        bne label
shoulder lda rough
        beq label
        ldx #4
label   jsr navigator
        bcs navdone
        ldy msgpos,x
        ldx #13
msgcp   lda msgs,y
        sta title,x
        iny
        inx
        cpx #40
        bne msgcp
navdone jsr gasreadout
        lda place
        ldx #1
        jsr number
        lda mins
        ldx #7
        jsr number
        lda secs
        ldx #10
        jsr number
        lda speed
        ldx #13
        jsr number
        jsr routepos
        tax
        lda progress,x
        ldx #0
        stx status+21
        ldx state
        cpx #2
        bne pc
        lda #17
        sta status+21
        lda #0
pc      ldx #22
        jsr number
        ; Independent XOR pointers keep both hands correct after a shift.
        ldx speed
        lda speedstep,x
        cmp lastspeed
        beq tacho
        pha
        lda lastspeed
        bmi first
        jsr dial
first   pla
        sta lastspeed
        jsr dial
tacho   lda rpm
        clc
        adc #17
        cmp lastrev
        beq done
        pha
        lda lastrev
        bmi initialrev
        jsr dial
initialrev pla
        sta lastrev
        jmp dial
done    rts
lastspeed dta $ff
lastrev dta $ff
number  ldy #16
tens    cmp #10
        bcc units
        sec
        sbc #10
        iny
        bne tens
units
        pha
        tya
        sta status,x
        pla
        ora #16
        sta status+1,x
        rts
dial    tax
        lda handlo,x
        sta src
        lda handhi,x
        sta src+1
        ldy #0
point   lda (src),y
        sta dst
        iny
        lda (src),y
        sta dst+1
        iny
        lda (src),y
        sty savey
        ldy #0
        eor (dst),y
        sta (dst),y
        ldy savey
        iny
        cpy #36
        bne point
        rts
handlo  :34 dta <(hands+36*#)
handhi  :34 dta >(hands+36*#)
hands   ins 'build/needles'
instruments lda fuel
        ldx #0
fuelten cmp #10
        bcc fuelshow
        sbc #10
        inx
        bne fuelten
fuelshow pha
        txa
        ldy #4
        jsr fueldigit
        pla
        ldy #5
        jsr fueldigit
        ldx #5
lamps   lda damage,x
        .ifdef xe
        cmp oldlamp,x
        beq lampnext
        sta oldlamp,x
        .endif
        tay
        lda spotlo,x
        sta dst
        lda spothi,x
        sta dst+1
        stx savey
        tya
        tax
        ldy #0
        lda fd0,x
        sta (dst),y
        ldy #40
        sta (dst),y
        ldy #80
        lda fd1,x
        sta (dst),y
        ldy #120
        sta (dst),y
        ldy #160
        lda fd2,x
        sta (dst),y
        ldy #200
        sta (dst),y
        lda dst
        clc
        adc #240
        sta dst
        bcc lowok
        inc dst+1
lowok   ldy #0
        lda fd3,x
        sta (dst),y
        ldy #40
        sta (dst),y
        ldy #80
        lda fd4,x
        sta (dst),y
        ldy #120
        sta (dst),y
        ldx savey
lampnext dex
        bpl lamps
        rts
topstat = $5b80+12*40+24
botstat = $6b80+7*40+24
spotlo dta <topstat,<(topstat+6),<(topstat+12),<botstat,<(botstat+6),<(botstat+12)
spothi dta >topstat,>(topstat+6),>(topstat+12),>botstat,>(botstat+6),>(botstat+12)
fueldigit tax
        lda fd0,x
        sta $6b80+10*40,y
        lda fd1,x
        sta $6b80+11*40,y
        lda fd2,x
        sta $6b80+12*40,y
        lda fd3,x
        sta $6b80+13*40,y
        lda fd4,x
        sta $6b80+14*40,y
        rts
fd0 dta $fc,$30,$fc,$fc,$cc,$fc,$fc,$fc,$fc,$fc
fd1 dta $cc,$f0,$0c,$0c,$cc,$c0,$c0,$0c,$cc,$cc
fd2 dta $cc,$30,$fc,$fc,$fc,$fc,$fc,$30,$fc,$fc
fd3 dta $cc,$30,$c0,$0c,$0c,$0c,$cc,$30,$cc,$0c
fd4 dta $fc,$fc,$fc,$fc,$0c,$fc,$fc,$30,$fc,$fc
        icl 'effects.asm'
        icl 'transmission.asm'
partsheet ins 'build/partsheet'
        icl 'build/tables.asm'
        .ifdef xe
        .if *>$9550
        .error "XE mask scratch overlap"
        .endif
        .endif
        .if *>$9600
        .error "code overflow"
        .endif
        org $5000
        ins 'build/sky0'
        org $55c0
        ins 'build/sky1'
        org $5b80
        ins 'build/dash',0,1040
        org $6000
        ins 'build/sky2'
        org $65c0
        ins 'build/sky3'
        org $6b80
        ins 'build/dash',1040,1040
        org $7000
        .ifdef xe
roadleft ins 'build/edges',0,42
roadright ins 'build/edges',42,42
; Rear wheels stay ahead of the bonnet through depth 45. Allow one
; extra row per step as the trucks draw alongside.
rivalfloor :46 dta 24
        .rept 18
        dta 25+#
        .endr
        org $7190
        ins 'build/sprites',400,1904
        org $7900
        icl 'trails.asm'
        .if *>$7a90
        .error "tyre FX overflow"
        .endif
        org $7a90
        ins 'build/sprites',2704
        .else
        ins 'build/sprites'
        .endif
        .if *>$8200
        .error "sprite overflow"
        .endif
        org $9600
        ins 'build/road'
        icl 'build/campaign.asm'
; Use row 14 after the truck count. Keep the existing checkpoint title.
gasreadout
        lda items+12
        ora #16
        sta status+39
        lda fuel
        ldx #31
        jmp number
servicehint
        ldx #0
        lda free
        beq roadside
        lda fuel
        cmp fullfuel
        bne hintcopy
        ldx #66
        bne hintcheck
roadside
        ldx #22
        lda fuel
        beq hintcopy
        ldx #88
hintcheck ldy #5
inspectpart lda damage,y
        cmp #9
        bcs repairstop
        dey
        bpl inspectpart
        cpx #88
        beq hintdone
        bne hintcopy
repairstop ldx #44
        lda free
        bne hintcopy
        lda items+6,y
        bne hintcopy
        cpy #2
        bne needquick
        lda items+17
        bne hintcopy
needquick ldx #88
hintcopy ldy #0
hintloop lda hints,x
        sta screen+14*40+15,y
        inx
        iny
        cpy #22
        bne hintloop
hintdone rts
hints   dta d'FREE FUEL - USE REFUEL'
        dta d'OUT OF GAS - REFUEL   '
        dta d'REPAIR PART AT 9      '
        dta d'TANK FULL - READY     '
        dta d'NO SPARE - QUICK FIX  '

; ANTIC D banner uses PF2 for the accent, ANTIC 2 needs navy for text.
bannercolors
        jsr workshop
        lda #$40
        sta $d40e
        lda #<bannerdli
        sta $200
        lda #>bannerdli
        sta $201
        lda #$0e
        sta $2c5
        ldx card
        lda #$36
        cpx #4
        bcc accent
        cpx #8
        bcs accent
        lda hills-4,x
accent  sta $2c6
        lda #$c0
        sta $d40e
        rts
bannerdli
        pha
        lda #$82
        sta $d40a
        sta $d018
        pla
        rti
        .ifdef xe
        .if *>$9550
        .error "XE mask scratch overlap"
        .endif
        .endif
        .if *>$9600
        .error "banner code overflow"
        .endif
        ; The upper road buffer ends at $4e8f and is never menu memory.
        org $4e90
        icl 'workshop.asm'
        icl 'service.asm'
        .if *>$5000
        .error "workshop code overflow"
        .endif
        .ifdef xe
        .if mainend>$1f50
        .error "XE image scratch overlap"
        .endif
        org $1f50
        :64 dta 0
        org $9550
        :64 dta 0
        run start
        .else
        run start
        .endif
