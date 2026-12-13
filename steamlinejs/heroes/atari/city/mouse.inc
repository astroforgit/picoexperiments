; Port 1 quadrature mouse. The existing selection is the cursor.
; Decode both axes independently, including simultaneous transitions.
.local mouse
mode    dta 0                   ; joystick, Amiga, ST, Amiga fast, ST fast
speed   dta 8
delay   dta 0
last    dta 0
dx      dta 0
dy      dta 0
tick    dta 0
phase   dta 0
m_down  dta 0
PADDL0 = $0270

; M is a direct shortcut even if an idle mouse looks like a held stick.
.proc shortcut
        pha
        lda release_ui.menu_key
        cmp #$25
        beq held
        mva #0 m_down
        pla
        rts
held    pla
        lda m_down
        bne ignore
        inc m_down
        lda release_ui.page
        bne ignore
        mva #5 release_ui.choice
        jsr cycle
        lda #5
        rts
ignore  lda #0
        rts
.endp

.proc cycle
        inc mode
        lda mode
        cmp #5
        bcc valid
        mva #0 mode
valid   ldx #8
        cmp #3
        bcc normal
        ldx #4
normal  stx speed
        and #1
        beq st
        lda #16
st      sta sample.map+1
        lda PORTA
        and #15
        sta last
        lda #0
        sta dx
        sta dy
        sta delay
        rts
.endp

; During the frame wait poll much faster than the 50/60 Hz input loop.
; Preserve X and Y, including callers waiting for a button release.
.proc wait
        txa
        pha
        tya
        pha
        lda RTCLOK+2
        sta tick
again   jsr sample
        lda tick
        cmp RTCLOK+2
        beq again
        pla
        tay
        pla
        tax
        jmp sfx.tick
.endp

.proc sample
        lda PORTA
        and #15
        cmp last
        beq done
        tax
        ldy last
        stx last
map     ora #0
        tax
        tya
        ora map+1
        tay
        ; Table entries pack Y phase into bits 3:2, X into bits 1:0.
        lda phases,x
        sta phase
        lda phases,y
        asl
        asl
        and #12
        sta prev_x+1
        lda phases,y
        and #12
        sta prev_y+1
        lda phase
        and #3
prev_x  ora #0
        tax
        lda steps,x
        clc
        adc dx
        jsr clamp
        sta dx
        lda phase
        lsr
        lsr
prev_y  ora #0
        tax
        lda steps,x
        clc
        adc dy
        jsr clamp
        sta dy
done    rts
clamp   cmp #33
        bcc done
        cmp #224
        bcs done
        bmi neg
        lda #32
        rts
neg     lda #224
        rts
.endp
; Inverse Gray codes for ST (X pins 2,1 and Y 4,3) and Amiga (2,4 and 1,3).
phases  dta 0,3,1,2,12,15,13,14,4,7,5,6,8,11,9,10
        dta 0,4,1,5,12,8,13,9,3,7,2,6,15,11,14,10
; Missing both edges gives no reliable direction, so ignore that jump.
steps   dta 0,1,0,255,255,0,1,0,0,255,0,1,1,0,255,0

; A short neutral interval releases menu latches between steps. Consume
; movement on the dominant axis only, so a diagonal cannot queue two turns.
.proc stick
        lda mode
        beq joy
        lda delay
        beq ready
        dec delay
        bpl idle
ready   lda dx
        jsr magnitude
        tay
        lda dy
        jsr magnitude
        sty abs_x+1
abs_x   cmp #0
        bcc horizontal
        cmp speed
        bcc idle
        ldx #13
        lda dy
        bpl send
        inx
        bne send
horizontal
        cpy speed
        bcc idle
        ldx #7
        lda dx
        bpl send
        ldx #11
send    mva #0 dx
        sta dy
        mva #2 delay
        txa
        rts
idle    lda #15
        rts
joy     lda PORTA
        rts
magnitude
        bpl positive
        eor #255
        clc
        adc #1
positive rts
.endp

; Button 1 is the normal trigger. Button 2 pulls POT0 low.
.proc console
        lda mode
        beq normal
        lda PADDL0
        cmp #16
        bcc back
normal  lda CONSOL
        rts
back    lda #0
        rts
.endp
.proc menu
        jsr stick
        ldx mode
        beq done
        cmp #11
        bne right
        lda #14
right   cmp #7
        bne done
        lda #13
done    rts
.endp

.proc label
        ldy mode
        mva names_lo,y text_src
        mva names_hi,y text_src+1
        rts
.endp
names_lo dta <joy,<amiga,<st,<amiga_fast,<st_fast
names_hi dta >joy,>amiga,>st,>amiga_fast,>st_fast
joy     dta c'M: JOYSTICK',0
amiga   dta c'M: AMIGA',0
st      dta c'M: ATARI ST',0
amiga_fast dta c'M: AMIGA FAST',0
st_fast dta c'M: ATARI ST FAST',0
.endl
