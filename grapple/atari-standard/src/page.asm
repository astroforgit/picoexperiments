;==============================================================================
; Dialogue box and the 8x15 font of the web game
;==============================================================================
.proc wait_shown
?w      lda swap
        bne ?w
        rts
.endp

; Hide everything until the next picture is ready. The display list keeps
; running: ANTIC may stay stuck when it is stopped in the middle of one.
.proc blank
        lda #%00111100
        sta DMACTL
        lda #0
        ldx #5                  ; players and the two ropes
?away   sta HPOSP0,x
        dex
        bpl ?away
        lda #$80                ; and set them all up again afterwards
        sta o_mode
        rts
.endp

; Character A at text_x (pixels) and text_y (ring line), in all three rings;
; replaces what was there and moves text_x on.
.proc putchar
        sta t0                  ; font + A*15
        lda #0
        sta t1
        ldx #4
?mul    asl t0
        rol t1
        dex
        bne ?mul
        ldy text_i
        lda t0
        lsr t1                  ; A back out of A*16
        ror
        lsr t1
        ror
        lsr t1
        ror
        lsr t1
        ror
        sta t2
        ldx #4
        lda #0
        sta t1
        lda t2
        sta t0
?again  asl t0
        rol t1
        dex
        bne ?again
        sec
        lda t0
        sbc t2
        sta p0
        lda t1
        sbc #0
        sta p0+1
        clc
        lda p0
        adc #<font
        sta p0
        lda p0+1
        adc #>font
        sta p0+1

        lda text_x
        clc
        adc #48
        tay
        lsr
        lsr
        lsr
        sta t3                  ; byte column
        tya
        and #7
        tax
        ora #>shift_r
        sta ?r+2
        txa
        ora #>shift_l
        sta ?l+2
        lda left_mask,x         ; pixels to replace in the left byte
        eor #$FF
        sta t4
        lda left_mask,x
        sta t5                  ; and what stays in the right one
        cpx #0
        bne ?both
        lda #$FF
        sta t5
?both   lda #0
        sta t6
?line   ldy t6
        lda (p0),y
        tay
?r      lda shift_r,y
        sta t0
?l      lda shift_l,y
        sta t1
        lda text_y
        clc
        adc t6
        tax
        lda linelo,x
        ora t3
        sta p2
        lda linehi,x
        ora #SCR0
        jsr ?put
        lda linehi,x
        ora #SCR1
        jsr ?put
        lda linehi,x
        ora #CLEAN
        jsr ?put
        inc t6
        lda t6
        cmp #15
        bcc ?line
        lda text_x
        clc
        adc #8
        sta text_x
        rts
?put    sta p2+1
        ldy #0
        lda (p2),y
        and t4
        ora t0
        sta (p2),y
        iny
        lda (p2),y
        and t5
        ora t1
        sta (p2),y
        rts
.endp

; Lines and frames. White box border from (t0,t1) to (t2,t3) in all rings.
.proc hline                     ; ring line X, pixels t0..t2
        lda t0
        pha
        lda t0
        lsr
        lsr
        lsr
        clc
        adc #6
        sta t5
        lda t2
        lsr
        lsr
        lsr
        clc
        adc #6
        sta t6
        lda linelo,x
        sta p2
        ldy #0
        jsr ?ring
        ldy #1
        jsr ?ring
        ldy #2
        jsr ?ring
        pla
        sta t0
        rts
?ring   lda linehi,x
        ora ring3,y
        sta p2+1
        stx t7
        ldy t5
        lda t0
        and #7
        tax
        lda left_mask,x
?l      cpy t6
        beq ?end
        ora (p2),y
        sta (p2),y
        lda #$FF
        iny
        bne ?l
?end    pha
        lda t2
        and #7
        tax
        pla
        and right_mask,x
        ora (p2),y
        sta (p2),y
        ldx t7
        rts
.endp
ring3   dta SCR0,SCR1,CLEAN

.proc dots                      ; ring line X, pixels t0 and t2
        lda t2
        pha
        lda t0
        sta t2
        jsr hline
        pla
        sta t2
        lda t0
        pha
        lda t2
        sta t0
        jsr hline
        pla
        sta t0
        rts
.endp

;------------------------------------------------------------------------------
; Dialogue box over the top 100 lines of the (standing) camera.
;------------------------------------------------------------------------------
.proc dialog_box
        ldy #97                 ; over the game...
        lda cam
        ldx page
        beq ?game
        ldy #221                ; ...or nearly the whole screen
        adc #8
?game   sta box_y
        sty box_h
        lda #0
        sta t4
?clear  lda box_y
        clc
        adc t4
        tax
        lda linelo,x
        sta p2
        ldy #2
?ring   lda linehi,x
        ora ring3,y
        sta p2+1
        sty t5
        ldy #25
        lda #0
?byte   sta (p2),y
        dey
        cpy #6
        bcs ?byte
        ldy t5
        dey
        bpl ?ring
        inc t4
        lda t4
        cmp box_h
        bcc ?clear
        lda #2
        sta t0
        lda #157
        sta t2
        lda box_y
        clc
        adc #2
        tax
        jsr hline
        lda box_y
        clc
        adc box_h
        sec
        sbc #1
        tax
        jsr hline
        lda #3
        sta t4
?side   lda box_y
        clc
        adc t4
        tax
        jsr ?dots
        inc t4
        ldx t4
        inx
        cpx box_h
        bcc ?side
        rts
?dots   lda t4
        pha
        jsr dots
        pla
        sta t4
        rts
.endp

; Say the string whose address is in A/X (low, high) and wait for a key.
.proc say
        sta s_text
        stx s_text+1
        jsr dialog_box
        lda s_text
        sta p1
        lda s_text+1
        sta p1+1
        lda #10
        sta text_x
        sta text_l
        lda box_y
        clc
        adc #8
        sta text_y
        lda #0
        sta text_i
?next   lda s_text
        sta p1
        lda s_text+1
        sta p1+1
        ldy text_i
        lda (p1),y
        cmp #255
        beq ?end
        cmp #254
        beq ?line
        jsr putchar
        lda text_i
        and #1
        bne ?quiet
        lda #SFX_speak
        sta fx_id
?quiet  jmp ?pause
?line   lda #10
        sta text_x
        lda text_y
        clc
        adc #15
        sta text_y
?pause  inc text_i
        lda say_fast
        bne ?next
        jsr say_tick            ; 0.05 s a character
        jsr say_tick
        jmp ?next
?end    lda #0
        sta say_fast
?wait   jsr one_tick
        jsr world_idle
        lda joynew
        beq ?wait
        lda #SFX_click
        sta fx_id
        rts
.endp
.proc say_tick
        jsr one_tick
        jsr world_idle
        lda joynew
        beq ?no
        lda #1
        sta say_fast
?no     rts
.endp
s_text  dta a(0)
say_fast dta 0

; Take the box away again.
.proc dialog_end
        lda cam
        sta p2
        lda cam+1
        sta p2+1
        lda #97
        sta lcount
        jmp background
.endp
