; VRAM $1FA00-$1FFFF, after the visible pixels of framebuffer 1.
; Entered through the resident bridge with the renderer in MEMAC-A.
        icl 'vars.asm'
        icl '../gen/rt-labels.asm'
        org $7a00
facts
        lda back
        :9 sta $7d08+#*21
        ldx #0
        ldy #$fd
        lda #1
        jsr BLIT_AT
        lda #0
        sta line
        sta label_pos
next_row
        jsr BLIT_WAIT
        lda #0
        sta $20
        lda #$7e
        sta $21
        lda #73
        sta xlow
        lda line
        asl
        asl
        asl
        asl
        sec
        sbc line
        clc
        adc #50
        sta xhigh
        lda #0
        sta theme
        ldx line
        beq heading
        cpx #9
        beq footer
        dex
        jsr get_pair
        lda #63
        sta xlow
        lda left
        jsr number
        lda #97
        sta xlow
        lda #16
        sta count
        jsr print_label
        lda #233
        sta xlow
        lda right
        jsr number
        jmp draw_row
heading
        ldx #0
        lda stats_shown
        cmp #25
        beq title
        ldx #22
        bne title
footer
        ldx #44
title
        lda #40
        sta theme
        lda #22
        sta count
        stx label_pos
        jsr print_label
        lda #66
        sta label_pos
draw_row
        ldx #0
        ldy #$fe
        lda #1
        jsr BLIT_AT
        inc line
        lda line
        cmp #10
        jcc next_row
        rts

; The engine computed the percentages at the original match-facts
; transition. All remaining counters are contiguous home/away pairs.
get_pair
        lda counter_lo,x
        sta $22
        lda counter_hi,x
        sta $23
        ldy #0
        lda ($22),y
        sta left
        iny
        lda ($22),y
        sta right
        rts
counter_lo dta $0e,$09,$a5,$a7,$9b,$9d,$a1,$a3
counter_hi dta 1,$bb,1,1,1,1,1,1

number
        ldx #27
hundreds
        cmp #100
        bcc hundreds_done
        sbc #100
        inx
        bne hundreds
hundreds_done
        pha
        stx leading
        cpx #27
        bne emit_hundred
        ldx #37
emit_hundred
        jsr glyph
        pla
        ldx #27
tens
        cmp #10
        bcc tens_done
        sbc #10
        inx
        bne tens
tens_done
        pha
        cpx #27
        bne emit_ten
        cpx leading
        bne emit_ten
        ldx #37
emit_ten
        jsr glyph
        pla
        clc
        adc #27
        tax
        jmp glyph
print_label
        ldx label_pos
        lda strings,x
        inc label_pos
        cmp #' '
        bne letter
        lda #37
        bne add_theme
letter
        sec
        sbc #64
add_theme
        clc
        adc theme
        tax
        jsr glyph
        dec count
        bne print_label
        rts
glyph
        lda HUD_BITS,x
        pha
        ror
        ror
        ror
        and #$c0
        ldy #0
        sta ($20),y
        iny
        lda HUD_MID,x
        sta ($20),y
        iny
        pla
        lsr
        lsr
        sta ($20),y
        ldy #6
        lda xlow
        sta ($20),y
        iny
        lda xhigh
        sta ($20),y
        iny
        lda back
        sta ($20),y
        clc
        lda xlow
        adc #8
        sta xlow
        lda $20
        clc
        adc #21
        sta $20
        bcc done
        inc $21
done    rts
line dta 0
count dta 0
theme dta 0
leading dta 0
label_pos dta 0
left dta 0
right dta 0
xlow dta 0
xhigh dta 0
strings dta c'      HALF TIME       ',c'      FULL TIME       ',c'   FIRE TO CONTINUE   '
        dta c'     GOALS      ',c' POSSESSION PCT ',c'     SHOTS      ',c'   ON TARGET    '
        dta c'    CORNERS     ',c'     FOULS      ',c'    BOOKINGS    ',c'    SENT OFF    '
        ert * <> strings+194
        ert * > $7d00
