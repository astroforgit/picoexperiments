; Stock XL/XE engine. ANTIC and GTIA are the only video devices used.
.export _make_meter,_meter_fill,_meter_capacity,_meter_hot
.export _hud_dirty,_begin_frame
.export start,basic_off,_next_tick,_present,_bake_section,_title_screen
.export _tiles,_flags,_buttons,_sfx,_music,_scroll_phase,_dark_palette
.export _pm_x,_pm_y,_pm_shape,_pm_color,_fine_y,_scene_color,_rock_glow
.export _screen_top,_map_page,_hud
.import _game
.importzp sp
.import __BSS_RUN__, __BSS_SIZE__
STICK0=$278
STRIG0=$284
PADDL0=$270
KBCODE=$d209
SKSTAT=$d20f
AUDF1=$d200
AUDC1=$d201
AUDCTL=$d208

.segment "ZEROPAGE"
dest: .res 2
source: .res 2
sky: .res 2
snd_t: .res 8
snd_p: .res 2
music_ptr: .res 2
.segment "BSS"
ch_on: .res 4
ch_note: .res 4
ch_accl: .res 4
ch_acch: .res 4
ch_spd: .res 4
ch_ls: .res 4
ch_le: .res 4
ch_pl: .res 4
ch_ph: .res 4
ch_prev: .res 4
ch_pitch: .res 4
ch_vol: .res 4
ch_fx: .res 4
ch_noise: .res 4
music_entry: .res 1
music_delay: .res 1
music_clock: .res 1
music_mask: .res 2
music_regs: .res 9
music_on: .res 1
music_enabled: .res 1       ; zero at boot; M toggles only the soundtrack
_scroll_phase: .res 1
snd_frame: .res 1
snd_add: .res 1
mus_req: .res 1
sfx_req: .res 1
hz: .res 1
acc: .res 1
ticks: .res 1
btn_l: .res 1
btn_r: .res 1
btn_u: .res 1
btn_d: .res 1
btn_j: .res 1
btn_x: .res 1
_dark_palette: .res 1

_map_page: .res 1
_screen_top: .res 2
_fine_y: .res 1
_scene_color: .res 1
_rock_glow: .res 1
_pm_x: .res 4
_pm_y: .res 4
_pm_shape: .res 4
_pm_color: .res 4
_hud: .res 128
_meter_fill: .res 1
_meter_capacity: .res 1
_meter_hot: .res 1
meter_bits: .res 1
pixel_index: .res 1
_hud_dirty: .res 1
old_y: .res 4
pending: .res 1
playing: .res 1
rows: .res 1
cell: .res 1
char_index: .res 1
_music=mus_req
_sfx=sfx_req
_buttons=in_mask
.segment "STARTUP"
basic_off:
    lda $d301
    ora #2
    sta $d301
    rts
start:
    jsr basic_off
    lda #0
    sta $22f
    sta $d400
    sta $2c8
    lda #<__BSS_RUN__
    sta dest
    lda #>__BSS_RUN__
    sta dest+1
    ldy #0
    lda #0
    ldx #>(__BSS_SIZE__+255)
clear: sta (dest),y
    iny
    bne clear
    inc dest+1
    dex
    bne clear
    lda #$bf
    sta sp+1
    lda #$ff
    sta sp
    sta sfx_req
    sta mus_req
    lda #1
    sta NOCLIK
    lda $d014
    and #$0e
    beq pal
    lda #60
    ldx #2
    bne standard
pal: lda #50
    ldx #105
standard:
    sta hz
    stx snd_add
    jsr sound_init
    jsr install_kb

    lda #$90
    sta $d407
    lda #3
    sta $d01d
    lda #1
    sta $26f
    lda #$98
    sta $2f4
    lda #<dli
    sta $200
    lda #>dli
    sta $201
    ldx #0
    lda #0
clear_pm:
    sta $9200,x
    sta $9300,x
    inx
    bne clear_pm
    ldx #3
pm_reset:
    sta $d000,x
    sta $d008,x
    dex
    bpl pm_reset
    lda #7
    ldx #>vbi
    ldy #<vbi
    jsr $e45c
    jmp _game
