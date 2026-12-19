; Gear is zero based. Lower downshift thresholds keep the transmission
; from hunting when rolling over a shoulder or backing off the throttle.
gear    dta 0
rpm     dta 0
shifttime dta 0
splash  dta 0
upshift dta 18,34,54,255
downshift dta 0,14,28,46
revbase dta 0,4,10,18
revs    ins 'build/revs'
pitch   dta 244,233,222,212,201,190,179,168,157,146,136,127,118,110,102,94
automatic
        lda shifttime
        beq selectgear
        dec shifttime
selectgear ldx gear
        lda speed
checkup cmp upshift,x
        bcc checkdown
        inx
        bne checkup
checkdown cmp downshift,x
        bcs engaged
        dex
        jmp checkdown
engaged cpx gear
        beq revcount
        stx gear
        .ifdef xe
        ldy shiftlen
        .else
        ldy #3
        .endif
        sty shifttime
revcount clc
        adc revbase,x
        tay
        lda revs,y
        sta rpm
        txa
        clc
        adc #17
        sta status+5
        rts
; One short slip per pool. Losing an eighth of speed costs time, not parts.
wetroad lda #14
        sta splash
        lda speed
        lsr
        lsr
        lsr
        sta prev
        lda speed
        sec
        sbc prev
        sta speed
        rts
speedstep ins 'build/speedstep'
