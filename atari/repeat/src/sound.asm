; Music and sound effects, called from the deferred vertical blank.
; Voices 1-3: the original's music (tools/music.py).  Voice 4: effects.

sound_init
        lda #3
        sta SKCTL
        lda #0
        sta AUDCTL
        sta macc
        sta mpos
        sta sfxt
        sta sfxp+1
        sta menv
        sta menv+1
        sta menv+2
        sta mdiv
        lda #30                 ; 16th notes of 143 ms: 256/8.57 frames NTSC
        sta mrate
        lda PALFLAG
        and #$0e
        bne sound_ntsc
        lda #36                 ; 256/7.14 frames PAL
        sta mrate
sound_ntsc
        ldy #<vbi
        ldx #>vbi
        lda #7
        jmp SETVBV

vbi     cld
        jsr effect
        jsr music
        jmp XITVBV

music   clc
        lda macc
        adc mrate
        sta macc
        bcc music_env
        ldx mpos                ; next 16th note
        ldy mus_v1,x
        beq music_2
        lda mus_pitch,y
        sta AUDF1
        lda #6*4
        sta menv
music_2 ldy mus_v2,x
        beq music_3
        lda mus_pitch,y
        sta AUDF2
        lda #4*4
        sta menv+1
music_3 ldy mus_v3,x
        beq music_4
        lda mus_pitch,y
        sta AUDF3
        lda #3*4
        sta menv+2
music_4 inx
        cpx #MUS_STEPS
        bcc music_5
        ldx #0
music_5 stx mpos
music_env                       ; volumes fade by 1/4 every second frame
        inc mdiv
        ldx #2
music_e lda mdiv
        and #1
        bne music_h
        lda menv,x
        cmp #5
        bcc music_h             ; stays at 1
        dec menv,x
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
        rts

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
        sta AUDF4
        iny
        lda (sfxp),y
        sta AUDC4
        iny
        sty sfxi
effect_x
        rts
effect_end
        sta AUDC4
        sta sfxp+1
        rts

SFX_CLICK = 0
SFX_START = 1
SFX_LOSE  = 2
SFX_WIN   = 3
SFX_DIE   = 4
sfx_tab dta a(sfx_c),a(sfx_s),a(sfx_l),a(sfx_w),a(sfx_d)
; frames, pitch, volume and tone; 0 ends.  Made after the original's samples.
sfx_c   dta 1,6,$a9,1,7,$a4,0                           ; tick of 4200 Hz
sfx_s   dta 1,3,$8a,2,0,0,1,6,$88,3,0,0,1,4,$8a,2,0,0   ; a rolling die
        dta 1,9,$87,4,0,0,1,5,$89,3,0,0,1,7,$87,4,0,0
        dta 1,4,$86,5,0,0,1,8,$85,5,0,0,1,6,$84,6,0,0,1,9,$83,0
sfx_l   dta 1,20,$8c,3,212,$ac,4,244,$ac,3,244,$a8,3,244,$a5,3,244,$a2,0
sfx_w   dta 4,156,$aa,4,123,$aa,6,101,$ab,5,101,$a8,5,101,$a5,5,101,$a2,0
sfx_d   dta 2,60,$a8,2,45,$a8,3,35,$a7,2,35,$a3,0
