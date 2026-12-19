; Running under the normal RAM mapping. Never read TRIG0 for pit entry.
requestpit
        lda pitwindow
        beq readservice
        dec pitwindow
readservice
        lda PORTA
        and #15
        cmp #13
        beq requested
        lda $d20f            ; POKEY SKSTAT, key down (active low)
        and #4
        bne released
        lda $d209            ; KBCODE: Space, ignore modifiers
        and #63
        cmp #$21
        beq requested
released lda #0
        rts
requested lda #1
        rts
; Free service is available for about three seconds after a flying fill.
flyingfill
        lda fullfuel
        sta fuel
        lda #75
        sta pitwindow
        rts
optionalpit
        lda pitwindow
        beq roadsidepit
        lda #1
        jmp parkpit
roadsidepit jmp fieldstop
; The XE bank tracks repeated fast rival contacts.
scrape  jsr bump
        lda #$ff
        sta lastpart
        .ifndef xe
        lda level
        cmp #2
        bcc rub
        lda speed
        cmp #44
        bcc rub
        .endif
        jsr impact
rub     lda #12
        sta hurt
        lda speed
        lsr
        lsr
        lsr
        sta prev
        lda speed
        sec
        sbc prev
        sta speed
        rts
; Called from stock manager and menu paths. Do not select RETIRE automatically.
pitfocus
        lda page
        cmp #4
        bne focusdone
        lda free
        bne focusdamage
        lda fuel
        beq focusfuel
        lda critical
        beq focusdone
        jmp focusdamage
focusfuel ldx #6
        bne focusrow
focusdamage
        ldx #5
findbroken lda damage,x
        cmp #9
        bcs focusrow
        dex
        bpl findbroken
        ldx #9
focusrow stx choice
focusdone rts
