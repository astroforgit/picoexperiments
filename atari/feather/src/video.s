 ; Feathered Escape native video backends
.export _tile,_sprite,_begin_draw,_restore,_copyback,_video_init,detect,upload,bank
.export _present,_back,flip
.export _stamp,_clone_bg,_bgphase
.export _sx,_sy,_id,_cropx,_cropy,_sw,_sh,_hud,_sine
.import _game
.importzp sp
.import __BSS_RUN__,__BSS_SIZE__
.segment "ZEROPAGE"
src: .res 2
dst: .res 2
aux: .res 2
vb: .res 2
.segment "BSS"
_back: .res 1
pending: .res 1
port: .res 1
_bgphase: .res 1
_stamp: .res 1
_sx: .res 1
_sy: .res 1
_id: .res 1
_cropx: .res 1
_cropy: .res 1
_sw: .res 1
_sh: .res 1
width: .res 1
rows: .res 1
column: .res 1
ink: .res 1
; Give ANTIC a dedicated, page-aligned text buffer in application RAM.
.segment "HUD"
_hud: .res 160
.segment "DATA"
bank: .byte 0
chip: .byte 0
.segment "STARTUP"
.export start
detect:
    lda $d301
    ora #2
    sta $d301
.ifdef VBXE
    lda #$d6
    ldx $d640
    cpx #$10
    beq found
    lda #$d7
    ldx $d740
    cpx #$10
    bne absent
found: sta chip
absent:
.endif
    rts
upload:
.ifdef VBXE
    lda chip
    beq absent
    sta vb+1
    lda #0
    sta vb
    ldy #$5e
    lda #$98
    sta (vb),y
    iny
    lda bank
    ora #$80
    sta (vb),y
    ldx #0
:   
.repeat 16,I
    lda $a000+256*I,x
    sta $9000+256*I,x
.endrepeat
    inx
    bne :-
    lda #0
    sta (vb),y
.endif
    rts
start:
    lda #<__BSS_RUN__
    sta dst
    lda #>__BSS_RUN__
    sta dst+1
    lda #0
    ldx #>(__BSS_SIZE__+255)
    ldy #0
:   sta (dst),y
    iny
    bne :-
    inc dst+1
    dex
    bne :-
    lda #$ff
    sta sp
    lda #$8f
    sta sp+1
    jmp _game
_video_init:
    lda #0
    ldx #160
:   sta _hud-1,x
    dex
    bne :-
.ifndef VBXE
    ; ANTIC must see identical glyphs while the CPU accesses RAM under
    ; the XL OS. Stage the ROM font through the unused display buffer.
    ldx #0
:   
.repeat 4,I
    lda $e000+256*I,x
    sta $1000+256*I,x
.endrepeat
    inx
    bne :-
    php
    sei
    lda #0
    sta $d40e
    lda $d301
    pha
    and #$fe
    sta $d301
    ldx #0
:
.repeat 4,I
    lda $1000+256*I,x
    sta $e000+256*I,x
.endrepeat
    inx
    bne :-
    lda #<dli
    sta $fffa
    lda #>dli
    sta $fffb
    pla
    sta $d301
    lda #$40
    sta $d40e
    plp
    lda #<packed
    sta src
    lda #>packed
    sta src+1
    ldx #0
transpose:
    ldy #0
.repeat 16,I
    lda (src),y
    sta $0800+128*I,x
    iny
.endrepeat
    lda src
    clc
    adc #16
    sta src
    bcc :+
    inc src+1
:   inx
    bmi :+
    jmp transpose
:
    ; Tile zero is empty terrain; sprite zero remains the idle bird.
    lda #0
.repeat 16,I
    sta $0800+128*I
.endrepeat
.endif
    lda #0
    sta $22f
    sta $d400
    sta $2c8
    sta $2c4
    lda #$94
    sta $2c4
    lda #$2a
    sta $2c5
    lda #$0c
    sta $2c6
    lda #<dli
    sta $200
    lda #>dli
    sta $201
    lda #$c0
    sta $d40e
    lda #<dl
    sta $230
    lda #>dl
    sta $231
    lda #$21
    sta $22f
