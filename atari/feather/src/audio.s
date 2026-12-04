; FX-only POKEY voice. The VBI also flips the display buffers.
.export _audio_init,_effect,_input_head,_input_tail,_inputs
.import flip
.segment "ZEROPAGE"
note: .res 2
.segment "BSS"
_effect: .res 1
fxid: .res 1
fxstep: .res 1
fxtick: .res 1
tvclock: .res 1
tvhz: .res 1
tone: .res 1
pace: .res 1
_input_head: .res 1
_input_tail: .res 1
.ifndef VBXE
.segment "TITLEBUF"
.endif
_inputs: .res 64
.segment "RODATA"
notes=$a000
freq: .incbin "build/pitch.bin"
lo:
.repeat 64,I
.byte <(notes+68*I)
.endrepeat
hi:
.repeat 64,I
.byte >(notes+68*I)
.endrepeat
distort: .byte $a0,$a0,$a0,$a0,$c0,$a0,$80,$c0
.segment "CODE"
_audio_init:
    lda #0
    sta $d208
    sta $d201
    sta $d203
    sta $d205
    sta $d207
    lda #3
    sta $d20f
    lda #255
    sta fxid
    sta _effect
    ldx #50
    lda $d014
    and #14
    beq :+
    ldx #60
:   stx tvhz
    lda #7
    ldx #>vbi
    ldy #<vbi
    jmp $e45c
vbi:
    jsr flip
    ; Sample at simulation time, even while the renderer is busy.
    lda pace
    clc
    adc #30
    cmp tvhz
    bcc save_pace
    sbc tvhz
    sta pace
    lda _input_head
    sec
    sbc _input_tail
    cmp #64
    bcs sound_tick
    lda _input_head
    and #63
    tax
    lda $278
    eor #15
    and #15
    ldy $284
    bne :+
    ora #16
:   sta _inputs,x
    inc _input_head
    jmp sound_tick
save_pace:
    sta pace
sound_tick:
    ldx _effect
    cpx #255
    beq ongoing
    stx fxid
    lda #255
    sta _effect
    lda #0
    sta fxstep
    sta fxtick
    sta tvclock
ongoing:
    ldx fxid
    cpx #255
    beq done
    lda lo,x
    sta note
    lda hi,x
    sta note+1
    lda fxstep
    asl
    tay
    lda (note),y
    pha
    and #63
    tax
    lda freq,x
    sta $d206
    pla
    asl
    rol
    rol
    and #3
    sta tone
    iny
    lda (note),y
    lsr
    pha
    lda #0
    rol
    asl
    asl
    ora tone
    tax
    pla
    and #7
    ora distort,x
    sta $d207
    lda tvclock
    clc
    adc #128
clockloop:
    cmp tvhz
    bcc remainder
    sbc tvhz
    pha
    inc fxtick
    ldy #65
    lda fxtick
    cmp (note),y
    bcc next
    lda #0
    sta fxtick
    inc fxstep
    lda fxstep
    cmp #32
    bne next
    lda #255
    sta fxid
    lda #0
    sta $d207
next:
    pla
    jmp clockloop
remainder:
    sta tvclock
done: jmp $e462
