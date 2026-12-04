; Atari XL/XE startup, VBXE blitter list, and 30 Hz PAL/NTSC clock.
.export start,detect,upload,upload_bank,_bake_section
.export _queue,_flush,_present,_next_tick,_cmd,_back,_buttons,_music,_sfx
.export _tiles,_flags,_dark_palette,_scroll_phase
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
vb: .res 2
dest: .res 2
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
pending: .res 1
count: .res 1
_back: .res 1
btn_l: .res 1
btn_r: .res 1
btn_u: .res 1
btn_d: .res 1
btn_j: .res 1
btn_x: .res 1
_dark_palette: .res 1
last_dark: .res 1
_cmd: .res 21
_music=mus_req
_sfx=sfx_req
_buttons=in_mask
.segment "DATA"
upload_bank: .byte 0
chip: .byte 0
.segment "STARTUP"
detect:
    lda $d301
    ora #2
    sta $d301
    lda $d640
    cmp #$10
    beq d6
    lda $d740
    cmp #$10
    bne absent
    lda #$d7
    bne found
d6: lda #$d6
found: sta chip
absent: rts

upload:
    lda chip
    beq absent
    sta vb+1
    lda #0
    sta vb
    ldy #$5e
    lda #$98
    sta (vb),y
    iny
    lda upload_bank
    ora #$80
    sta (vb),y
    ldx #0
copy_page:
.repeat 16,I
    lda $a000+256*I,x
    sta $9000+256*I,x
.endrepeat
    inx
    bne copy_page
    lda #0
    sta (vb),y
    rts

start:
    lda chip
    bne boot
    ldx #0
    lda #9
    sta $342
    lda #<message
    sta $344
    lda #>message
    sta $345
    lda #message_end-message
    sta $348
    stx $349
    jsr $e456
halt: jmp halt
message: .byte "Alpine Ascent requires VBXE FX at $D600 or $D700.",$9b
message_end:
boot:
    sta vb+1
    lda #0
    sta vb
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
    ldy #$45
    lda #1
    sta (vb),y
    ldx #0
colors:
    txa
    ldy #$44
    sta (vb),y
    ldy #$46
    lda red,x
    sta (vb),y
    iny
    lda green,x
    sta (vb),y
    iny
    lda blue,x
    sta (vb),y
    inx
    cpx #18
    bne colors
    ldy #$5e
    lda #$98
    sta (vb),y
    iny
    lda #$a7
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
    jsr reset_list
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

reset_list:
    lda #0
    sta dest
    sta count
    lda #$90
    sta dest+1
    rts
_bake_section:
    tax
    ldy #$53
wait_terrain_idle:
    lda (vb),y
    bne wait_terrain_idle
    ldy #$50
    lda terrain_lo,x
    sta (vb),y
    iny
    lda terrain_mid,x
    sta (vb),y
    iny
    lda terrain_hi,x
    sta (vb),y
    iny
    lda #1
    sta (vb),y
wait_terrain_done:
    lda (vb),y
    bne wait_terrain_done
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
.include "../build/terrain-index.inc"
_queue:
    lda count
    bne append
    ldy #$53
prior_blit:
    lda (vb),y
    bne prior_blit
append:
    ldy #0
.repeat 21,I
    lda _cmd+I
    sta (dest),y
.if I < 20
    iny
.endif
.endrepeat
    lda _cmd+20
    ora #8
    sta (dest),y
    clc
    lda dest
    adc #21
    sta dest
    bcc :+
    inc dest+1
:   inc count
    lda count
    cmp #190
    beq _flush
    rts
_flush:
    jsr start_list
    ldy #$53
busy:
    lda (vb),y
    bne busy
    rts
start_list:
    lda count
    beq idle
    lda dest
    bne :+
    dec dest+1
:   dec dest
    ldy #0
    lda (dest),y
    and #$f7
    sta (dest),y
    ldy #$53
    lda #1
    sta (vb),y
    jmp reset_list
idle: rts
_present:
    lda pending
    bne _present
    jsr start_list
    lda _back
    ora _scroll_phase
    ora #$80
    sta pending
    lda _back
    eor #1
    sta _back
    rts
vbi:
    lda pending
    beq pace
    ldy #$53
    lda (vb),y
    bne pace
    lda _dark_palette
    cmp last_dark
    beq display
    sta last_dark
    ldx #5
    ldy #$44
    stx index_tmp
recolor:
    lda index_tmp
    sta (vb),y
    tax
    lda last_dark
    beq normal
    dex
    cpx #4
    bne normal
    ldx #0
normal:
    ldy #$46
    lda red,x
    sta (vb),y
    iny
    lda green,x
    sta (vb),y
    iny
    lda blue,x
    sta (vb),y
    inc index_tmp
    lda index_tmp
    cmp #7
    ldy #$44
    bcc recolor
display:
    ldy #$41
    lda #0
    sta (vb),y
    iny
    lda pending
    and #7
    asl
    asl
    ora #$80
    sta (vb),y
    iny
    lda #2
    sta (vb),y
    ldy #$40
    lda #1
    sta (vb),y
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
index_tmp: .byte 0
.include "input.inc"
.include "sound.inc"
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
red: .byte 0,29,126,0,171,95,194,255,255,255,255,0,41,131,255,255,0,95
green: .byte 0,43,37,135,82,87,195,241,0,163,255,231,173,118,119,204,0,87
blue: .byte 0,83,83,81,54,79,199,232,77,0,39,88,255,156,168,170,0,79