.ifdef VBXE
    lda chip
    beq missing
    sta vb+1
    lda #0
    sta vb
    ldy #$5e
    lda #$98
    sta (vb),y
    iny
    lda #$a7
    sta (vb),y
    ldy #$45
    lda #1
    sta (vb),y
    dey
    lda #0
    sta (vb),y
    ldx #0
:   ldy #$46
    lda palette,x
    sta (vb),y
    inx
    iny
    lda palette,x
    sta (vb),y
    inx
    iny
    lda palette,x
    sta (vb),y
    inx
    cpx #51
    bne :-
    ldx #20
:   lda template,x
    sta $9000,x
    dex
    bpl :-
    ldy #$41
    lda #0
    sta (vb),y
    iny
    lda #$71
    sta (vb),y
    iny
    lda #2
    sta (vb),y
    ldy #$50
    lda #0
    sta (vb),y
    iny
    lda #$70
    sta (vb),y
    iny
    lda #2
    sta (vb),y
    ldy #$40
    lda #1
    sta (vb),y
    rts
missing:
    ldx #16
:   lda need,x
    sta _hud,x
    dex
    bpl :-
:   jmp :-
need: .byte 54,34,56,37,0,38,56,0,50,37,49,53,41,50,37,36,0
.endif
    rts
.segment "DISPLAY"
dl: .byte $70
.ifdef VBXE
.repeat 23
.byte $70
.endrepeat
.else
.byte $4d
screenaddr: .word $9000
.byte $0e
.repeat 60
.byte $0d,$0e
.endrepeat
.endif
display_tail:
.macro gameplay_tail
.ifdef VBXE
    .byte $70
.else
    .repeat 3
    .byte $0d,$0e
    .endrepeat
.endif
    .byte $b0,$42
    .word _hud
    .byte 2,2,2,$41
    .word dl
.endmacro
    gameplay_tail
tail_size = *-display_tail
.segment "RODATA"
game_tail: gameplay_tail
title_tail:
.ifndef VBXE
    .byte 0
.endif
    .byte $b0,$42
.ifdef VBXE
    .word _hud
    .byte 2,2,2,2,$41
.else
    .word _title_text
    .byte $42
menu_address:
    .word _title_text+32
    .byte 2,2,2,$41
.endif
    .word dl
    .res tail_size-(*-title_tail),0
.segment "BSS"
.ifndef VBXE
.export _title_text,_select_title_row
.segment "TITLEBUF"
_title_text: .res 192
.segment "BSS"
selected_offset: .res 1
drawn_offset: .res 1
.segment "CODE"
_select_title_row:
    asl
    asl
    asl
    asl
    asl
    sta selected_offset
    jmp _title_rows
.segment "BSS"
.endif
wanted_title: .res 1
active_title: .res 1
.segment "CODE"
.export _title_rows,_game_rows
_title_rows:
    lda #1
    bne set_tail
_game_rows:
    lda #0
set_tail:
    sta wanted_title
    rts
dli:
    pha
    lda #0
    sta $d40a
    sta $d018
    lda #14
    sta $d017
    pla
    rti
.export _submit_frame,_frame_ready
_present:
    jsr _submit_frame
_frame_ready:
    lda pending
    bne _frame_ready
    rts
_submit_frame:
    lda #1
    sta pending
    rts
flip:
    ; Change ANTIC instructions only between fields.
    lda wanted_title
    cmp active_title
    beq tail_ready
    sta active_title
    ldx #tail_size-1
    cmp #0
    beq restore_tail
:   lda title_tail,x
    sta display_tail,x
    dex
    bpl :-
.ifdef VBXE
    bmi tail_ready
.else
    bmi paint_marker
