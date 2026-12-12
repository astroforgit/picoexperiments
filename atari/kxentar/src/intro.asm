; Knights of Xentar - the opening as its own XEX (built by tools/intro.py)
;
; The cartridge starts at the title; this file plays the opening: the 19
; pictures of KXOPEN with their texts (drawn at build time in the game's
; font where the original text pictures were), in the order and at least
; for the time of the original script (script 138), longer for long texts.
; A key or fire shows the next picture, Esc ends.  The OS stays on: the
; XEX loader brings each step's data while the previous picture is shown,
; then calls `step` (an INI segment).
;
; Memory: code $2000-$3EFF, the step's descriptor at DESC, its data at
; $4000-$6FFF then $8000-$BFFF ($7000-$7FFF is the MEMAC window).  VBXE:
; pages 0 and 1 ($00000 / $10000) take turns as the shown picture.

INTRO   = 1
        icl 'equ.asm'

RTCLOK  = $12                   ; +1 hi, +2 lo: frames (OS VBI)
SDMCTL  = $22f
COLOR4  = $2c8
CH      = $2fc
STRIG0  = $284
DESC    = $3f00                 ; hold (frames, word), text blob, picture blob
GAP     = 30                    ; frames of black between pictures

        org $2000

; first INI: VBXE on, both pages black
init    jsr detect
        bcs in_1
        lda #$34                ; no VBXE: a red screen
        sta COLOR4
        jmp *
in_1    lda #0
        sta SDMCTL              ; (ANTIC off: only the overlay)
        sta COLOR4
        sta shown
        sta hold
        sta hold+1
        sta first
        jsr pal_black
        lda #0
        jsr pg_clear
        lda #1
        jsr pg_clear
        jmp setup_xdl

; every step's INI: the next picture and its text onto the hidden page,
; then (when the shown one had its time, or on a key) black, and flip
step    jsr build
        lda DESC+2              ; the text
        ldx DESC+3
        beq st_1
        jsr pic_x
st_1    jsr wait_hold
        jsr flip
        lda DESC
        sta hold
        lda DESC+1
        sta hold+1
        rts

; the last INI: the last picture's time, then the end
finish  jsr wait_hold
        jmp the_end

; the hidden page cleared, the picture (DESC+4) on it
build   lda shown
        eor #1
        sta target
        jsr pg_clear
        lda DESC+4
        ldx DESC+5
        jmp pic_x

; Esc, or after the last picture: the closing text, for good
the_end lda shown
        eor #1
        sta target
        jsr pg_clear
        lda #<end_blob
        ldx #>end_blob
        jsr pic_x
        lda #0
        sta hold
        sta hold+1
        jsr flip
        jmp *

; until the shown picture had `hold` frames, or a key / fire (Esc: the end)
wait_hold
wh_l    jsr keys
        cmp #2
        beq wh_e
        cmp #1
        beq wh_x
        jsr since
        lda t0
        cmp hold
        lda t1
        sbc hold+1
        bcc wh_l
wh_x    rts
wh_e    jmp the_end

; black for GAP frames (not before the first picture), then the hidden
; page shown with its palette, at a vertical blank
flip    lda first
        beq fl_s
        jsr pal_black
        jsr now
fl_g    jsr keys
        cmp #2
        beq wh_e
        jsr since
        lda t0
        cmp #GAP
        bcc fl_g
fl_s    lda RTCLOK+2
fl_v    cmp RTCLOK+2
        beq fl_v
        lda #<(V_XDL+8)         ; the XDL's screen address: page `target`
        sta va0
        lda #>(V_XDL+8)
        sta va1
        lda #^(V_XDL+8)
        sta va2
        jsr vseek
        lda target
        sta (vp),y
        ldx #<pal_new
        lda #>pal_new
        jsr set_pal16
        lda target
        sta shown
        lda #1
        sta first
        ; (falls into now)
; t_shown = the frame counter
now     jsr clock
        sta t_shown
        stx t_shown+1
        rts
; t1:t0 = frames since t_shown
since   jsr clock
        sec
        sbc t_shown
        sta t0
        txa
        sbc t_shown+1
        sta t1
        rts
clock   lda RTCLOK+2
        ldx RTCLOK+1
        cmp RTCLOK+2
        bne clock
        rts

; A = 0 nothing, 1 next (a key or fire), 2 Esc
keys    lda CH
        cmp #$ff
        beq ky_t
        ldx #$ff
        stx CH
        and #$3f
        cmp #$1c
        beq ky_e
        lda #1
        rts
ky_e    lda #2
        rts
ky_t    lda STRIG0
        bne ky_n
ky_w    lda STRIG0              ; (until released)
        beq ky_w
        lda #1
        rts
ky_n    lda #0
        rts

; page A (0 / 1) cleared by the blitter
pg_clear
        pha
        ldx #20
        lda #0
pc_z    sta bcb,x
        dex
        bpl pc_z
        pla
        sta bcb+8
        lda #<SCRW
        sta bcb+9
        lda #>SCRW
        sta bcb+10
        lda #1
        sta bcb+11
        lda #<(SCRW-1)
        sta bcb+12
        lda #>(SCRW-1)
        sta bcb+13
        lda #SCRH-1
        sta bcb+14
        jsr blit_go
        jmp blit_wait

pal_black
        ldx #<pal_zero
        lda #>pal_zero
        jmp set_pal16

; the picture blob at X:A (header, palette, KZ rows; tools/intro.py) onto
; page `target`
pic_x   sta srp
        stx srp+1
        ldy #15
px_h    lda (srp),y
        sta pic_hd,y
        dey
        bpl px_h
        lda #16
        jsr srp_add
        lda pic_hd+6
        beq px_np
        ldy #47
px_p    lda (srp),y
        sta pal_new,y
        dey
        bpl px_p
        lda #48
        jsr srp_add
px_np   lda pic_hd+2            ; va = target * $10000 + line * 320 + x
        sta va1                 ; (line * 256
        lda #0
        sta t1
        lda pic_hd+2            ;  + line * 64)
        ldx #6
px_m    asl
        rol t1
        dex
        bne px_m
        clc
        adc pic_hd+0
        sta va0
        lda t1
        adc pic_hd+1
        sta t1
        clc
        lda va1
        adc t1
        sta va1
        lda target
        adc #0
        sta va2
        jsr kz_pic
        jmp blit_wait
srp_add clc
        adc srp
        sta srp
        bcc *+4
        inc srp+1
        rts

; ------------------------------------------------------------ blitter
blit_wait
        ldy #VB_BLIT
bw_l    lda (VB),y
        bne bw_l
        rts
blit_go jsr blit_wait
        lda #(V_BCB >> 12) & $7f
        jsr vsel
        ldy #20
bg_l    lda bcb,y
        sta MEMW+(V_BCB & $fff),y
        dey
        bpl bg_l
        ldy #VB_BL0
        lda #<V_BCB
        sta (VB),y
        iny
        lda #>V_BCB
        sta (VB),y
        iny
        lda #^V_BCB
        sta (VB),y
        ldy #VB_BLIT
        lda #1
        sta (VB),y
        rts

        icl 'vbxe.asm'
        icl 'kz.asm'

bcb     :21 dta 0
pic_hd  :16 dta 0
pal_new :48 dta 0
pal_zero :48 dta 0
shown   dta 0
target  dta 0
first   dta 0                   ; 0: nothing shown yet
hold    dta a(0)
t_shown dta a(0)
end_blob
        ins '../gen/intro/end.kz'

        .if * > DESC
        .error "intro code too big"
        .endif
