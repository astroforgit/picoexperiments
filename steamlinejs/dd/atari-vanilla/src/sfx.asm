; ------------------------------------------------------------------
; The sound effects: POKEY values recorded from the original driver
; (tools/sfx.py), 60 frames a second. An effect owns its channels while it
; lasts, the music keeps the others.
; frame: channels (bits 0-3), AUDF, AUDC for each; $80 + n: n frames more of
; the same; $FF: end
; ------------------------------------------------------------------
        opt h-
        icl '../gen/ram-labels.asm'
        org $A000
        jmp command
        jmp vblank
        ert SFX_COMMAND <> $A000 .or SFX_VBLANK <> $A003

; A = the game's sound number; X, Y are free
command tay
        beq co_stop             ; 0: silence
        cmp #$FF
        beq co_end              ; stop the effect, go on after a pause
        cmp #$20
        bcs co_mus
        cmp #$1F
        bne co_1
        lda #1
        sta paused
co_1    lda prio-1,y
        cmp sfx_prio
        bcc co_x                ; a more important one is playing
        ldx #0
        stx sfx_p+1             ; (the vertical blank may come at any time)
        sta sfx_prio
        stx sfx_rep
        lda lo-1,y
        sta sfx_p
        lda hi-1,y
        sta sfx_p+1
co_x    rts
co_mus  cmp #$2C
        bcs co_x
        sta mus_cmd
        rts
co_stop sta mus_cmd
co_end  lda #0
        sta sfx_p+1
        sta sfx_prio
        sta paused
        rts

vblank  jsr frame
        lda ntsc
        bne vb_x
        lda tick_ph
        cmp #4                  ; PAL: 6 frames in 5
        bne vb_x
frame   lda sfx_p+1
        jeq fr_end
        ldx sfx_rep
        beq fr_1
        dec sfx_rep
vb_x    rts
fr_1    lda MUS_ZP
        pha
        lda MUS_ZP+1
        pha
        lda sfx_p
        sta MUS_ZP
        lda sfx_p+1
        sta MUS_ZP+1
        ldy #0
        lda (MUS_ZP),y
        bpl fr_2
        cmp #$FF
        beq fr_stop
        and #$7F
        sta sfx_rep
        dec sfx_rep
        iny
        bne fr_adv
fr_stop lda #0
        sta sfx_p+1
        sta sfx_prio
        jsr fr_end
        jmp fr_out
fr_2    iny
        pha
        ldx #0
        lsr
        bcc fr_c1
        jsr voice
fr_c1   ldx #2
        pla
        pha
        and #2
        beq fr_c2
        jsr voice
fr_c2   ldx #4
        pla
        pha
        and #4
        beq fr_c3
        jsr voice
fr_c3   ldx #6
        pla
        pha
        and #8
        beq fr_c4
        jsr voice
fr_c4   pla                     ; channels given back fall silent
        tax
        eor #$FF
        and sfx_own
        stx sfx_own
        jsr hush
fr_adv  tya
        clc
        adc MUS_ZP
        sta sfx_p
        lda MUS_ZP+1
        adc #0
        sta sfx_p+1
fr_out  pla
        sta MUS_ZP+1
        pla
        sta MUS_ZP
        rts
fr_end  lda sfx_own
        beq hu_x
        ldx #0
        stx sfx_own
hush    lsr
        bcc *+7
        ldx #0
        stx AUDC1
        lsr
        bcc *+7
        ldx #0
        stx AUDC1+2
        lsr
        bcc *+7
        ldx #0
        stx AUDC1+4
        lsr
        bcc *+7
        ldx #0
        stx AUDC1+6
hu_x    rts
voice   lda (MUS_ZP),y
        sta AUDF1,x
        iny
        lda (MUS_ZP),y
        sta AUDC1,x
        iny
        rts

        icl '../gen/effects.asm'
        .print 'effects end ', *
        ert * > $BFE0