.endif
restore_tail:
    lda game_tail,x
    sta display_tail,x
    dex
    bpl restore_tail
tail_ready:
.ifndef VBXE
    lda wanted_title
    beq flip_buffer
    lda selected_offset
    cmp drawn_offset
    beq flip_buffer
paint_marker:
    ldx drawn_offset
    lda #0
    sta _title_text+32,x
    ldx selected_offset
    stx drawn_offset
    lda #'>'-32
    sta _title_text+32,x
    ; Scroll past PLAY GAME only for the unlocked fifth entry.
    lda #<(_title_text+32)
    cpx #128
    bne :+
    lda #<(_title_text+64)
:   sta display_tail+(menu_address-title_tail)
flip_buffer:
.endif
    lda pending
    beq flipdone
.ifdef VBXE
    ldy #$53
    lda (vb),y
    bne flipdone
    ldy #$42
    lda #$71
    ldx _back
    beq :+
    lda #$75
:   sta (vb),y
.else
    lda #$90
    ldx _back
    beq :+
    lda #$10
:   sta screenaddr+1
.endif
    lda _back
    eor #1
    sta _back
    lda #0
    sta pending
flipdone: rts
.segment "RODATA"
.export _flags
_flags=$be28
.export _maps
_maps: .incbin "build/maps.bin"
_sine=$bea8
.ifdef VBXE
palette: .incbin "build/palette.bin"
template: .byte 0,0,2,8,0,1,0,0,0,128,0,1,7,0,7,255,0,0,0,0,0
.segment "CODE"
.export _load_view
.include "../build/view-address.inc"
_load_view:
    tax
    jsr waitfx
    ldy #$50
    lda list_lo,x
    sta (vb),y
    iny
    lda list_mid,x
    sta (vb),y
    iny
    lda list_hi,x
    sta (vb),y
    jsr firefx
    jsr waitfx
    ldy #$50
    lda #0
    sta (vb),y
    iny
    lda #$70
    sta (vb),y
    iny
    lda #2
    sta (vb),y
    rts
_clone_bg:
    jsr waitfx
    lda #3
    sta $9002
    sta $9008
    lda #0
    sta $9000
    sta $9001
    sta $9006
    sta $9014
    lda #$40
    sta $9007
    jmp copy128
waitfx: ldy #$53
:   lda (vb),y
    bne :-
    rts
firefx: ldy #$53
    lda #1
    sta (vb),y
    rts
_tile:
    jsr prep
    lda #3
    sta $9008
    lda $9007
    ora _bgphase
    sta $9007
    lda #0
    sta $9014
    lda _id
    beq blank
    jmp firefx
blank: lda #0
    sta $900f
    jmp firefx
_sprite:
    jsr prep
    lda #1
    sta $9014
    lda _back
    ldx _stamp
    beq :+
    lda $9007
    ora _bgphase
    sta $9007
    lda #3
:   sta $9008
    jmp firefx
prep:
    jsr waitfx
    lda #255
    sta $900f
    lda #8
    sta $9003
    lda #2
    sta $9002
    lda _id
    cmp #252
    bcc normal_tile
    cmp #254
    bcc repeating_strip
    sbc #254
    ora #$30
    sta $9001
    lda #16
    sta $9003
    lda _cropy
    asl
    asl
    asl
    asl
    ora _cropx
    jmp source_low
repeating_strip:
    ldx #$32
    cmp #252
    beq :+
    ldx #$37
:   stx $9001
    lda _cropy
    asl
    asl
    asl
    ora _cropx
    jmp source_low
normal_tile:
    lda _id
    lsr
    lsr
    sta $9001
    lda _id
    ror
    ror
    ror
    and #$c0
    sta ink
    lda _cropy
    asl
    asl
    asl
    ora ink
    ora _cropx
source_low: sta $9000
    lda _sy
    lsr
    sta $9007
    lda #0
    ror
    ora _sx
    sta $9006
    lda _sw
    sec
    sbc #1
    sta $900c
    lda _sh
    sec
    sbc #1
    sta $900e
    rts
