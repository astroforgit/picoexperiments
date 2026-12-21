; Game bank. Keep the existing direction map, hold counter, action
; cancellation and one-shot threshold in the original decoder.
read_controls
        lda controls_classic
        bne original_pad
        lda league_screen
        ora menu_mode
        ora $0120
        bne original_pad
        stx $11
        lda pad_edge,x
        bpl current_pad
        lda $e7fa,y
        beq consume_press
        ; Fire was released and pressed again between reads. Finish the
        ; old hold first, then deliver the new press on the next update.
        lda #4
        sta pad_age,x
        lda pad_now,x
        ora #16
        jmp decode_pad
consume_press
        lda pad_edge,x
        pha
        lda #0
        sta pad_edge,x
        lda pad_now,x
        and #16
        bne missed_tap
        pla
        jmp current_pad          ; held: aim with the live stick
missed_tap
        pla                      ; entire tap fell between team updates
        jmp decode_pad

current_pad
        lda pad_now,x
decode_pad
        pha
        and #16
        eor #16
        sta $0834,x
        pla
        jmp $8665
original_pad
        jmp $8656

; The caller already excludes CPU players. Carry selects the hard slide.
slide_release
        lda controls_classic
        bne classic_slide
        lda $076e,x
        cmp #3
        rts
classic_slide
        lda $076e,x
        cmp #2
        rts
        ert * > $d000

; Always resident in the retired pitch caption area, even during rendering.
; No zero page or bank switches in the NMI. Keep one press per port for
; up to two further blanks, never replay a held button across a menu.
        org $bb95
sample_pads
        lda controls_classic
        ora league_screen
        ora menu_mode
        ora $0120
        bne reset_pads
        lda $974d
        cmp #21
        bcc sample_both
        cmp #31
        bcc reset_pads
sample_both
        ldx #1
        lda joy1
        jsr sample_pad
        ldx #0
        lda joy2
        jsr sample_pad
        jmp sound_bridge
reset_pads
        lda joy1
        sta pad_now+1
        lda joy2
        sta pad_now
        lda #0
        sta pad_edge
        sta pad_edge+1
        jmp sound_bridge
sample_pad
        ldy pad_now,x
        sta pad_now,x
        and #16
        bne age_press
        tya
        and #16
        beq age_press
        lda pad_now,x
        ora #$80
        sta pad_edge,x
        lda #3
        sta pad_age,x
        rts
age_press
        lda pad_edge,x
        beq sample_done
        dec pad_age,x
        bne sample_done
        lda #0
        sta pad_edge,x
sample_done
        rts
        ert * > $bc20
