; Single in-memory checkpoint. Keep the saved state separate from both screens.
.local savegame
boot_disk dta 0
valid   dta 0
record  = $bb40
        ert selected_plot-gold<>14
        ert dismiss_cycle-army_paid_lo<>10
.proc save
        ldx #13
?a      mva gold,x record,x
        dex
        bpl ?a
        ldx #10
?b      mva army_paid_lo,x record+14,x
        dex
        bpl ?b
        ldx #3
?c      mva region_wins,x record+25,x
        dex
        bpl ?c
        mva battle.encounter_seed record+29
        mva tavern.index record+30
        mva #1 valid
        rts
.endp
.proc load
        lda valid
        beq ?done
        ldx #13
?a      mva record,x gold,x
        dex
        bpl ?a
        ldx #10
?b      mva record+14,x army_paid_lo,x
        dex
        bpl ?b
        ldx #3
?c      mva record+25,x region_wins,x
        dex
        bpl ?c
        mva record+29 battle.encounter_seed
        mva record+30 tavern.index
        jsr capacity
?done   rts
.endp
.proc menu
        jsr clear_panel
        say 1 4 heading
        say 3 4 savekeys
        say 4 4 loadkeys
        say 6 4 cancel
        mva #255 CH
?release jsr wait_frame
        lda STRIG0
        beq ?release
        lda PORTA
        and #15
        cmp #15
        bne ?release
?loop   jsr wait_frame
        lda CH
        cmp #$3f
        beq ?save
        cmp #$3a
        beq ?load
        cmp #255
        bne ?done
        lda STRIG0
        beq ?done
        lda CONSOL
        and #2
        beq ?done
        lda PORTA
        and #15
        cmp #7
        beq ?load
        cmp #11
        bne ?loop
?save   jsr clear_panel
        jsr save
        say 6 4 saved
        jmp ?hold
?load   jsr clear_panel
        lda valid
        beq ?none
        jsr load
        say 6 4 loaded
        jmp ?hold
?none   say 6 4 missing
?hold   jsr dismiss_panel
?done   mva #255 CH
        mva #1 dirty
        rts
.endp
heading dta c'DOCK - RAM ONLY UNTIL RESET',0
savekeys dta c'LEFT  / A    SAVE GAME',0
loadkeys dta c'RIGHT / D    LOAD GAME',0
cancel  dta c'FIRE TO RETURN',0
saved   dta c'SAVED. FIRE TO RETURN',0
loaded  dta c'LOADED. FIRE TO RETURN',0
missing dta c'NO SAVE. FIRE TO RETURN',0
.endl