_begin_draw:
_copyback:
    jsr waitfx
    lda #0
    sta $9000
    sta $9001
    sta $9006
    sta $9007
    sta $9014
    lda _back
    sta $9008
    beq :+
    lda #$40
    sta $9001
:   lda #3
    sta $9002
copy128:
    lda #128
    sta $9003
    lda #127
    sta $900c
    sta $900e
    lda #255
    sta $900f
    jmp firefx
_restore: rts
.else
packed=$b100
.segment "ZEROPAGE"
alpha: .res 2
.segment "BSS"
rowbits: .res 1
alphabits: .res 1
unpacked: .res 8
.segment "RODATA"
opacity=$bbc0
clearbits: .byte $3f,$cf,$f3,$fc
bits: .byte 0,$40,$80,$c0,0,$10,$20,$30,0,4,8,12,0,1,2,3
.segment "CODE"
; Bitmap row origin at $9000 (visible) or $1000 (background).
address:
    lda _sy
    lsr
    lsr
    lsr
    ora #$90
    ldx _back
    beq :+
    eor #$80
:   sta dst+1
    lda _sy
    asl
    asl
    asl
    asl
    asl
    sta dst
    lda _sx
    lsr
    lsr
    ora dst
    sta dst
    rts
romoff:
    cli
    ; Keep short ROM banking bursts away from the OS vertical blank.
    lda $d40b
    cmp #112
    bcc safe_bank
    cmp #126
    bcc romoff
safe_bank:
    sei
    ; Keep the HUD color interrupt enabled through either NMI vector.
    lda #$80
    sta $d40e
    lda $d301
    sta port
    and #$fe
    sta $d301
    rts
romon:
    lda port
    sta $d301
    lda #$c0
    sta $d40e
    rts
_tile:
    php
    sei
    jsr romoff
    jsr address
    lda dst+1
    and #$0f
    ora #$c0
    ldy _bgphase
    beq :+
    clc
    adc #$28
:   sta dst+1
    lda _id
    lsr
    lsr
    lsr
    lsr
    clc
    adc #>packed
    sta src+1
    lda _id
    asl
    asl
    asl
    asl
    clc
    adc #<packed
    sta src
    bcc :+
    inc src+1
:   ldx #8
tilerow:
    ldy #0
    lda _id
    beq :+
    lda (src),y
:   sta (dst),y
    iny
    lda _id
    beq :+
    lda (src),y
:   sta (dst),y
    lda src
    clc
    adc #2
    sta src
    bcc :+
    inc src+1
:   jsr nextrow
    dex
    bne tilerow
    jsr romon
    plp
    rts
nextrow:
    lda dst
    clc
    adc #32
    sta dst
    bcc :+
    inc dst+1
:   rts
.export _bake_tiles
.import _viewmap
_bake_tiles:
    lda #<_viewmap
    sta src
    lda #>_viewmap
    sta src+1
    lda #0
    sta rows
tile_band:
    lda rows
    ora #$c0
.repeat 16,I
    sta tile_pixels+5+9*I
.endrepeat
    lda rows
    clc
    adc #$e8
.repeat 16,I
    sta tile_pixels+8+9*I
.endrepeat
    lda #0
    sta column
tile_chunk:
    php
    sei
    jsr romoff
tile_cell:
    ldy column
    lda (src),y
    tax
    tya
    asl
    tay
tile_pixels:
.repeat 16,I
    lda $0800+128*I,x
    sta $c000+32*(I/2)+(I .mod 2),y
    sta $e800+32*(I/2)+(I .mod 2),y
.endrepeat
    inc column
    lda column
    and #3
    beq :+
    jmp tile_cell
:
    jsr romon
    plp
    lda column
    cmp #16
    bcc tile_chunk_jump
    lda src
    clc
    adc #16
    sta src
    bcc :+
    inc src+1
