; Music (makeatarimusic) and sound effects on voice 4.

SFX_PASS  = 0
SFX_GATE  = 1
SFX_CRASH = 2
SFX_BEGIN = 3
SFX_WARP  = 4

.proc sfx_start
        tax
        lda mode                ; the title is quiet
        beq no
        cpx #SFX_PASS           ; passing never cuts something more important
        bne go
        lda mus_sfx
        bne no
go      lda sfx_from,x
        sta sfx
        lda #1
        sta mus_sfx
no      rts
.endp
.proc sound_frame
        lda mode                ; pause: silence
        cmp #2
        beq quiet
        lda ahead               ; the silent frame at the start of a pause is given back
        beq go
        lda #0
        sta ahead
        rts
go      lda #0
        beq set
quiet   lda mus_mute            ; the music waits too: it has to stay on the beat of the walls
        bne still
        lda #1
        sta ahead
set     ora muted
        sta mus_mute
        lda mus_sfx
        beq music
        ldx sfx
        lda sfx_data,x
        beq end
        sta AUDF4
        lda sfx_data+1,x
        sta AUDC4
        inx
        inx
        stx sfx
        bne music
end     sta AUDC4
        sta mus_sfx
music   jmp mus_frame
still   rts
.endp
muted   dta 0
ahead   dta 0
sfx_from dta 0,fx_gate-sfx_data,fx_crash-sfx_data,fx_begin-sfx_data,fx_warp-sfx_data
sfx_data                        ; pairs AUDF, AUDC, 0 = end
        dta 40,$84, 30,$85, 22,$84, 30,$83, 42,$82, 60,$81, 0
fx_gate  dta 60,$a8, 60,$a7, 47,$a8, 47,$a7, 40,$a8, 40,$a7, 30,$a9, 30,$a8, 30,$a6, 30,$a4, 30,$a2, 0
fx_crash dta 20,$8f, 30,$8f, 45,$8e, 60,$8e, 80,$8d, 100,$8d, 120,$8c, 90,$8c, 130,$8b, 150,$8b, 170,$8a, 140,$8a
        dta 180,$89, 200,$89, 210,$88, 180,$88, 220,$87, 230,$87, 235,$86, 240,$86, 244,$85, 246,$84, 250,$83, 250,$82, 250,$81, 0
fx_warp  dta 200,$82, 170,$83, 145,$84, 122,$85, 102,$86, 85,$87, 70,$88, 58,$88, 48,$89, 39,$89, 31,$89, 25,$88, 20,$88
        dta 16,$87, 13,$86, 10,$85, 8,$84, 6,$83, 5,$82, 4,$81, 0
fx_begin dta 80,$a6, 70,$a7, 60,$a8, 50,$a8, 42,$a8, 36,$a8, 30,$a7, 25,$a6, 21,$a4, 18,$a2, 0
