; Music (a small tipsy waltz of our own, tools/music.py) on voices 1-3,
; effects on voice 4.  Called from the deferred vertical blank.

sound_init
        lda #3
        sta SKCTL
        lda #0
        ldx #sound_z-1
sound_c sta macc,x
        dex
        bpl sound_c
        sta AUDCTL
        lda #28                 ; eighth notes: 256/28 frames NTSC
        sta mrate
        lda PALFLAG
        and #$0e
        bne sound_1
        lda #34                 ; PAL
        sta mrate
sound_1 ldy #<vbi
        ldx #>vbi
        lda #7
        jmp SETVBV
sound_z = sfxi+1-macc

vbi     cld
        jsr effect
        clc
        lda macc
        adc mrate
        sta macc
        bcc music_env
        ldx mpos
        ldy mus_v1,x
        beq music_2
        lda mus_pitch,y
        sta AUDF1
        lda #6*4
        sta menv
music_2 ldy mus_v2,x
        beq music_3
        lda mus_pitch,y
        sta AUDF1+2
        lda #5*4
        sta menv+1
music_3 ldy mus_v3,x
        beq music_4
        lda mus_pitch,y
        sta AUDF1+4
        lda #3*4
        sta menv+2
music_4 inx
        cpx #MUS_STEPS
        bcc music_5
        ldx #0
music_5 stx mpos
music_env
        inc mdiv
        ldx #2
music_e lda menv,x
        beq music_h
        cpx #0
        beq music_s             ; the melody fades slowly
        dec menv,x
        jmp music_h
music_s lda mdiv
        and #1
        beq music_h
        dec menv
music_h txa
        asl
        tay
        lda menv,x
        lsr
        lsr
        ora #$a0
        bit muson
        bmi music_w
        lda #0
music_w sta AUDC1,y
        dex
        bpl music_e
        jmp XITVBV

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
