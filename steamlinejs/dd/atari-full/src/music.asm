; ------------------------------------------------------------------
; Music: the makeatarimusic player with our own songs (music/ddmusic.py).
; It writes POKEY values into the RAM shadow MUS_POKEY; music_put copies
; the channels that no sound effect is using.
; ------------------------------------------------------------------
MUS_ZP  = ZP                    ; saved and restored by music_calc

; From the sound driver (bank 5): $0700 = the game's music command $20-$2B,
; or 0 = silence. Preserves nothing but the stack, like the code it replaces.
music_command
        lda $0700
        bne mc_1
        jmp mus_stop
mc_1    sec
        sbc #$20
        cmp #12
        bcs mc_x
        tax
        lda music_map,x
        jmp mus_start
mc_x    rts

        icl '../gen/music-map.asm'
        icl '../gen/player.asm'
