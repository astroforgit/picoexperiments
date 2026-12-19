; Runs inside bank zero. Map the onscreen road and the projected
; contact patch through opposite directions of the same height profile.
enhancedtick
        lda dist+1
        ldx course
        clc
        adc offsets,x
        tax
        lda waves,x
        cmp grade
        beq samegrade
        sta grade
        tax
        lda profilelo,x
        sta p0
        lda profilehi,x
        sta p0+1
        ldy #105
patchy  lda (p0),y
        sta bottoms-42,y
        dey
        cpy #41
        bne patchy
        lda #$ff
        sta oldcurve
samegrade
        ldx bend
        cpx oldcurve
        beq scenerydone
        stx oldcurve
        lda bendlo,x
        clc
        adc #<bendsxe
        sta src
        lda bendhi,x
        adc #>bendsxe
        sta src+1
        ldx grade
        lda profilelo,x
        sta p0
        lda profilehi,x
        sta p0+1
        ldx #41
profileline txa
        tay
        lda (p0),y
        tay
        clc
        adc #$96
        sta hillrows,x
        lda (src),y
        sta curve,x
        dex
        bpl profileline
scenerydone
        jsr steeringpose
        jsr condition
        rts
profilelo dta <(profiles+0),<(profiles+106),<(profiles+212),<(profiles+318),<(profiles+424),<(profiles+530),<(profiles+636),<(profiles+742),<(profiles+848),<(profiles+954),<(profiles+1060),<(profiles+1166),<(profiles+1272)
profilehi dta >(profiles+0),>(profiles+106),>(profiles+212),>(profiles+318),>(profiles+424),>(profiles+530),>(profiles+636),>(profiles+742),>(profiles+848),>(profiles+954),>(profiles+1060),>(profiles+1166),>(profiles+1272)
; Five steering positions, easing one step per frame. Stroke advances
; with wheel travel. Pitch never shakes the complete vehicle sprite.
steeringpose
        ldx #2
        lda speed
        beq aimpose
        lda PORTA
        and #12
        cmp #8
        bne rightpose
        ldx #0
        beq aimpose
rightpose cmp #4
        bne aimpose
        ldx #4
aimpose cpx yaw
        beq wheel
        bcc yawleft
        inc yaw
        bne wheel
yawleft dec yaw
wheel   lda truck
        and #1
        beq posecab
        lda #5
posecab     clc
        adc yaw
        asl
        asl
        asl
        sta frameid
        lda dist+1
        and #1
        eor rough
        ldx flight
        beq turnwheels
        lda #0
turnwheels asl
        asl
        ora frameid
        sta frameid
        rts
finalpose lda frameid
        and #$fc
        sta frameid
        lda truckx
        clc
        adc #10
        lsr
        and #3
        ora frameid
        sta frameid
        tax
        lda poselo,x
        sta artread
        lda posehi,x
        sta artread+1
        rts
poselo ins 'build/poseslo'
posehi ins 'build/poseshi'

; Only sustained damage above 4/9 changes the controls. Temperature
; builds under load and falls while coasting, slowing or after a repair.
condition
        lda #3
        ldx damage+5
        cpx #5
        bcc shiftset
        lda #6
        cpx #7
        bcc shiftset
        ldy speed
        cpy #54
        bcs gearbrake
        ldy gear
        cpy #3
        bne shiftset
        ldy #2
        sty gear
        bne shiftset
gearbrake dec speed
shiftset sta shiftlen
        lda #5
        ldx damage+1
        cpx #5
        bcc grip
        lda #4
        cpx #7
        bcc grip
        lda #3
grip    sta steerpower
        lda damage+2
        cmp #5
        bcc cooling
        lda speed
        cmp #46
        bcc cooling
        lda TRIG0
        bne cooling
        lda temperature
        cmp #100
        bcs oiltest
        inc temperature
        bne oiltest
cooling lda temperature
        beq oiltest
        dec temperature
oiltest lda damage+4
        cmp #5
        bcc cooltest
        lda speed
        clc
        adc #5
        cmp vmax
        bcs drag
cooltest lda temperature
        cmp #75
        bcc lampsout
        lda speed
        cmp #48
        bcc lampsout
drag    dec speed
lampsout lda #$0e
        ldx damage+3
        cpx #5
        bcc setlight
        ldx skyphase
        cpx #3
        bcc setlight
        lda tick
        and #$32
        cmp #$12
        beq dimlight
        lda #$0e
        bne setlight
dimlight lda #$08
setlight sta pf2+1
        rts

; Low engine note with a softer second voice and a model-specific
; interval. Channel 3 carries the original spray and impact sounds.
xeengine jsr automatic
        ldx rpm
        lda pitch,x
        sta AUDF1
        lsr
        ldx truck
        clc
        adc exhaust,x
        sta $d202
        lda #$a1
        ldy #$c1
        ldx shifttime
        bne lowrpm
        ldx TRIG0
        bne lowrpm
        ldx speed
        cpx vmax
        bcs lowrpm
        lda #$a3
        ldy #$c2
lowrpm  sta AUDC1
        sty $d203
        lda #0
        sta $d207
        lda flight
        beq contactnoise
        cmp #1
        bne endnoise
        lda #4
        sta thud
endnoise rts
contactnoise lda thud
        beq gearsound
        dec thud
        lda #155
        ldx #$85
        bne voice
gearsound lda shifttime
        beq rubbersound
        lda #60
        ldx #$82
        bne voice
rubbersound lda speed
        cmp #32
        bcc endnoise
        lda PORTA
        and #1
        beq squeal
        lda slide
        bne squeal
        lda mire
        beq endnoise
        lda #110
        ldx #$83
        bne voice
squeal  lda tick
        and #7
        ora #26
        ldx #$a2
voice   sta $d206
        stx $d207
        rts
exhaust dta 4,8,1,6
