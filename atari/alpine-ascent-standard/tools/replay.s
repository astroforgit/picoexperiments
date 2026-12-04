 ; Test harness: replay sampled control masks once per game tick. Reading the
; real ports first preserves the driver's normal timing. Inject after the
; sample so an intervening OS VBI cannot overwrite a scripted joystick.
.include "../build/replay-input.inc"
.segment "CODE"
poll:
    lda stopped
    bne apply
    lda remaining
    bne apply
    ldx #0
read_pair:
read:
    lda stream
    sta remaining,x
    inc read+1
    bne :+
    inc read+2
:   inx
    cpx #2
    bne read_pair
    lda remaining
    bne apply
    ; Keep feeding neutral input after the final tick.
    lda #1
    sta stopped
    lda #0
    sta mask
apply:
    dec remaining
    jsr read_input
    lda mask
    sta buttons
    rts
stopped: .byte 0
remaining: .byte 0
mask: .byte 0
stream:
    .byte 1,0,1,16
.incbin "tools/summit.rle"
    .byte 0,0
