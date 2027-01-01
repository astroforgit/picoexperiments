; ------------------------------------------------------------------
; The music, a bank of its own: called once a frame by the vertical blank, which knows what the
; game is doing and picks the section.  Song: music/wyprawa.py; player: makeatarimusic/.
; OPTION turns the music off and on.
; ------------------------------------------------------------------
        .local score
MUS_ZP  = snd_t
mus_on  = MUSRAM                ; (src/sound.asm looks at it)
        icl 'gen/player.asm'    ; with its variables behind mus_on
begin   lda ready               ; the loader leaves zeros here
        bne be_1
        inc ready
        jsr mus_init
        lda #8
        sta CONSOL
        lda #$ff
        sta now
be_1    lda CONSOL
        and #4
        cmp option
        beq be_2
        sta option
        cmp #0
        bne be_2
        lda mus_mute
        eor #1
        sta mus_mute
be_2    ldx #$ff                ; what the game says
        lda mus_req
        stx mus_req
        ldy #MUS_LOST
        cmp #24
        beq be_ev
        cmp #$fe
        bne be_3
        ldx pl_win
        beq be_3
        ldy #MUS_WON
be_ev   sty event
        jmp be_4
be_3    ldx #$ff
        .ifdef VBXE             ; (a picture of a floor borrows the state of the title there)
        cmp #2
        bne be_5
        sta playing             ; the first floor is ready
        stx event
be_5    cmp #$fe
        bne be_6
        lda #0                  ; back to the title
        sta playing
be_6    lda playing
        .else
        lda state
        .endif
        bne be_4
        ldy #MUS_TITLE
        stx event               ; the title again
        jmp be_go
be_4    ldy event
        bpl be_go               ; until the title
        ldy #MUS_GAME
        lda pl_depth
        cmp #DEEP
        bcc be_go
        ldy #MUS_DEEP
be_go   cpy now
        beq be_p
        sty now
        tya
        jsr mus_start
be_p    jmp mus_frame
DEEP    = 7                     ; the first floor with the dark tune
ready   = mus_vars_end
now     = ready+1               ; the section that plays
event   = ready+2               ; death or victory, $ff none
option  = ready+3
playing = ready+4
        .if playing >= $fff8
        .error "the music's variables do not fit"
        .endif
        icl 'music/wyprawa.asm'
        .endl
