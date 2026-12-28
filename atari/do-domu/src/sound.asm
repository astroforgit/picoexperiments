; Music (tools/music.py: our own disco polo with RMT instruments) on voices
; 1-4; effects take voice 4 from the drums.  Called from the deferred
; vertical blank.  A row is 6 frames, on NTSC 7 and at every beat 8.

sound_init
        lda #3
        sta SKCTL
        ldx #sound_z-1
        lda #0
        sta AUDCTL
sound_c sta mrow,x
        dex
        bpl sound_c
        ldx #3
sound_v lda #$ff
        sta vinst,x             ; silence
        dex
        bpl sound_v
        jsr mus_line
        lda #1
        sta mwait
        ldy #<vbi
        ldx #>vbi
        lda #7
        jmp SETVBV
sound_z = sfxi+1-mrow

; the tracks of song line mline
mus_line
        ldx mline
        ldy mus_l0,x
        lda mus_lo,y
        sta vtlo
        lda mus_hi,y
        sta vthi
        ldy mus_l1,x
        lda mus_lo,y
        sta vtlo+1
        lda mus_hi,y
        sta vthi+1
        ldy mus_l2,x
        lda mus_lo,y
        sta vtlo+2
        lda mus_hi,y
        sta vthi+2
        ldy mus_l3,x
        lda mus_lo,y
        sta vtlo+3
        lda mus_hi,y
        sta vthi+3
        rts

vbi     cld
        jsr effect
        dec mwait
        bne music_env
        lda PALFLAG
        and #$0e
        beq music_pal
        lda mrow
        and #3
        tay
        lda mus_ntsc,y
        dta $2c                 ; (bit: skips the next one)
music_pal
        lda #6
music_t sta mwait
        ldx #3
music_v lda vtlo,x
        sta mp
        lda vthi,x
        sta mp+1
        ldy mrow
        lda (mp),y
        beq music_n             ; the note goes on
        cmp #$ff
        beq music_o
        pha
        and #$3f
        sta vnote,x
        lda #0
        sta vtime,x
        pla
        asl                     ; instrument of this voice
        rol
        rol
        and #3
        ora mus_4,x
        tay
        lda mus_band,y
music_o sta vinst,x
music_n dex
        bpl music_v
        inc mrow
        lda mrow
        cmp #64
        bcc music_env
        lda #0
        sta mrow
        ldx mline
        inx
        cpx #MUS_LINES
        bcc music_l
        ldx #0
music_l stx mline
        jsr mus_line

music_env
        ldx #3
music_e lda vinst,x
        bmi music_q
        tay
        lda ins_lo,y
        sta mp
        lda ins_hi,y
        sta mp+1
        lda ins_len,y
        sta mlen
        ldy vtime,x
        iny
        cpy mlen
        bcs music_h             ; the last frame stays
        inc vtime,x
music_h dey
        lda (mp),y
        sta mctl
        tya
        clc
        adc mlen
        tay
        lda (mp),y              ; half tones
        cmp #$80
        beq music_f
        clc
        adc vnote,x
        sta mpit
        tya
        clc
        adc mlen
        tay
        lda (mp),y              ; fine tune
        ldy mpit
        clc
        adc mus_pitch,y
        jmp music_p
music_f tya
        clc
        adc mlen
        tay
        lda (mp),y
music_p sta mpit
        lda mctl
        bit muson
        bmi music_w
music_q lda #0
music_w cpx #3
        bne music_a
        ldy sfxp+1
        bne music_x             ; an effect has the voice
music_a pha
        txa
        asl
        tay
        lda mpit
        sta AUDF1,y
        pla
        sta AUDC1,y
music_x dex
        bpl music_e
        jmp XITVBV

mus_4   dta 0,4,8,12
mus_ntsc dta 8,7,7,7
vtlo    dta 0,0,0,0             ; track, note, time since its start, instrument
vthi    dta 0,0,0,0
vnote   dta 0,0,0,0
vtime   dta 0,0,0,0
vinst   dta 0,0,0,0

; A = effect number
play_sfx
        asl
        tay
        lda sfx_tab,y
        ldx sfx_tab+1,y
        sei
        sta sfxp
        stx sfxp+1
        lda #1
        sta sfxt
        lda #0
        sta sfxi
        cli
        rts

effect  lda sfxp+1
        beq effect_x
        dec sfxt
        bne effect_x
        ldy sfxi
        lda (sfxp),y
        beq effect_end
        sta sfxt
        iny
        lda (sfxp),y
        sta AUDF1+6
        iny
        lda (sfxp),y
        sta AUDC1+6
        iny
        sty sfxi
effect_x
        rts
effect_end
        sta AUDC1+6
        sta sfxp+1
        rts

SFX_CLICK = 0
SFX_BUMP  = 1
SFX_KEYS  = 2
SFX_FALL  = 3
SFX_FIGHT = 4
SFX_WIN   = 5
SFX_COP   = 6
SFX_HIC   = 7
SFX_STEP  = 8
SFX_DOOR  = 9
sfx_tab dta a(sfx_0),a(sfx_1),a(sfx_2),a(sfx_3),a(sfx_4),a(sfx_5),a(sfx_6),a(sfx_7),a(sfx_8),a(sfx_9)
; frames, pitch, volume and tone; 0 ends
sfx_0   dta 1,6,$a9,1,7,$a4,0
sfx_1   dta 2,30,$8c,2,120,$cb,2,160,$c8,3,200,$c5,0
sfx_2   dta 2,24,$a8,2,16,$a8,2,24,$a7,2,16,$a7,2,12,$a8,2,16,$a6,3,12,$a5,3,12,$a2,0
sfx_3   dta 3,40,$a8,3,48,$a8,3,58,$a8,3,70,$a8,3,84,$a8,3,100,$a7,3,120,$a7,3,144,$a7,3,172,$a6,3,206,$a5,3,240,$a4
        dta 10,0,0,2,20,$8c,4,60,$8a,6,120,$86,8,200,$83,0
sfx_4   dta 2,40,$8d,3,90,$88,2,0,0,2,60,$cc,3,20,$88,2,30,$8d,4,120,$87,3,0,0,2,90,$cc,3,50,$88
        dta 2,25,$8d,3,70,$88,2,0,0,2,140,$cc,4,20,$87,2,35,$8d,4,100,$88,3,0,0,2,80,$cc,3,60,$88
        dta 2,40,$8d,3,90,$87,3,0,0,2,60,$cc,3,20,$86,2,30,$8a,6,120,$84,0
sfx_5   dta 5,60,$a8,5,47,$a8,5,40,$a8,8,29,$a9,4,29,$a6,4,29,$a4,4,29,$a2,0
sfx_6   dta 2,3,$aa,2,4,$a8,2,3,$aa,2,4,$a8,2,3,$aa,2,4,$a8,2,3,$aa,2,4,$a8,2,3,$aa,2,4,$a8,2,3,$aa,2,4,$a8,2,3,$a6,0
sfx_7   dta 1,90,$a6,1,70,$a8,1,50,$a9,1,34,$a8,4,0,0,1,60,$a4,1,50,$a3,0
sfx_8   dta 1,150,$83,1,200,$82,0
sfx_9   dta 2,180,$c6,2,170,$c6,2,160,$c6,6,0,0,2,40,$8a,3,120,$c8,3,160,$c5,0
