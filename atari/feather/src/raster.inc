 ; Shared tile collision and clipped 8-pixel sprites.
.export _paint8,_solid
.exportzp _actor_cursor,_live_cursor
.import _camx,_camy,_picx,_picy,_imageheight,_worldw,_worldh,_rows
.import popax
.ifndef VBXE
.import _dirty,_dirty_n,_fullcopy
.endif
.segment "ZEROPAGE"
_actor_cursor: .res 2
_live_cursor: .res 2
probe: .res 2
probe_y: .res 2
.segment "CODE"
_solid:
    sta probe_y
    stx probe_y+1
    jsr popax
    sta probe
    stx probe+1
    cpx _worldw+1
    bcc valid_x
    bne blocked
    cmp _worldw
    bcs blocked
valid_x:
    ldx probe_y+1
    cpx _worldh+1
    bcc valid_y
    bne blocked
    lda probe_y
    cmp _worldh
    bcs blocked
valid_y:
    lda probe_y
    lsr
    lsr
    and #$fe
    cpx #0
    beq :+
    ora #64
:   tax
    lda _rows,x
    sta aux
    lda _rows+1,x
    sta aux+1
    lda probe
    lsr
    lsr
    lsr
    ldx probe+1
    beq :+
    ora #32
:   tay
    lda (aux),y
    tax
    lda _flags,x
    and #1
    beq clear_probe
    cpx #67
    beq floor_right
    cpx #68
    beq floor_left
    cpx #83
    beq ceil_right
    cpx #84
    beq ceil_left
blocked: lda #1
    ldx #0
    rts
floor_right:
    lda probe
    eor #7
    jmp floor_test
floor_left: lda probe
floor_test:
    and #7
    sta ink
    lda probe_y
    and #7
    cmp ink
    bcs blocked
clear_probe: lda #0
    tax
    rts
ceil_left:
    lda probe
    eor #7
    jmp ceil_test
ceil_right: lda probe
ceil_test:
    and #7
    sta ink
    lda probe_y
    and #7
    cmp ink
    beq blocked
    bcc blocked
    bcs clear_probe

_paint8:
    lda #8
    sta _sw
    lda _imageheight
    sta _sh
    lda #0
    sta _cropx
    sta _cropy
    lda _picx
    sec
    sbc _camx
    sta _sx
    lda _picx+1
    sbc _camx+1
    beq positive_x
    cmp #255
    bne invisible
    lda _sx
    cmp #249
    bcc invisible
    clc
    adc #8
    sta _sw
    lda #8
    sec
    sbc _sw
    sta _cropx
    lda #0
    sta _sx
    beq clip_y
invisible: rts
positive_x:
    lda _sx
    bmi invisible
    cmp #121
    bcc clip_y
    lda #128
    sec
    sbc _sx
    sta _sw
clip_y:
    lda _picy
    sec
    sbc _camy
    sta _sy
    lda _picy+1
    sbc _camy+1
    beq positive_y
    cmp #255
    bne invisible
    lda _sy
    beq invisible      ; exactly 256 pixels above the camera
    lda #0
    sec
    sbc _sy
    cmp _sh
    bcs invisible
    sta _cropy
    lda _sh
    sec
    sbc _cropy
    sta _sh
    lda #0
    sta _sy
    beq visible
positive_y:
    lda _sy
    bmi invisible
    clc
    adc _sh
    cmp #129
    bcc visible
    lda #128
    sec
    sbc _sy
    sta _sh
visible:
.ifndef VBXE
    jsr track_rect
.endif
    jmp _sprite
.ifndef VBXE
track_rect:
    lda _stamp
    bne paint_now
    ldx _dirty_n
    cpx #80
    bcc track
    ldx _back
    lda #1
    sta _fullcopy,x
    bne paint_now
track:
    inc _dirty_n
    ldy _back
track_page:
    lda #>_dirty
    sta aux+1
    txa
    asl
    asl
    bcc :+
    inc aux+1
:   clc
    adc #<_dirty
    sta aux
    bcc :+
    inc aux+1
:   cpy #0
    beq append_rect
    clc
    adc #64
    sta aux
    lda aux+1
    adc #1
    sta aux+1
append_rect:
    ldy #0
    lda _sx
    sta (aux),y
    iny
    lda _sy
    sta (aux),y
    iny
    lda _sw
    sta (aux),y
    iny
    lda _sh
    sta (aux),y
paint_now: rts
.endif

.ifndef VBXE
.export _remove_platform
.import _stage,_fallx,_fally,_oldcount
.segment "RODATA"
.include "../build/crumble-stock.inc"
.segment "BSS"
patch_pose: .res 2
patch_index: .res 1
.segment "CODE"
; A is the expired timer. Patch both cached poses and invalidate eight pixels
; on each display page. The next draw restores them before drawing actors.
_remove_platform:
    tax
    lda #126
    sta patch_pose
    sta patch_pose+1
    ldy #patch_x-patch_stage
find_patch:
    dey
    bmi patch_position
    lda patch_stage,y
    cmp _stage
    bne find_patch
    lda patch_x,y
    cmp _fallx,x
    bne find_patch
    lda patch_y,y
    cmp _fally,x
    bne find_patch
    lda patch_a,y
    sta patch_pose
    lda patch_b,y
    sta patch_pose+1