_next_tick:
    lda ticks
    beq _next_tick
    dec ticks
    jmp read_input
_title_screen:
    lda #$84
    sta $2c8
    lda #$04
    sta $2c4
    lda #$88
    sta $2c5
    lda #$0e
    sta $2c6
    lda #<title_dl
    sta $230
    lda #>title_dl
    sta $231
    lda #$21
    sta $22f
    rts
; Expand 16 source tiles into 32 character cells for each of 64 rows.
; The inactive 2 KB map is ready before the VBI selects its first row.
_bake_section:
    tax
    lda #<(_tiles+112)
    sta sky
    lda #>(_tiles+112)
    cpx #4
    bcs :+
    clc
    adc #16
:   sta sky+1
    sta sky_base+1
    txa
    asl
    asl
    asl
    asl
    clc
    adc #<_tiles
    sta source
    lda #>_tiles
    adc #0
    sta source+1
    lda #$a0
    cmp _map_page
    bne first_map
    lda #$a8
first_map:
    sta _map_page
    sta dest+1
    lda #0
    sta dest
    lda #64
    sta rows
map_row:
    lda #0
    sta cell
    sta char_index
map_cell:
    ldy cell
    lda (source),y
    bne :+
    lda (sky),y
:   tax
    ldy char_index
    lda left_code,x
    sta (dest),y
    iny
    lda right_code,x
    sta (dest),y
    iny
    sty char_index
    inc cell
    cpy #32
    bne map_cell
    clc
    lda source
    adc #128
    sta source
    bcc :+
    inc source+1
:   clc
    lda sky
    adc #128
    sta sky
    bcc :+
    inc sky+1
:   lda rows
    cmp #33
    bne :+
sky_base:
    lda #0
    sta sky+1
:   clc
    lda dest
    adc #32
    sta dest
    bcc :+
    inc dest+1
:   dec rows
    bne map_row
    rts
_present:
    lda #1
    sta pending
    rts
_begin_frame:
wait_swap:
    lda pending
    bne wait_swap
    rts
 ; Encode four PICO pixels per character. The frame and fixed grid are
; part of the glyph, so updating the bar only changes 32 screen bytes.
_make_meter:
    ldx #0
    stx pixel_index
meter_cell:
    lda #0
    sta meter_bits
    ldy #4
meter_pixel:
    asl meter_bits
    asl meter_bits
    lda grid,x
    bne meter_add
    cpx _meter_fill
    beq meter_green
    bcc meter_green
    cpx _meter_capacity
    beq meter_next
    bcc meter_next
    lda #3
    bne meter_add
meter_green:
    lda #1
meter_add:
    ora meter_bits
    sta meter_bits
meter_next:
    inx
    dey
    bne meter_pixel
    stx pixel_index
    ldy meter_bits
    lda meter_codes,y
    tay
    txa
    lsr
    lsr
    tax
    tya
    sta _hud-1,x
    ldx pixel_index
    cpx #128
    bne meter_cell
    lda _meter_hot
    beq meter_done
    ldx _meter_fill
    cpx #127
    bcs meter_done
    lda grid,x
    bne meter_done
    txa
    lsr
    lsr
    tax
    ldy _hud,x
    lda hot_base,y
    sta meter_bits
    lda _meter_fill
    and #3
    tay
    lda hot_mask,y
    ora meter_bits
    tay
    lda meter_codes,y
    ora #128
    sta _hud,x
meter_done:
    rts
dli:
    pha
    lda #$94
    sta $d40a
    sta $d409
    lda #0
    sta $d01a
    lda #$c8
    sta $d016
    lda #$0e
    sta $d017
    lda #$04
    sta $d018
    lda #$36
    sta $d019
    pla
    rti
vbi:
    lda playing
    beq check_swap
    ; Undo the HUD DLI colors each VBI; OS shadows cover skipped frames.
    lda #$08
    sta $d017
    lda #$0e
    sta $d018
check_swap:
    lda pending
    bne swap
    jmp pace
