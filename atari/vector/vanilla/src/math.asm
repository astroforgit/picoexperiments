; Products, slopes, points on circles; from ../vbxe/src/engine.asm.

        .macro setmul           ; a of the next products
        sta ma
        sta mb
        eor #$ff
        sta mc
        sta md
        .endm
        .macro mulhi            ; high byte of a * Y
        sec
        lda (ma),y
        sbc (mc),y
        lda (mb),y
        sbc (md),y
        .endm

.proc squares                   ; the tables of all products
        lda #0
        sta t0                  ; i * i / 4
        sta t1
        sta t2                  ; i
        sta t3
        sta p0
        sta p1
        lda #>sq1l
        sta p0+1
        lda #>sq1h
        sta p1+1
        ldy #0
q1      lda t0
        sta (p0),y
        lda t1
        sta (p1),y
                                ; + (i + 1) / 2
        lda t3
        lsr @
        lda t2
        ror @                   ; i / 2, C = odd
        adc t0
        sta t0
        bcc q2
        inc t1
q2      inc t2
        bne q3
        inc t3
q3      iny
        bne q1
        inc p0+1
        inc p1+1
        lda p0+1
        cmp #>sq1h
        bne q1
        ldx #0
        ldy #255
q4      lda sq1l,y
        sta sq2l,x
        lda sq1h,y
        sta sq2h,x
        lda sq1l+1,x
        sta sq2l+256,x
        lda sq1h+1,x
        sta sq2h+256,x
        dey
        inx
        bne q4
        rts
.endp

; xr,yr = centre + rad (already in setmul) at angle ang
.proc polar
        lda ang+1
        sta t0
        lda ang
        asl @
        rol t0
        asl @
        rol t0
        ldy t0                  ; 1/1024 turns in the quarter
        lda costab,y
        sta t1
        lda sintab,y
        tay
        mulhi
        sta t0                  ; rad * sin
        ldy t1
        mulhi                   ; rad * cos
        bit ang+1
        bmi upper
        bvs q1
        clc                     ; 0-90: left and down
        adc ceny
        sta yr
        sec
        lda cenx
        sbc t0
        sta xr
        rts
q1      sta t1                  ; 90-180: left and up
        sec
        lda cenx
        sbc t1
        sta xr
        sec
        lda ceny
        sbc t0
        sta yr
        rts
upper   bvs q3
        sta t1                  ; 180-270: right and up
        clc
        lda cenx
        adc t0
        sta xr
        sec
        lda ceny
        sbc t1
        sta yr
        rts
q3      clc                     ; 270-360: right and down
        adc cenx
        sta xr
        clc
        lda ceny
        adc t0
        sta yr
        rts
.endp

; slk.slf = X / Y (X = width without sign, Y = height 1..255); sgn < 0: negative
.proc slope
        txa
        setmul
        tya
        tax
        ldy rcp_l,x
        mulhi
        sta slf
        ldy rcp_h,x
        sec
        lda (ma),y
        sbc (mc),y
        sta slk
        lda (mb),y
        sbc (md),y
        tax
        lda slk
        clc
        adc slf
        sta slf
        bcc s1
        inx
s1      stx slk
        rts
.endp

; A (signed) * Y / 256, signed
.proc smul
        cmp #$80
        bcs neg
        setmul
        mulhi
        rts
neg     eor #$ff
        adc #0                  ; (C = 1)
        setmul
        mulhi
        eor #$ff
        clc
        adc #1
        rts
.endp

; tk (16 bit) = tk * X (low), A (high) -> tk, low 16 bits
.proc mul16
        sta t1
        txa
        setmul
        ldy tk
        sec
        lda (ma),y
        sbc (mc),y
        sta t2
        lda (mb),y
        sbc (md),y
        sta t3
        ldy tk+1
        sec
        lda (ma),y
        sbc (mc),y
        clc
        adc t3
        sta t3
        lda t1
        setmul
        ldy tk
        sec
        lda (ma),y
        sbc (mc),y
        clc
        adc t3
        sta tk+1
        lda t2
        sta tk
        rts
.endp

; A (signed) * X (signed) / 128
.proc smul2
        cpx #$80
        bcc pos
        sta t0
        txa
        eor #$ff
        clc
        adc #1
        tax
        sec
        lda #0
        sbc t0
pos     sta t0
        txa
        asl @
        tay
        bcc ok
        ldy #255                ; (-128)
ok      lda t0
        jmp smul
.endp
