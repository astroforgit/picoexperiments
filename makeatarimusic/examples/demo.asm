; Smallest host: mads demo.asm -o:demo.xex   START = the song, SELECT = the jingle, OPTION = sound off / on
MUS_ZP = $80
        org $2000
start   jsr mus_init
        lda #MUS_DEMO
        jsr mus_start
        lda #7
        ldx #>vbi
        ldy #<vbi
        jsr $e45c
none    lda $d01f
        cmp #7
        beq none
        ldx #MUS_DEMO
        lsr
        bcc play
        ldx #MUS_WIN
        lsr
        bcc play
        lda mus_mute
        eor #1
        sta mus_mute
        jmp wait
play    txa
        jsr mus_start
wait    lda $d01f
        cmp #7
        bne wait
        beq none
vbi     cld
        jsr mus_frame
        jmp $e462
        icl '../player/player.asm'
        icl 'demo/demo.asm'
        run start
