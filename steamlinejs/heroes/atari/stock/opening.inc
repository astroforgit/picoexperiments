; One-use opening screen. Returning to the game frees both pages for play.
.local opening
.proc show
        mva #0 dirty
        mva #$84 COLOR2
        mwa #opening_list SDLSTL
        lda panel
        beq ?menu
        ldx #8
        cmp #1
        beq ?rows
        ldx #13
?rows   stx lines
        inx
        stx lines+1
        inx
        stx lines+2
        inx
        stx lines+3
        mva #12 lines+4
        jmp ?draw
?menu   mva #0 lines
        ldx difficulty
        inx
        stx lines+1
        mva #4 lines+2
        mva #5 lines+3
        ldx #6
        lda sfx.enabled
        bne ?on
        inx
?on     stx lines+4
?draw   mva #0 row
?next   ldx row
        mva destinations,x dst
        mva destinations+5,x dst+1
        ldy lines,x
        lda starts,y
        sta index
        lda #$ff
        ldy panel
        bne ?plain
        cpx choice
        bne ?plain
        lda #$55
?plain  sta bright
        jsr rule
        mva #5 count
?scan   ldy #14
        lda index
        clc
        adc #14
        tax
?char   lda words,x
        clc
        adc #5
        sec
        sbc count
        stx saved
        tax
        lda font,x
        sta (dst),y
        ldx saved
        dex
        dey
        bpl ?char
        ldy #15
        lda bright
        and #$c0
        sta (dst),y
        jsr side
        jsr advance
        dec count
        bne ?scan
        jsr rule
        inc row
        lda row
        cmp #5
        bne ?next
        rts
rule    ldy #14
        lda bright
?bar    sta (dst),y
        dey
        bpl ?bar
        ldy #15
        and #$c0
        sta (dst),y
        jsr side
        jmp advance
side    lda dst
        bne ?low
        dec dst+1
?low    dec dst
        ldy #0
        lda bright
        and #3
        sta (dst),y
        inc dst
        bne ?done
        inc dst+1
?done   rts
.endp
choice dta 0
panel  dta 0
row    dta 0
lines  :5 dta 0
index  dta 0
bright dta 0
count  dta 0
saved  dta 0
starts :17 dta [#*15]
destinations :5 dta <[$b000+12+#*320]
        :5 dta >[$b000+12+#*320]

.proc input
        lda CH
        ldx #255
        stx CH
        cmp #$0c
        beq ?confirm
        cmp #$21
        beq ?confirm
        cmp #$1c
        beq ?back
        cmp #$2e
        beq ?up
        cmp #$3e
        beq ?down
        cmp #$3a
        beq ?right
        cmp #$3f
        beq ?left
        lda STRIG0
        lsr
        bcc ?fire
        mva #0 latch
        lda PORTA
        and #15
        cmp held
        beq ?done
        sta held
        cmp #14
        beq ?up
        cmp #13
        beq ?down
        cmp #7
        beq ?right
        cmp #11
        beq ?left
?done   rts
?fire   lda latch
        bne ?done
        inc latch
?confirm lda panel
        bne ?back
        lda choice
        jeq ?start
        cmp #1
        beq ?level
        cmp #4
        beq ?audio
        sec
        sbc #1
        sta panel
        jmp ?refresh
?back   mva #0 panel
        jmp ?refresh
?right  jmp ?level
?left   jmp ?prev
?up     lda panel
        bne ?done
        lda choice
        bne ?less
        mva #5 choice
?less   dec choice
        jmp ?refresh
?down   lda panel
        bne ?done
        inc choice
        lda choice
        cmp #5
        bcc ?refresh
        mva #0 choice
        jmp ?refresh
?audio  jsr sfx.toggle
        jmp ?refresh
?prev   lda panel
        bne ?done
        inc difficulty
?level  lda panel
        bne ?done
        inc difficulty
        lda difficulty
        cmp #3
        bcc ?refresh
        sbc #3
        sta difficulty
?refresh mva #1 dirty
        rts
?start  mva #0 SDMCTL
        jsr wait_frame
        jsr new_city
        mva #0 intro
        mva #1 action_latched
        rts
latch   dta 0
held    dta 15
.endp
font    ins 'build/menu-font.bin'
words   ins 'build/menu-rows.bin'
.endl