patch_position:
    ; The camera is tile-aligned, but may be negative or exceed 255 pixels.
.repeat 2,I
    .if I=0
        lda _fallx,x
    .else
        lda _fally,x
    .endif
    ldy #0
    sty ink
    asl
    rol ink
    asl
    rol ink
    asl
    rol ink
    sec
    .if I=0
        sbc _camx
        sta _sx
        lda ink
        sbc _camx+1
        bne patch_done
        lda _sx
    .else
        sbc _camy
        sta _sy
        lda ink
        sbc _camy+1
        bne patch_done
        lda _sy
    .endif
    bmi patch_done
.endrepeat
    lda #8
    sta _sw
    sta _sh
    lda #0
    sta patch_index
    sta _bgphase
patch_page:
    ldx patch_index
    lda patch_pose,x
    sta _id
    jsr _tile
    ldy patch_index
    ldx _oldcount,y
    cpx #80
    bcc queue_patch
    lda #1
    sta _fullcopy,y
    bne patch_next
queue_patch:
    txa
    clc
    adc #1
    sta _oldcount,y
    jsr track_page
patch_next:
    lda #64
    sta _bgphase
    inc patch_index
    lda patch_index
    cmp #2
    bne patch_page
    lda #0
    sta _bgphase
patch_done:
    rts
.export _big_stock
.segment "RODATA"
big_sheet: .incbin "build/big-stock.bin"
biglo:
.repeat 8,I
.byte <(big_sheet+I*160)
.endrepeat
bighi:
.repeat 8,I
.byte >(big_sheet+I*160)
.endrepeat
.segment "CODE"
_big_stock:
    jsr track_rect
    jsr address
    php
    lda _stamp
    beq big_source
    sei
    jsr romoff
    lda dst+1
    and #15
    ora #$c0
    ldx _bgphase
    beq :+
    clc
    adc #$28
:   sta dst+1
big_source:
    lda _id
    asl
    asl
    sta ink
    lda _sx
    and #3
    ora ink
    tax
    lda _cropy
    asl
    sta ink
    asl
    asl
    clc
    adc ink
    clc
    adc biglo,x
    sta src
    lda bighi,x
    adc #0
    sta src+1
    lda src
    clc
    adc #5
    sta aux
    lda src+1
    adc #0
    sta aux+1
    ldx #4
    lda _sx
    and #3
    bne :+
    dex
:   stx width
    ldx _sh
big_row:
    ldy width
big_byte:
    lda (dst),y
    and (src),y
    ora (aux),y
    sta (dst),y
    dey
    bpl big_byte
    jsr nextrow
    lda src
    clc
    adc #10
    sta src
    bcc :+
    inc src+1
:   lda aux
    clc
    adc #10
    sta aux
    bcc :+
    inc aux+1
:   dex
    bne big_row
    lda _stamp
    beq :+
    jsr romon
:   plp
    rts
.endif

; Fast rejection for the spike, door and crumbling-platform contact pass.
; Probe up to four tiles. On an outer boundary defer to the clamped C routine.
.export _near_object
.segment "BSS"
col_first: .res 1
col_last: .res 1
row_first: .res 1
row_last: .res 1
.segment "RODATA"
special_tile:
.repeat 128,I
.if I=72 .or I=88 .or I=104 .or I=109 .or I=120 .or I=125
.byte 1
.else
.byte 0
.endif
.endrepeat
.segment "CODE"
_near_object:
    lda _x
    sec
    sbc #3
    sta probe
    lda _x+1
    sbc #0
    bpl :+
    jmp object_possible
:
    lsr
    ror probe
    lsr probe
    lsr probe
    lda probe
    sta col_first
    lda _x
    clc
    adc #2
    sta probe
    lda _x+1
    adc #0
    cmp _worldw+1
    bcc valid_edge
    ldx probe
    cpx _worldw
    bcs object_possible
valid_edge:
    lsr
    ror probe
    lsr probe
    lsr probe
    lda probe
    sta col_last
    lda _y
    sec
    sbc #7
    sta probe
    lda _y+1
    sbc #0
    bmi object_possible
    lsr
    ror probe
    lsr probe
    lda probe
    and #$fe
    sta row_first
    lda _y+1
    cmp _worldh+1
    bcc bottom_ok
    lda _y
    cmp _worldh
    bcs object_possible
bottom_ok:
    lda _y
    sta probe
    lda _y+1
    lsr
    ror probe
    lsr probe
    lda probe
    and #$fe
    sta row_last
    ldx row_first
    jsr inspect_row
    bne object_possible
    ldx row_last
    cpx row_first
    beq nothing_near
    jsr inspect_row
    tax
    beq nothing_near
object_possible:
    lda #1
    ldx #0
    rts
nothing_near:
    lda #0
    tax
    rts
inspect_row:
    lda _rows,x
    sta aux
    lda _rows+1,x
    sta aux+1
    ldy col_first
    lda (aux),y
    tax
    lda special_tile,x
    bne :+
    ldy col_last
    lda (aux),y
    tax
    lda special_tile,x
:   rts
