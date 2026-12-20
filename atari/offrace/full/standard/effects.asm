; Per-rival target lane and lateral position in half-pixels.
pace       dta 0
hazardlane dta 0
rivalx     dta 0
rivalid    dta 0
skyphase   dta 0
drops      dta 0
sprayx     dta 0
spark      dta 0
pitwindow dta 0
newfield
        lda #0
        sta pitwindow
        sta rivalid
        sta gear
        sta splash
        sta shifttime
        sta drops
        sta skyphase
        lda strength
        sta pace
        rts

; Drivers pick an open lane on approach. Every fourth driver tries to
; close the inside gap, then commits before the player draws alongside.
choosepath
        lda place
        cmp rivalid
        beq knowncar
        sta rivalid
        lda #0
        sta lastcar
        sta doom
        lda #128
        sta rivalx
        lda lane
        sta stalk
        lda level
        beq knowncar
        lda place
        and #3
        bne knowncar
        inc doom
knowncar
        lda fine
        cmp #40
        bcs committed
        lda doom
        beq avoid
        lda truckx
        cmp #112
        bcc aimleft
        cmp #144
        bcs aimright
        lda #32
        bne targetlane
avoid   lda hazardlane
        cmp #32
        bcc aimright
        bne aimleft
        lda lane
        bne targetlane
aimleft lda #16
        bne targetlane
aimright lda #48
targetlane sta stalk
committed lda stalk
        sta lane
        lda place
        and #3
        tax
        lda pacebias,x
        clc
        adc strength
        sta pace
        rts
pacebias dta 1,0,255,0

; Move at most two displayed pixels per frame, even when retargeting.
approach lda objx
        sec
        sbc rivalx
        cmp #5
        bcc arrive
        cmp #252
        bcs arrive
        bmi movel
        lda #4
        bne movex
movel   lda #252
movex   clc
        adc rivalx
        sta objx
arrive  lda objx
        sta rivalx
        rts
; Reopen the gap without rolling back course distance. The second XE
; rival starts closer, so back off further in the compressed depth range.
bump    lda #10
        .ifdef xe
        ldx place
        cpx #17
        beq gapreset
        lda #5
        .endif
gapreset sta lead+1
        lda #0
        sta lead
        lda truckx
        cmp #44
        bcc pushrightside
        cmp #213
        bcs nudgeleft
        cmp objx
        bcc nudgeleft
        bne pushrightside
        cmp #128
        bcs nudgeleft
pushrightside clc
        adc #32
        bne nudged
nudgeleft sec
        sbc #32
nudged  sta truckx
        rts

; A soft fundamental and quiet exhaust. Road noise has its own channel.
mute    lda #0
        sta AUDC1
        sta $d203
        sta $d205
        .ifdef xe
        sta $d207
        .endif
        rts
engine  lda state
        cmp #1
        bne mute
        .ifdef xe
        ldy #6
        jsr xecall
        .else
        jsr automatic
        ldx rpm
        lda pitch,x
        sta AUDF1
        sta $d202
        lda #$a1
        ldx #$c1
        ldy TRIG0
        bne motor
        ldy shifttime
        bne motor
        ldy speed
        cpy vmax
        bcs motor
        lda #$a2
        ldx #$c2
motor   sta AUDC1
        stx $d203
        .endif
        lda hurt
        beq rolling
        asl
        eor #$7f
        sta $d204
        lda hurt
        lsr
        lsr
        ora #$81
        bne noise
rolling lda splash
        beq dryroad
        dec splash
        lsr
        lsr
        tax
        ora #$80
        sta $d205
        txa
        ora #28
        sta $d204
        rts
dryroad lda speed
        beq noise
        lda rough
        beq noise
        lda tick
        and #15
        clc
        adc #12
        sta $d204
        lda #$83
noise   sta $d205
        rts

; Eight stages per course. A dusk, night and dawn sequence preserves
; light markings and truck outlines. Courses 2 and 3 get rain and snow.
lighting
        lda dist+2
        lsr
        lda dist+1
        ror
        lsr
        lsr
        lsr
        lsr
        lsr
        tay
        sty skyphase
        lda skyink,y
        sta pf0
        lda sunink,y
        sta pf2
        lda roadink,y
        sta pf0+1
        lda hills,x
        sec
        sbc hillshade,y
        sta pf1
        lda ground,x
        sec
        sbc shade,y
        sta pf1+1
        rts