swap:
    lda #1
    sta playing
    lda #<game_dl
    sta $230
    sta $d402
    lda #>game_dl
    sta $231
    sta $d403
    lda #$2d
    sta $22f
    sta $d400
    lda #$c0
    sta $d40e
    lda _screen_top
    sta terrain_addr
    lda _screen_top+1
    sta terrain_addr+1
    lda _fine_y
    sta $d405
    lda _scene_color
    sta $2c8
    sta $d01a
    lda #$02
    sta $2c4
    sta $d016
    lda #$08
    sta $2c5
    sta $d017
    lda #$0e
    sta $2c6
    sta $d018
    lda _rock_glow
    sta $2c7
    sta $d019
    ldx #0
pm_loop:
    lda pm_pages,x
    sta wipe+2
    sta stamp+2
    lda pm_offsets,x
    clc
    adc old_y,x
    sta wipe+1
    ldy #7
    lda #0
wipe:
    sta $9200,y
    dey
    bpl wipe
    lda _pm_x,x
    sta $d000,x
    beq pm_next
    lda _pm_color,x
    sta $d012,x
    sta $2c0,x
    lda _pm_y,x
    sta old_y,x
    clc
    adc pm_offsets,x
    sta stamp+1
    lda _pm_shape,x
    asl
    asl
    asl
    clc
    adc #<shapes
    sta read_shape+1
    lda #>shapes
    adc #0
    sta read_shape+2
    lda _pm_shape,x
    cmp #32
    bcc :+
    inc read_shape+2
:   ldy #7
read_shape:
    lda shapes,y
stamp:
    sta $9200,y
    dey
    bpl read_shape
pm_next:
    inx
    cpx #4
    bne pm_loop
    lda _hud_dirty
    beq commit_done
    ldx #63
copy_hud:
    lda _hud,x
    sta $9c00,x
    lda _hud+64,x
    sta $9c40,x
    dex
    bpl copy_hud
    lda #0
    sta _hud_dirty
commit_done:
    lda #0
    sta pending
pace:
    lda acc
    clc
    adc #30
    cmp hz
    bcc :+
    sbc hz
    ldx ticks
    cpx #2
    bcs :+
    inc ticks
:   sta acc
    jsr sound_tick
    jmp $e462

.segment "RODATA"
pm_pages: .byte $92,$92,$93,$93
pm_offsets: .byte 0,128,0,128
title_dl:
    .byte $70,$50,$4d
    .word $b000
.repeat 95
    .byte $0d
.endrepeat
    .byte $41
    .word title_dl
game_dl:
    .byte $50,$65       ; six blank scanlines before the scrolling terrain
terrain_addr: .word $a000
.repeat 11
    .byte $25
.endrepeat
    .byte $85,$44
    .word $9c00
    .byte $02,$02,$02,$41
    .word game_dl
.assert (>title_dl >> 2) = (>(game_dl-1) >> 2), lderror, "Title display list crosses 1 KB boundary"
.assert (>game_dl >> 2) = (>(* - 1) >> 2), lderror, "Game display list crosses 1 KB boundary"
grid:
.repeat 128,I
.if I=127 .or (I <=112 .and I .mod 14 = 0)
    .byte 2
.else
    .byte 0
.endif
.endrepeat
hot_mask: .byte $c0,$30,$0c,$03
hot_base: .incbin "build/hot-base.bin"
meter_codes: .incbin "build/meter-codes.bin"
shapes: .incbin "build/players.bin"
left_code: .incbin "build/tilecodes.bin"
right_code=left_code+256
.segment "CODE"
.include "../../alpine-ascent/src/input.inc"
.include "../../alpine-ascent/src/sound.inc"
.segment "RODATA"
_tiles: .incbin "build/tiles.bin"
_flags: .incbin "build/flags.bin"
sfx_data: .incbin "build/sfx.bin"
music_data: .incbin "build/instrument-music.bin"
.include "../build/music-index.inc"
pitch_audf: .incbin "build/pitch.bin"
sfx_ptr_lo:
.repeat 4,I
.byte <(sfx_data+I*68)
.endrepeat
sfx_ptr_hi:
.repeat 4,I
.byte >(sfx_data+I*68)
.endrepeat
