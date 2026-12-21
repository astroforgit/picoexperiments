; Runs from the season bank while MEMAC-A contains the renderer.
; The renderer has saved $20-$2d. Never alter the gameplay character ring.
        org $7c00
hud
        lda back
        jsr hud_target
        ; Names only change on entry, scores only after a goal.
        lda first
        bne redraw_teams
        lda $010e
        cmp prev_home
        bne redraw_teams
        lda $010f
        cmp prev_away
        beq cached_teams
redraw_teams
        lda $010e
        sta prev_home
        lda $010f
        sta prev_away
        lda #<($7200+5*21)
        sta dst
        lda #>($7200+5*21)
        sta dst+1
        jsr hud_teams
        jmp hud_clock
cached_teams
        lda #<($7200+28*21)
        sta dst
        lda #>($7200+28*21)
        sta dst+1
        lda #12
        sta $25
        bne hud_clock
prev_home dta $ff
prev_away dta $ff
hud_teams
        ldx #8
        lda league_match
        beq hud_home
        ldx home_team
hud_home
        jsr hud_club
        lda $010e
        jsr score_digits
        ldx #79
        jsr hud_tile
        lda $010f
        jsr score_digits
        ldx #9
        lda league_match
        beq hud_away
        ldx away_team
hud_away
        jmp hud_club
hud_clock
        lda $e7f6
        jsr clock_digits
        ldx #38
        jsr hud_tile
        lda $e7f5
        cmp #60
        bcc seconds_ok
        lda #0
seconds_ok
        jsr clock_digits
        lda #0
        sta hud_last
        sta $27
        sta stats_shown
        ldx $974d
        cpx #32
        bcs hud_start
        jsr select_notice
        cmp #255
        beq hud_start
        cpx #0
        bne event_ready
        ldx $011d
        beq event_ready
        ldx goal_banner
        beq event_ready
        lda #12
event_ready
        cmp #12
        beq show_card
        cmp #60
        beq show_card
        cmp #72
        bne small_event
show_card
        sta $27
        jmp hud_start
small_event
        sta $24
        lda #8
        sta hud_last
        lda $24
        cmp prev_event
        beq hud_start
        sta prev_event
        jsr card_marker
        lda dst
        clc
        adc #42
        sta dst
        bcc event_draw
        inc dst+1
event_draw
        ldx $24
        cpx #108
        bcc basic_notice
        lda more_events-108,x
        jmp notice_char
basic_notice
        lda events,x
notice_char
        jsr hud_char
        txa
        clc
        adc #40
        tax
        jsr hud_tile
        inc $24
        dec $25
        bne event_draw
        jmp hud_start
prev_event dta $ff
hud_start
        lda $974d
        cmp #25
        beq stats_check
        cmp #26
        bne normal_hud
stats_check
        ldx $e565
        cpx #2
        beq draw_facts
normal_hud
        lda $27
        bne with_card
        inc ribbon_pending
        rts
draw_facts
        sta stats_shown
        jsr draw_strip
        ; The trampoline is resident, as swapping MEMAC-B unmaps us.
        jmp facts_bridge
with_card
        jsr draw_strip
        jmp match_card
draw_strip
        jsr BLIT_WAIT
        ldx #0
        ldy #$b2
        lda #7
        jmp BLIT_AT
hud_club
        lda club_offsets,x
        sta $24
        lda #9
        sta $25
club_char
        ldx $24
        lda clubs,x
        jsr hud_char
        jsr hud_tile
        inc $24
        dec $25
        bne club_char
        lda #12
        sta $25
        rts
hud_char
        cmp #' '
        bne hud_letter
        ldx #37
        rts
hud_letter
        cmp #'2'
        bne alpha_glyph
        ldx #29
        rts
alpha_glyph
        sec
        sbc #64
        tax
        rts
score_digits
        ldx #67
        bne hud_number
clock_digits
        ldx #27
hud_number
        stx $26
        cmp #100
        bcc hud_tens
        lda #0
hud_tens
        cmp #10
        bcc hud_ones
        sbc #10
        inx
        bne hud_tens
hud_ones
        pha
        jsr hud_tile
        pla
        clc
        adc $26
        tax
hud_tile
        ldy #1
        lda HUD_MID,x
        sta (dst),y
        lda HUD_BITS,x
        pha
        ror
        ror
        ror
        and #$c0
        dey
        sta (dst),y
        pla
        lsr
        lsr
        ldy #2
        sta (dst),y
        lda dst
        clc
        adc #21
        sta dst
        bcc hud_done
        inc dst+1
hud_done
        rts
club_offsets dta 0,9,18,27,36,45,54,63,72,81
clubs   dta c'ATARI FC ',c'SID UTD  ',c'AMIGA    ',c'SPECTRUM '
        dta c'CPC CITY ',c'BBC OWLS ',c'APPLE II ',c'IBM UTD  '
        dta c'HOME     ',c'AWAY     '
        icl '../gen/hud-target.asm'

; The text menu is off screen. Stage a fresh 47-block list there.
match_card
        jsr BLIT_WAIT
        ldx #<($b200+47*21)
        ldy #>($b200+47*21)
        lda #7
        jsr BLIT_AT
        jsr BLIT_WAIT
        lda #0
        sta dst
        lda #$78
        sta dst+1
        ldx #47
        ldy #8
card_bank
        lda back
        sta (dst),y
        clc
        lda dst
        adc #21
        sta dst
        bcc card_next
        inc dst+1
card_next
        dex
        bne card_bank
        lda #84
        sta dst
        lda #$78
        sta dst+1
        ldx #0
        lda $27
        cmp #12
        beq card_title
        ldx #9
        cmp #60
        beq card_title
        ldx #18
card_title
        stx $24
        lda #9
        sta $25
title_next
        ldx $24
        lda card_titles,x
        jsr hud_char
        txa
        clc
        adc #40
        tax
        jsr hud_tile
        inc $24
        dec $25
        bne title_next
        lda $27
        cmp #12
        beq goal_details
        jsr hud_teams
        lda $019b
        jsr clock_digits
        ldx #0
        jsr label_seven
        lda $019c
        jsr clock_digits
card_draw
        ldx #0
        ldy #$b8
        lda #7
        jmp BLIT_AT
card_titles dta c'  GOAL   ',c'HALF TIME',c'FULL TIME'
label_seven
        stx $24
        lda #7
        sta $25
label_next
        ldx $24
        lda labels,x
        jsr hud_char
        jsr hud_tile
        inc $24
        dec $25
        bne label_next
        rts
labels dta c'CORNERS',c'MINUTE '
goal_details
        lda league_match
        beq goal_teams
        lda goal_credit
        beq goal_teams
        ; The normal row has separate team and score columns.
        ; Reposition its 23 glyphs on a continuous eight-pixel grid.
        lda dst
        pha
        lda dst+1
        pha
        ldx #23
        lda #<(98*320+69)
name_grid
        ldy #6
        sta (dst),y
        pha
        iny
        cmp #<(98*320+69)
        lda #>(98*320+69)
        bcs name_high
        clc
        adc #1
name_high
        sta (dst),y
        clc
        lda dst
        adc #21
        sta dst
        bcc name_node
        inc dst+1
name_node
        pla
        clc
        adc #8
        dex
        bne name_grid
        pla
        sta dst+1
        pla
        sta dst
        jsr scorer_card
        jmp goal_time
goal_teams
        jsr hud_teams
goal_time
        ldx #37
        jsr hud_tile
        ldx #37
        jsr hud_tile
        ldx #7
        jsr label_seven
        lda $e7f6
        jsr clock_digits
        jmp card_draw
        ert * > $8000
