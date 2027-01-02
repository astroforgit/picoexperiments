; ------------------------------------------------------------------
; Songs with the makeatarimusic player: two banks like this one, each with
; some of the songs of ../atari-full/music/ddmusic.py
; ------------------------------------------------------------------
        opt h-
        icl '../gen/ram-labels.asm'
        org $A000
        jmp vblank
        ert MUS_VBLANK <> $A000
MUS_POKEY = mus_sh
mus_sh  = MUSRAM+40             ; what the player would write into POKEY

; the song of command $20-$2B, 0 = silence
vblank  ldx mus_cmd
        cpx #$FF
        beq vb_play
        lda #$FF
        sta mus_cmd
        cpx #$FE
        bne vb_0
        jsr mus_init
        jmp vb_out
vb_0    cpx #0
        bne vb_new
        jsr mus_stop
        jmp vb_out
vb_new  lda song_bank-$20,x
        cmp mus_bk
        beq vb_st
        stx mus_cmd             ; it is in the other bank: next time
        sta mus_bk
        rts
vb_st   lda song-$20,x
        jsr mus_start
vb_play lda paused
        bne vb_out
        jsr mus_frame
vb_out  ldx #3
vb_1    lda sfx_own
        and bit_x,x
        bne vb_2
        txa
        asl
        tay
        lda MUS_POKEY,y
        sta AUDF1,y
        lda paused
        ora music_off
        beq vb_3
        lda #0
        beq vb_4
vb_3    lda MUS_POKEY+1,y
vb_4    sta AUDC1,y
vb_2    dex
        bpl vb_1
        rts
bit_x   dta 1,2,4,8
        icl '../gen/music-bank.asm'
        .print 'music bank end ', *
        ert * > $BFE0