:   inc rows
    lda rows
    cmp #16
    beq tiles_done
    jmp tile_band
tile_chunk_jump: jmp tile_chunk
tiles_done: rts
_clone_bg:
    php
    sei
    jsr romoff
    ldx #0
:
.repeat 16,I
    lda $c000+I*256,x
    sta $e800+I*256,x
.endrepeat
    jsr copy_pause
    inx
    bne :-
    jsr romon
    plp
    rts
_copyback:
    php
    sei
    jsr romoff
    ldx #0
    lda _back
    bne lowcopy
:
.repeat 16,I
    lda $c000+I*256,x
    sta $9000+I*256,x
.endrepeat
    jsr copy_pause
    inx
    bne :-
    beq copied
lowcopy:
.repeat 16,I
    lda $e800+I*256,x
    sta $1000+I*256,x
.endrepeat
    jsr copy_pause
    inx
    bne lowcopy
copied: jsr romon
    plp
    rts
copy_pause:
    txa
    and #7
    cmp #7
    bne :+
    jsr romon
    jsr romoff
:   rts
_begin_draw: rts
_restore:
    php
    sei
    jsr romoff
    jsr address
    lda _sx
    and #3
    clc
    adc _sw
    adc #3
    lsr
    lsr
    sta width
    ldx _sh
restore_row: lda dst
    sta aux
    lda dst+1
    and #$0f
    ora #$c0
    ldy _back
    beq :+
    clc
    adc #$28
:   sta aux+1
    ldy width
:   dey
    lda (aux),y
    sta (dst),y
    cpy #0
    bne :-
    jsr nextrow
    dex
    bne restore_row
    jsr romon
    plp
    rts
_sprite:
    php
    jsr address
    lda _stamp
    beq sprite_source
    sei
    jsr romoff
    lda dst+1
    and #$0f
    ora #$c0
    ldy _bgphase
    beq :+
    clc
    adc #$28
:   sta dst+1
sprite_source: lda _id
    lsr
    lsr
    lsr
    lsr
    clc
    adc #>packed
    sta src+1
    lda _id
    asl
    asl
    asl
    asl
    sta ink
    lda _cropy
    asl
    ora ink
    sta src
    lda _id
    cmp #122
    bne :+
    lda #74
    bne mapped
:   cmp #85
    bne :+
    lda #75
    bne mapped
:   cmp #128
    bcc mapped
    sec
    sbc #96
mapped:
    sta ink
    lsr
    lsr
    lsr
    lsr
    lsr
    clc
    adc #>opacity
    sta alpha+1
    lda ink
    asl
    asl
    asl
    ora _cropy
    clc
    adc #<opacity
    sta alpha
    bcc :+
    inc alpha+1
:
    lda _sw
    cmp #8
    bne clipped
    lda _sx
    and #3
    tax
    lda fastlo,x
    sta aux
    lda fasthi,x
    sta aux+1
    lda _sh
    sta rows
    jmp (aux)
clipped:
    ldx _sh
srow:
    ldy #0
    lda (alpha),y
    sta alphabits
    inc alpha
    bne :+
    inc alpha+1
:   txa
    pha
    ldx #0
unpack:
    txa
    and #3
    bne :+
    lda (src),y
    sta rowbits
    iny
:   lda #0
    asl rowbits
    rol
    asl rowbits
    rol
    asl alphabits
    bcs :+
    lda #255
:   sta unpacked,x
    inx
    cpx #8
    bne unpack
    pla
    tax
    lda _sx
    and #3
    sta column
    lda _sw
    sta width
    ldy _cropx
spixel:
    lda unpacked,y
    bmi skip
    sta ink
    tya
    pha
    txa
    pha
    lda column
    and #3
    tax
    lda column
    lsr
    lsr
    tay
    lda (dst),y
    and clearbits,x
    sta (dst),y
    txa
    asl
    asl
    ora ink
    tax
    lda bits,x
    ora (dst),y
    sta (dst),y
    pla
    tax
    pla
    tay
