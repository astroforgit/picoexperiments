; Reuse the retired C64 text painter. The original possession calculator
; starts at $bc20 and remains callable. Offsets are 12-byte caption slots.
        org $bb0e
facts_bridge
        jsr BLIT_WAIT
        lda #$87
        jsr MEMB
        jmp $7a00

select_notice
        cpx #6
        bcc simple_event
        cpx #15
        bcs simple_event
        ; The engine sets 1 for a caution, 2 for a direct dismissal,
        ; and 3 for a second caution followed by red at timer step 22.
        lda $9754
        beq foul_start
        cmp #2
        beq red_card
        cmp #3
        bne yellow_card
        lda $010a
        cmp #22
        bcs red_card
        lda #132
        rts
yellow_card
        lda #108
        rts
red_card
        lda #120
        rts
foul_start
        lda $0110
        cmp #45
        bcs simple_event
        lda #84
        rts
simple_event
        lda event_index,x
        rts

; Replace the first blank tile with a solid card, leave the other
; notices untouched. Source AND and XOR reset on every caption change.
marker = $7200+35*21
card_marker
        ldx #$ff
        ldy #0
        cmp #108
        bcc marker_done
        cmp #144
        bcs marker_done
        ldx #0
        ldy #$c4
        cmp #120
        bne marker_done
        iny
marker_done
        stx marker+15
        sty marker+16
        ; Leave a three-pixel gap between the card and the caption.
        lda #7
        cpy #0
        beq marker_width
        lda #4
marker_width
        sta marker+12
        rts

event_index
        dta 0,24,24,255,36,36,96,96,96,96,96,96,96,96,144
        dta 48,48,48,48,48,48,0,0,60,72,255,255,156,156,60,72,144
        ert * > $bb95               ; sample_pads follows in runtime
; The old minute counter and score no longer touch the character screens.
        org $e6ee
        rts
events  dta c'  KICK OFF  ',c'    GOAL    ',c' GOAL KICK  ',c'   CORNER   '
        dta c'  THROW IN  ',c' HALF TIME  ',c' FULL TIME  ',c'    FOUL    '
        dta c' FREE KICK  '
        ert * > $e75d
        org $e75d
        lda #0
        sta $e565
        rts
; The restore entry above is still called by the scrolling routines.
more_events
        dta c' YELLOW CARD',c'  RED CARD  ',c' 2ND YELLOW ',c'  PENALTY   ',c' EXTRA TIME '
        ert * > $e7da