skyink  dta $9c,$9c,$3a,$46,$84,$84,$58,$9c
sunink  dta $0e,$0e,$1e,$2c,$0e,$0e,$1e,$0e
roadink dta $24,$24,$24,$22,$72,$72,$22,$24
hillshade dta 0,0,0,2,2,2,2,0
shade   dta 0,0,0,2,4,4,2,0

; Scatter falling streaks or flakes in the back buffer, behind vehicles.
weather lda course
        cmp #2
        bcc clearair
        lda skyphase
        beq clearair
        cmp #6
        bcs clearair
        inc drops
        lda course
        cmp #2
        bne snowfall
        inc drops
snowfall ldx #15
drop    lda dropy,x
        clc
        adc drops
        and #31
        tay
        lda rowlo,y
        sta dst
        lda rowhi,y
        clc
        adc back
        sta dst+1
        ldy dropx,x
        lda (dst),y
        ora #$0c
        sta (dst),y
        lda course
        cmp #2
        bne flake
        tya
        clc
        adc #40
        tay
        lda (dst),y
        ora #$30
        sta (dst),y
flake   dex
        bpl drop
clearair rts
dropx dta 1,17,5,22,10,37,8,32,14,25,3,28,12,34,19,30
dropy dta 12,5,18,28,9,21,30,4,24,16,2,26,19,10,14,0

; Back tyres throw small fans of dirt. A short flash of sparks replaces
; the spray on impact. Draw before the truck so its outline stays intact.
spray   lda hurt
        cmp #22
        bcs sparks
        lda splash
        beq drytires
        lda #16
        bne plume
drytires lda speed
        cmp #16
        bcc clearair
        lda #0
        beq plume
sparks  lda #8
plume   sta spark
        lda truckx
        lsr
        lsr
        lsr
        sta sprayx
        lda back
        clc
        adc #5
        sta dst+1
        lda splash
        beq nodrops
        jsr waterfan
nodrops lda #200             ; row 37, ending at row 41
        sta dst
        lda tick
        lsr
        and #3
        ora spark
        tax
        lda #4
        sta row
puff    lda particle,x
        clc
        adc sprayx
        tay
        lda (dst),y
        and keepdirt,x
        ora dustcolor,x
        sta (dst),y
        tya
        clc
        adc #7
        tay
        lda (dst),y
        and keepdirt,x
        ora dustcolor,x
        sta (dst),y
        inx
        dec row
        bne puff
        rts
particle dta 81,120,41,160,40,121,80,161
         dta 0,120,41,81,1,160,80,40
         dta 0,41,81,120,40,1,80,160
keepdirt dta $f3,$c3,$3f,$30,$fc,$0f,$33,$3c
         dta $f3,$3f,$cc,$0f,$fc,$f0,$c3,$33
         dta $f0,$33,$0f,$cc,$f3,$00,$30,$03
dustcolor dta $08,$28,$80,$8a,$02,$a0,$88,$82
          dta $0c,$c0,$33,$f0,$03,$0f,$3c,$cc
         dta $0f,$cc,$f0,$33,$0c,$ff,$cf,$fc
; Each 16-section leg has eight clear sections, five solid hazards
; and three shallow pools. Course offsets vary the starting position.
        .ifdef xe
; XE reads all 64 events from its own course table.
        .else
events dta 0,88,0,2,0,76,0,88,2,0,0,76,0,2,88,0
        .endif

; Mirrored droplets rise from the front wheels and fall away.
waterfan lda #0
        sta dst
        ldx splash
        lda arc,x
        clc
        adc sprayx
        tay
        lda (dst),y
        ora #$0c
        sta (dst),y
        tya
        clc
        adc #7
        tay
        lda (dst),y
        ora #$30
        sta (dst),y
        tya
        clc
        adc #39
        tay
        lda (dst),y
        ora #$0f
        sta (dst),y
        tya
        sec
        sbc #5
        tay
        lda (dst),y
        ora #$f0
        sta (dst),y
        rts
arc     dta 0,160,120,120,80,40,40,0,0,40,40,80,120,120,160
