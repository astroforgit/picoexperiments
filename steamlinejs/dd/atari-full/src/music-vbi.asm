; ------------------------------------------------------------------
; The vertical blank's part of the music, called by nmi, which has saved
; A, X and Y. It runs from the VBI and not from the game's tick, so the
; tempo does not depend on the game's speed.
;
; music_put   at once in every VBI, also when our work overran a frame:
;             POKEY gets the frame computed before, in every channel that no
;             sound effect owns
; music_calc  after the blitter has been started, so that it does not delay
;             the picture: computes what is due, two frames at most
; ------------------------------------------------------------------
music_put
        lda music_due
        cmp #2
        bcs mp_0
        inc music_due
mp_0    jsr music_waits
        bcs mp_hush
        lda music_off
        bne mp_hush
        ldx #3
mp_ch   lda SFX_TRACK,x
        bne mp_next
        txa
        asl
        tay
        lda MUS_POKEY,y
        sta AUDF1,y
        lda MUS_POKEY+1,y
        sta AUDC1,y
mp_next dex
        bpl mp_ch
        rts
mp_hush ldx #3
mp_h1   lda SFX_TRACK,x
        bne mp_h2
        txa
        asl
        tay
        lda #0
        sta AUDC1,y
mp_h2   dex
        bpl mp_h1
        rts

; C = 1 while the game is paused: bit 6 of the driver's flags after the pause
; sound, which itself uses all channels. The song waits where it is.
music_waits
        lda $0706
        and #$40
        bne mw_yes
        lda SFX_TRACK
        beq mw_no
        lda SFX_TRACK+3
        beq mw_no
mw_yes  sec
        rts
mw_no   clc
        rts

; The player lies under the MEMAC-B window: close it, then put it back.
music_calc
        jsr music_waits
        bcs mk_wait
        lda memb_sh
        pha
        lda #0
        sta memb_sh
mv_1    sta VBX+VB_MEMB
        lda ZP
        pha
        lda ZP+1
        pha
mk_1    lda music_due
        beq mk_2
        dec music_due
        jsr mus_frame
        jmp mk_1
mk_2    pla
        sta ZP+1
        pla
        sta ZP
        pla
        sta memb_sh
mv_2    sta VBX+VB_MEMB
        rts
mk_wait lda #0
        sta music_due
        rts
