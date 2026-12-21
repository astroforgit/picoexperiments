course  dta 0
buttons dta 7
state   dta 0
speed   dta 0
truckx  dta 128
bend    dta 16
tick    dta 0
clock   dta 0
secs    dta 0
mins    dta 0
dist    dta 0,0,0
lead    dta 0,0
place   dta 17
hurt    dta 0
rough   dta 0
fraction dta 0
steerfrac dta 0
stepdist dta 0
fine    dta 0
passed  dta 0
depth   dta 0
kind    dta 0
lane    dta 0
objx    dta 0
locked  dta 0
prev    dta 0
digitv  dta 0
drive   inc tick
        inc clock
        lda clock
        cmp #50
        bcc controls
        lda #0
        sta clock
        inc secs
        lda secs
        cmp #60
        bcc controls
        lda #0
        sta secs
        inc mins
controls
; Acceleration and rolling resistance retain their 25 Hz rates.
        lda tick
        and #1
        beq steer
        lda PORTA
        and #3
        cmp #3
        bne brake
        lda TRIG0
        bne coast
        lda following
        jne followgas
throttle lda shifttime
        bne steer
        lda speed
        cmp vmax
        bcs steer
        .ifdef xe
        jsr pushgas
        jmp steer
        .else
        inc speed
        bne steer
        .endif
coast   lda tick
        and #2
        bne steer
        lda speed
        beq steer
        dec speed
        jmp steer
brake   lda speed
        sec
        sbc #4
        bcs slowed
        lda #0
slowed  sta speed
steer   lda speed
        jeq move
        ldx bend
        lda #0
        ldy speed
        cpy #24
        bcc nodrift
        clc
        adc drifts,x
nodrift ldx PORTA
        sta prev
        txa
        and #12
        cmp #8
        beq left
        cmp #4
        beq right
        lda prev
        jmp split
left    lda prev
        sec
        .ifdef xe
        sbc steerpower
        .else
        sbc #5
        .endif
        jmp split
right   lda prev
        clc
        .ifdef xe
        adc steerpower
        .else
        adc #5
        .endif
; Signed half-pixel steering, retaining the low bit across frames.
split   clc
        adc steerfrac
        cmp #128
        ror
        tax
        lda #0
        rol
        sta steerfrac
        txa
        clc
        adc truckx
clamp   cmp #12
        bcs high
        lda #12
high    cmp #245
        bcc save_x
        lda #244
save_x  sta truckx
        lda #0
        sta rough
        lda truckx
        cmp #32
        bcc dirt
        cmp #225
        bcc move
dirt    inc rough
        lda tick
        and #1
        beq move
        lda speed
        cmp dirtmax
        bcc move
        dec speed
        dec speed
        dec speed
move    lda speed
        clc
        adc fraction
        lsr
        sta stepdist
        lda #0
        rol
        sta fraction
        lda dist
        clc
        adc stepdist
        sta dist
        bcc same
        inc dist+1
        bne section
        inc dist+2
        lda dist+2
        cmp #4
        bcc section
        inc state
        inc locked
        lda #0
        sta hurt
        sta AUDC1
        sta $d203
        rts
section lda dist+1
        and #7
        bne same
        lda #0
        sta passed
same    lda dist+1
        clc
        ldx course
        clc
        adc offsets,x
        tax
        lda turns,x
        sta bend
; Signed gain over the field. Each 8192 units passes one rival.
        lda place
        cmp #1
        beq sound
        jmp relative
relgain bcs gain
losing  clc
        adc lead
        sta lead
        bcs sound
        lda lead+1
        beq floor0
        dec lead+1
        jmp sound
floor0  sta lead
        beq sound
gain    clc
        adc lead
        sta lead
        bcc sound
        inc lead+1
        lda lead+1
        cmp #32
        bcc sound
        lda #0
        sta lead+1
        dec place
sound   lda hurt
        beq quiet
        dec hurt
quiet   rts
offsets dta 0,53,117,185
