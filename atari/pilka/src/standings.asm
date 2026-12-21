; Menu helpers use the gap after the per-match scorer counters.
        org $7620
short_name
        jsr position
        ldx team_index
        lda club_offsets,x
        tax
        ldy #0
short_loop
        lda clubs,x
        jsr screen_char
        sta (dst),y
        inx
        iny
        cpy #9
        bne short_loop
        rts

; Season totals can reach 1386. Keep high bytes and suppress leading zeroes.
totals
        ldx team_index
        lda gf_lo,x
        sta number_lo
        lda gf_hi,x
        sta number_hi
        ldx #23
        jsr total
        ldx team_index
        sec
        lda gf_lo,x
        sbc gd_lo,x
        sta number_lo
        lda gf_hi,x
        sbc gd_hi,x
        sta number_hi
        ldx #27
        jsr total
        ldx team_index
        lda gd_lo,x
        sta number_lo
        lda gd_hi,x
        sta number_hi
        bpl positive
        sec
        lda #0
        sbc number_lo
        sta number_lo
        lda #0
        sbc number_hi
        sta number_hi
        ldx #32
        jsr total
        ldy #0
find_digit
        lda (dst),y
        cmp #$fd
        bne put_minus
        iny
        bne find_digit
put_minus
        cpy #0
        bne prior_digit
        ldx #31
        jsr position
        ldy #1
prior_digit
        dey
        lda #$ff
        sta (dst),y
        rts
positive
        ldx #32
total
        jsr position
        ldx #0
        jsr scorer_digit
        ldy #0
strip_zero
        lda (dst),y
        cmp #$f3
        bne total_done
        lda #$fd
        sta (dst),y
        iny
        cpy #3
        bcc strip_zero
total_done
        rts

; Evaluate from the chosen club's perspective even in an away fixture.
my_result
        ldx fixture_index
        lda fixture_home,x
        cmp season_team
        beq our_home
        lda fixture_away,x
        cmp season_team
        bne total_done
        lda result_away,x
        cmp result_home,x
        jmp decide
our_home
        lda result_home,x
        cmp result_away,x
decide
        beq tied
        bcc beaten
        lda #<won_text
        ldy #>won_text
        jmp save_result
tied
        lda #<draw_text
        ldy #>draw_text
        jmp save_result
beaten
        lda #<loss_text
        ldy #>loss_text
save_result
        sta summary_lo
        sty summary_hi
        jmp highlight
summary_lo dta 0
summary_hi dta 0
won_text dta c'VICTORY   3 POINTS',0
draw_text dta c'DRAW      1 POINT',0
loss_text dta c'DEFEAT    0 POINTS',0
final_scores dta c'FULL TIME',0
upcoming dta c'FIXTURES',0
next_header dta c'NEXT MATCH',0
; A valid last touch can identify the scorer. Never invent an own-goal name.
scorer_card
        ldx goal_side
        ldy home_team,x
        lda roster_lo,y
        sta $28
        lda roster_hi,y
        sta $29
        lda goal_credit
        cmp #12
        bcc scorer_steps
        sbc #11
scorer_steps
        tax
next_player
        clc
        lda $28
        adc #24
        sta $28
        bcc next_slot
        inc $29
next_slot
        dex
        bne next_player
        ldy #22
trim_name
        lda ($28),y
        cmp #' '
        bne name_end
        dey
        bne trim_name
name_end
        sty $2a
        tya
        sec
        sbc #22
        eor #$ff
        clc
        adc #1
        lsr
        sta $2b
        lda #0
        sta $2c
card_letter
        lda $2c
        sec
        sbc $2b
        bcc card_blank
        cmp $2a
        beq card_read
        bcs card_blank
card_read
        tay
        lda ($28),y
        jsr hud_char
        jmp card_write
card_blank
        ldx #37
card_write
        jsr hud_tile
        inc $2c
        lda $2c
        cmp #23
        bcc card_letter
        rts
        ert * > $7800
