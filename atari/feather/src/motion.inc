 ; Advance one blade using the cartridge's Q12 path phase.
 ; Actor layout: kind,x,y,motion,rate,path/count. Live layout: x,y,phase,part,delay.
.export _advance_saw
.import _defs,_live,_points
.segment "ZEROPAGE"
actorptr = _actor_cursor
liveptr = _live_cursor
pathptr: .res 2
fraction: .res 2
delta: .res 3
product: .res 3
phase: .res 2
.segment "BSS"
axis: .res 1
node: .res 1
.segment "CODE"
.export _tick_blades
.import _actor_count,_die
.segment "BSS"
remaining: .res 1
reach_index: .res 1
.segment "CODE"
_tick_blades:
    lda _defs
    sta actorptr
    lda _defs+1
    sta actorptr+1
    lda #<_live
    sta liveptr
    lda #>_live
    sta liveptr+1
    lda _actor_count
    sta remaining
blade_loop:
    lda remaining
    bne :+
    jmp blades_done
:
    ldy #0
    lda (actorptr),y
    cmp #3
    bcc :+
    jmp blades_done
:
    ldy #14
    lda (actorptr),y
    beq own_path
    sec
    sbc #1
    asl
    asl
    asl
    tax
    ldy #2
copy_leader:
    lda _live+2,x
    sta (liveptr),y
    inx
    iny
    cpy #7
    bne copy_leader
    beq test_moving
own_path:
    jsr _advance_saw
test_moving:
    ldy #0
    lda _x
    sec
    sbc (liveptr),y
    sta delta
    iny
    lda _x+1
    sbc (liveptr),y
    tax
    lda delta
    clc
    adc #8
    tay
    txa
    adc #0
    bne next_blade
    cpy #17
    bcs next_blade
    lda distance,y
    sta ink
    ldy #2
    lda _y
    sec
    sbc (liveptr),y
    sta delta
    iny
    lda _y+1
    sbc (liveptr),y
    tax
    bmi contour
    ldy #13
    lda (actorptr),y
    beq contour
    lda ink
    cmp #8
    bcs contour
    txa
    ora delta
    bne blade_hit
contour:
    lda delta
    clc
    adc #6
    tay
    txa
    adc #0
    bne next_blade
    cpy #19
    bcs next_blade
    sty reach_index
    ldy #0
    ldx reach_index
    lda (actorptr),y
    cmp #1
    bne :+
    txa
    clc
    adc #19
    tax
:   lda ink
    cmp reach,x
    bcs next_blade
blade_hit:
    jsr _die
next_blade:
    clc
    lda actorptr
    adc #15
    sta actorptr
    bcc :+
    inc actorptr+1
:   clc
    lda liveptr
    adc #8
    sta liveptr
    bcc :+
    inc liveptr+1
:   dec remaining
    jmp blade_loop
blades_done:
    lda remaining
    ldx #0
    rts
_advance_saw:
    ldy #6
    lda (actorptr),y
    ldy #4
    clc
    adc (liveptr),y
    sta phase
    sta (liveptr),y
    ldy #7
    lda (actorptr),y
    ldy #5
    adc (liveptr),y
    sta node
    and #15
    sta phase+1
    sta (liveptr),y
    lda (actorptr),y
    cmp #2
    bne line_path
    jmp orbit
line_path:
    ldy #6
    lda (liveptr),y
    ldx node
    cpx #16
    bcc have_part
    clc
    adc #1
    ldy #10
    cmp (actorptr),y
    bcc :+
    lda #0
:   ldy #6
    sta (liveptr),y
have_part:
    ldy #8
    clc
    adc (actorptr),y
    ; Point indices may cross the 256-byte boundary.
    sta pathptr
    lda #0
    sta pathptr+1
    asl pathptr
    rol pathptr+1
    asl pathptr
    rol pathptr+1
    lda pathptr
    clc
    adc #<_points
    sta pathptr
    lda pathptr+1
    adc #>_points
    sta pathptr+1
    lda #0
    sta axis
coordinate:
    lda axis
    ora #5
    tay
    lda (pathptr),y
    tax
    dey
    lda (pathptr),y
    ldy axis
    sec
    sbc (pathptr),y
    sta delta
    iny
    txa
    sbc (pathptr),y
    sta delta+1
    ora delta
    beq zero_offset
    jsr interpolate
    jmp add_start
zero_offset:
    lda #0
    sta product
    sta product+1
add_start:
    ldy axis
    lda product
    clc
    adc (pathptr),y
    sta (liveptr),y
    iny
    lda product+1
    adc (pathptr),y
    sta (liveptr),y
    lda axis
    bne done_axis
    lda #2
    sta axis
    jmp coordinate
done_axis: rts

; Signed delta * unsigned phase, with the same arithmetic floor as the C engine.
interpolate:
    ldx #0
    lda delta+1
    bpl :+
    dex
:   stx delta+2
    lda phase
    sta fraction
    lda phase+1
    sta fraction+1
    lda #0
    sta product
    sta product+1
    sta product+2
    ldx #12
mul_bit:
    lsr fraction+1
    ror fraction
    bcc no_add
    clc
    lda product
    adc delta
    sta product
    lda product+1
    adc delta+1
    sta product+1
    lda product+2
    adc delta+2
    sta product+2
no_add:
    asl delta
    rol delta+1
    rol delta+2
    dex
    bne mul_bit
    ; Arithmetic shift by 12, including the sign of a negative displacement.
    lda product+2
    asl
    asl
    asl
    asl
    sta product
    lda product+1
    lsr
    lsr
    lsr
    lsr
    ora product
    sta product
    lda product+2
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    cmp #$80
    ror
    sta product+1
    rts
orbit:
    ; Displacement table values are (sine[phase] * radius) >> 7.
    lda phase+1
    asl
    asl
    asl
    asl
    sta axis
    lda phase
    lsr
    lsr
    lsr
    lsr
    ora axis
    sta axis
    ldy axis
    jsr orbit_offset
    ldy #1
    lda (actorptr),y
    sec
    sbc delta
    pha
    iny
    lda (actorptr),y
    sbc delta+1
    ldy #1
    sta (liveptr),y
    pla
    dey
    sta (liveptr),y
    lda axis
    clc
    adc #64
    tay
    jsr orbit_offset
    ldy #3
    lda (actorptr),y
    clc
    adc delta
    pha
    iny
    lda (actorptr),y
    adc delta+1
    ldy #3
    sta (liveptr),y
    pla
    dey
    sta (liveptr),y
    rts
orbit_offset:
    lda _sine,y
    sta delta
    sta product
    cmp #$80
    lda #0
    bcc :+
    lda #255
:   sta delta+1
    sta product+1
    ldy #8
    lda (actorptr),y
    cmp #16
    beq sixteenth
    ldx #2
    cmp #10
    beq scale
    inx
scale:
    asl delta
    rol delta+1
    dex
    bne scale
    clc
    lda delta
    adc product
    sta delta
    lda delta+1
    adc product+1
    sta delta+1
    ldx #6
    bne divide
sixteenth:
    ldx #3
divide:
    lda delta+1
    cmp #$80
    ror
    sta delta+1
    ror delta
    dex
    bne divide
    rts
