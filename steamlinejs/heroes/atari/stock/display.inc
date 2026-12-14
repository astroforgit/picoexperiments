; ANTIC D bitmap (160x64, double scan lines) and eight OS text rows.
; Each display list and its bitmap stay inside their ANTIC address windows.
src=$80
dst=$82
page=$84
width=$85
height=$86
slot=$87
glyph=$88
ink=$89
offset=$8a
ECHO_DELAY=4

.macro at
        lda #:2
        ldy #[:1+64]
        jsr position
.endm
.macro say
        at :1 :2
        mwa #:3 text_src
        jsr print
.endm
.macro numx
        at :1 :2
        lda :3,x
        jsr small
.endm
.macro pointer
        mva :1,x text_src
        mva :2,x text_src+1
.endm
.proc print
        ldy #0
?next   lda (text_src),y
        beq ?done
        sec
        sbc #32
        beq ?space
        sta (dst),y
?space  iny
        bne ?next
?done   rts
.endp
small   sta number_value
        mva #0 number_value+1
number  jsr format_number
        mwa #number_text text_src
        jmp print

.proc wait_frame
        lda RTCLOK+2
?wait   cmp RTCLOK+2
        beq ?wait
        jmp sfx.tick
.endp

; Copy ten pages.
.proc background
        sta src
        stx src+1
        mva #0 dst
        mva page dst+1
        ldx #10
        ldy #0
?copy   lda (src),y
        sta (dst),y
        iny
        bne ?copy
        inc src+1
        inc dst+1
        dex
        bne ?copy
        rts
.endp
.proc position
        clc
        adc rowlo,y
        sta dst
        lda rowhi,y
        adc page
        sta dst+1
        rts
.endp
rowlo   :84 dta <[#*40]
rowhi   :84 dta >[#*40]

.proc sprite
        sta width
        stx height
?row    ldy #0
?loop   lda (src),y
        sta (dst),y
        iny
        cpy width
        bne ?loop
        clc
        lda src
        adc width
        sta src
        bcc ?ok
        inc src+1
?ok     jsr advance
        dec height
        bne ?row
        rts
.endp
advance clc
        lda dst
        adc #40
        sta dst
        bcc advanced
        inc dst+1
advanced rts

; Frame around a plot or tactical hex.
left_edge dta 0
right_edge dta 0
shade   dta $aa
.proc border
        sta width
        stx height
        lda shade
        and #$c0
        sta left_edge
        lda shade
        and #3
        sta right_edge
        jsr line
?side   jsr advance
        ldy #0
        lda (dst),y
        and #$3f
        ora left_edge
        sta (dst),y
        ldy width
        lda (dst),y
        and #$fc
        ora right_edge
        sta (dst),y
        dec height
        bne ?side
        jsr advance
line    ldy width
        lda shade
?next   sta (dst),y
        dey
        bpl ?next
        rts
.endp

; High-bit characters select inverse video in the XL/XE ROM font.
.proc highlight
        ldy #39
?ink    lda (dst),y
        ora #$80
        sta (dst),y
        dey
        bpl ?ink
        rts
.endp

.proc render
        mva #0 dirty
        lda intro
        jne opening.show
        lda page
        eor #$12
        sta page
        mva #0 icons
        at 0 0
        ldy #0
        lda #0
?clear  sta (dst),y
        iny
        bne ?clear
        inc dst+1
        ldy #63
?tail   sta (dst),y
        dey
        bpl ?tail
        lda screen_mode
        beq ?town
        cmp #1
        beq ?map
        cmp #2
        beq ?fight
        jsr ending
        jmp ?show
?town   jsr town
        jmp ?show
?map    jsr world
        jmp ?show
?fight  jsr fight
?show   mva #34 SDMCTL
        jsr layout
        at 0 0
        jsr highlight
        mva ink COLOR2
        lda page
        cmp #$a2
        beq ?a
        mwa #list_b SDLSTL
        jmp wait_frame
?a      mwa #list_a SDLSTL
        jmp wait_frame
.endp
