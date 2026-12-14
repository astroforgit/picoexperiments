; Y = unit kind, A = frame. One page per fighter in RAM under XL OS ROM.
; X and dst survive. Only the 40-byte transfer needs the ROM disabled.
.proc costume
        sty kind
        tay
        mva offsets,y read+1
        lda kind
        clc
        adc #$d8
        cmp #$e0
        bcc ?address
        adc #3                  ; carry set: skip the four font pages
?address sta read+2
        ; Avoid masking the VBI at scanline 248. At least 16 scanlines
        ; remain if we enter on the visible part of the display.
?time   lda $d40b
        cmp #116
        bcc ?ready
        cmp #125
        bcc ?time
?ready  php
        sei
        mva #0 $d40e
        lda PORTB
        pha
        and #$fe
        sta PORTB
        ldy #39
read    lda $d800,y
        sta buffer,y
        dey
        bpl read
        pla
        sta PORTB
        mva #$40 $d40e
        plp
        mwa #buffer src
        rts
offsets dta 0,40,80,120,160,200
kind    dta 0
buffer  :48 dta 0
.endp