skip:
    iny
    inc column
    dec width
    bne spixel
    lda src
    clc
    adc #2
    sta src
    bcc :+
    inc src+1
:   jsr nextrow
    dex
    beq :+
    jmp srow
:   lda _stamp
    beq :+
    jsr romon
:   plp
    rts
; Shift packed rows using tables in BASIC RAM. A full sprite row takes
; two source reads and at most three destination read/modify/writes.
fastlo: .byte <fast0,<fast1,<fast2,<fast3
fasthi: .byte >fast0,>fast1,>fast2,>fast3
nibble: .byte 0,3,12,15,48,51,60,63,192,195,204,207,240,243,252,255
.macro fastrows entry,shift
.local row,keepalpha,keepsrc,last
entry:
row:
    ldy #0
    lda (alpha),y
    pha
    and #15
    tax
    lda nibble,x
    sta width
    pla
    lsr
    lsr
    lsr
    lsr
    tax
    lda nibble,x
    sta ink
    .if shift=0
        eor #255
        and (dst),y
        ora (src),y
        sta (dst),y
        iny
        lda width
        eor #255
        and (dst),y
        ora (src),y
        sta (dst),y
    .else
        tax
        lda $a400+(shift-1)*512,x
        eor #255
        and (dst),y
        sta column
        lda (src),y
        tax
        lda $a400+(shift-1)*512,x
        ora column
        sta (dst),y
        lda $a500+(shift-1)*512,x
        sta rowbits
        iny
        lda (src),y
        tax
        lda $a400+(shift-1)*512,x
        ora rowbits
        sta rowbits
        lda $a500+(shift-1)*512,x
        sta alphabits
        ldx ink
        lda $a500+(shift-1)*512,x
        ldx width
        ora $a400+(shift-1)*512,x
        eor #255
        and (dst),y
        ora rowbits
        sta (dst),y
        iny
        lda $a500+(shift-1)*512,x
        eor #255
        and (dst),y
        ora alphabits
        sta (dst),y
    .endif
    inc alpha
    bne keepalpha
    inc alpha+1
keepalpha:
    lda src
    clc
    adc #2
    sta src
    bcc keepsrc
    inc src+1
keepsrc:
    jsr nextrow
    dec rows
    beq last
    jmp row
last:
    lda _stamp
    beq :+
    jsr romon
:   plp
    rts
.endmacro
fastrows fast0,0
fastrows fast1,1
fastrows fast2,2
fastrows fast3,3

.endif


.export _fixed_hit
.import _x,_y,_fixed_start,_fixed_end,_leftlo,_lefthi,_toplo,_tophi,_radius_offset
.segment "RODATA"
distance: .byte 8,7,6,5,4,3,2,1,0,1,2,3,4,5,6,7,8
; Exclusive horizontal reach of each hitbox at every allowed player foot height.
reach: .byte 6,6,8,8,9,9,9,9,9,9,9,9,9,9,9,8,8,6,6
       .byte 0,0,0,0,4,5,5,5,5,5,5,5,5,5,4,0,0,0,0
.segment "CODE"
_fixed_hit:
    ldx _fixed_end
    cpx _fixed_start
    beq miss
scan:
    dex
    lda _x
    sec
    sbc _leftlo,x
    tay
    lda _x+1
    sbc _lefthi,x
    bne later
    cpy #17
    bcs later
    lda distance,y
    sta ink
    lda _y
    sec
    sbc _toplo,x
    tay
    lda _y+1
    sbc _tophi,x
    bne later
    cpy #19
    bcs later
    tya
    clc
    adc _radius_offset,x
    tay
    lda ink
    cmp reach,y
    bcc contact
later:
    cpx _fixed_start
    bne scan
miss: lda #0
    tax
    rts
contact: lda #1
    ldx #0
    rts

.include "motion.inc"

.include "raster.inc"
