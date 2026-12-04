.include "build/pages.inc"
.segment "CODE"
start:
    lda #0
    sta $022f
    sta $d400
    ldx #0
copy_font:
.repeat 4,I
    lda $e000+I*256,x
    sta $2400+I*256,x
.endrepeat
    inx
    bne copy_font
    ldx #glyph_end-glyph_data-1
copy_accents:
    lda glyph_data,x
    sta $2600,x
    dex
    bpl copy_accents
    lda #$24
    sta $02f4
    lda #$28
    sta $02c4
    lda #$1e
    sta $02c5
    lda #$94
    sta $02c6
    lda #0
    sta $02c8
    sta page
    jsr display
    lda #$21
    sta $022f
    ; One turn per press. The reader chooses how long to linger.
release:
    jsr input
    bne release
wait:
    jsr input
    beq wait
    cmp #1
    beq forward
    lda page
    beq release
    dec page
    jmp changed
forward:
    inc page
    lda page
    cmp #page_count
    bcc changed
    lda #0
    sta page
changed:
    jsr display
    jmp release
input:
    lda #0
    sta $4d
    lda $0284
    beq next
    lda $0278
    and #8
    beq next
    lda $0278
    and #4
    beq back
    lda #0
    rts
next: lda #1
    rts
back: lda #2
    rts
display:
    lda $14
sync: cmp $14
    beq sync
    lda page
    lsr
    tax
    lda #0
    ror
    sta $0230
    txa
    clc
    adc #$28
    sta $0231
    rts
page: .byte 0
glyph_data: .incbin "build/glyphs.bin"
glyph_end:
