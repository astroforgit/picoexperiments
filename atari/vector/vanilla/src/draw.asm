; Drawing into the picture 'buffer' (4 colours: 1 tunnel, 2 neon edge, 3 glass).  Everything is ORed, so the order does not matter.
; The low byte of p, pt and pb is the picture (0, 32); their high byte is the row.

; line xa,ya - xb,yb in colour 1 or 2; both ends inside of the picture
.macro m_line
        lda yb
        cmp ya
        bcs down
        ldx ya                  ; always downwards
        sta ya
        stx yb
        lda xa
        ldx xb
        sta xb
        stx xa
        lda yb
        sec
down    sbc ya
        sta t1
        ldy #0
        lda xb
        sbc xa
        bcs right
        eor #$ff
        adc #1
        ldy #4                  ; to the left
right   sta t0
        cmp t1
        bcc steep
        sta cnt                 ; along x
        ldx t0
        lda t1
        beq flat
        cpx t1
        beq dia
        setmul
        tya
        ora #8
        sta t2
        jmp slope_
steep   ldx t1                  ; along y
        stx cnt
        setmul
        sty t2
slope_  ldy rcp_l,x             ; short side / long side
        mulhi
        sta t3
        ldy rcp_h,x
        sec
        lda (ma),y
        sbc (mc),y
        clc
        adc t3
go      sta slo
        inc cnt
        lda ya
        clc
        adc #$40
        sta p+1
        lda xa
        and #3
        ora t2
        tax
        lda lv:1_l,x
        sta jv
        lda lv:1_h,x
        sta jv+1
        ldx xa
        ldy COL,x
        ldx #128
        clc
        jmp (jv)
flat    tya
        ora #8
        sta t2
        lda #0
        beq go
dia     tya
        ora #8
        sta t2
        lda #255
        bne go
.endm
.proc line1
        m_line 1
.endp
.proc line2
        m_line 2
.endp
        icl 'gen/lines.asm'

; circle around cenx,ceny with radius A, colour 1 or 2; nothing if it does not fit
.macro m_circle
        cmp #2
        bcc no
        cmp #RMAX+1
        bcs no
        tax
        sta t0
        clc
        adc ceny
        cmp #96
        bcs no
        lda ceny
        sbc t0                  ; (C = 0: one less, so 0 does not pass)
        bcc no
        lda cenx
        clc
        adc t0
        bmi no
        lda cenx
        sec
        sbc t0
        bcc no
        ldy ci:1_b,x
        sta BANKSW,y
        lda ci:1_l,x
        sta jv
        lda ci:1_h,x
        sta jv+1
        lda ceny
        clc
        adc #$40
        sta pt+1
        sta pb+1
        ldx cenx
        jsr go
        ldy levnow              ; the course again
        sta BANKSW,y
no      rts
go      jmp (jv)
.endm
.proc circle1
        m_circle 1
.endp
.proc circle2
        m_circle 2
.endp
.proc circle3                   ; colour 1 where nothing else is yet
        m_circle 3
.endp

; glass from xl to xe (both belong to it) in row p
.proc span
        ldx xe
        ldy COL,x
        sty ye
        ldx xl
        ldy COL,x
        cpy ye
        beq one
        lda masl,x
        ora (p),y
        sta (p),y
        iny
        cpy ye
        beq last
        lda #$ff
s1      sta (p),y
        iny
        cpy ye
        bne s1
last    ldx xe
        lda masr,x
        ora (p),y
        sta (p),y
        rts
one     lda masl,x
        ldx xe
        and masr,x
        ora (p),y
        sta (p),y
        rts
.endp
; the same: empty
.proc hole_
        ldx xe
        ldy COL,x
        sty ye
        ldx xl
        ldy COL,x
        cpy ye
        beq one
        lda masl,x
        eor #$ff
        and (p),y
        sta (p),y
        iny
        cpy ye
        beq last
        lda #0
s1      sta (p),y
        iny
        cpy ye
        bne s1
last    ldx xe
        lda masr,x
        eor #$ff
        and (p),y
        sta (p),y
        rts
one     lda masl,x
        ldx xe
        and masr,x
        eor #$ff
        and (p),y
        sta (p),y
        rts
.endp
masl    :32 dta $ff,$3f,$0f,$03
masr    :32 dta $c0,$f0,$fc,$ff

; rock number A (size * 2 + turn) around xr,yr
.proc rock
        sta t3
        lsr @
        tax
        lda ro_n,x
        sta cnt                 ; rows
        lsr @
        sta t0
        lda yr
        sec
        sbc t0
        bcc no
        tay
        clc
        adc cnt
        cmp #96
        bcs no
        tya
        adc #$40
        sta p+1
        lda xr
        sec
        sbc t0
        bcc no
        sta t1
        adc cnt                 ; (C = 1)
        bmi no
        lda t3                  ; look: number * 4 + shift
        asl @
        asl @
        sta t3
        lda t1
        and #3
        ora t3
        tax
        ldy t1
        lda COL,y
        sta t1                  ; first byte
        clc
        adc ro_w,x
        sta ye
        lda ro_w,x
        sta t2
        lda ro_l,x              ; both are read with the same Y
        sec
        sbc t1
        sta sp
        lda ro_h,x
        sbc #0
        sta sp+1
        bit BANKSW+ROCK_BANK
r1      ldy t1
r2      lda (sp),y
        ora (p),y
        sta (p),y
        iny
        cpy ye
        bne r2
        inc p+1
        clc
        lda sp
        adc t2
        sta sp
        bcc r3
        inc sp+1
r3      dec cnt
        bne r1
        ldy levnow              ; the course again
        sta BANKSW,y
no      rts
.endp

; the picture 'buffer' empty; the low bytes for the drawing
.proc clear
        ldx buffer
        lda low,x
        sta p
        sta pt
        sta pb
        ldy banks,x
        sta BANKSW,y
        jsr $a000
        ldy levnow              ; the course again
        sta BANKSW,y
        rts
low     dta 0,32,64
banks   dta CLEAR_BANK,CLEAR_BANK+1,CLEAR_BANK2
.endp
