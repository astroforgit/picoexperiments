;==============================================================================
; Screen rings, sprites and display lists
;==============================================================================

; A = value, X = index loops: line addresses and the shift tables.
.proc make_tables
        ldx #0
?line   txa
        asl
        asl
        asl
        asl
        asl
        sta linelo,x
        txa
        lsr
        lsr
        lsr
        sta linehi,x
        inx
        bne ?line

        ldy #0                  ; k
?k      tya
        ora #>shift_r
        sta ?sr+2
        tya
        ora #>shift_l
        sta ?sl+2
        ldx #0
?v      stx t0
        lda #0
        sta t1
        sty t2
        cpy #0
        beq ?store
?shift  lsr t0
        ror t1
        dec t2
        bne ?shift
?store  lda t0
?sr     sta shift_r,x
        lda t1
?sl     sta shift_l,x
        inx
        bne ?v
        iny
        cpy #8
        bne ?k
        rts
.endp

.proc video_init
        lda #$0F                ; display lists: hi-res lines everywhere
        ldx #0
?dl     sta dlists,x
        sta dlists+$100,x
        inx
        bne ?dl
        lda #$FF
        ldx #5
?seg    sta d_seg,x
        dex
        bpl ?seg
        ldx #15
?dli    sta d_dli,x
        dex
        bpl ?dli
        lda #0
        sta d_end
        sta d_end+1
        sta DLISTL              ; an endless empty list until the first picture
        lda #$41
        sta dlists
        lda #>dlists
        sta dlists+2
        sta DLISTH
        lda #0
        sta dlists+1
        lda #>$0800
        sta PMBASE
        lda #3
        sta GRACTL
        lda #%00010001          ; players in front, missiles are a fifth player
        sta PRIOR
        lda #0
        sta SIZEM
        sta SIZEP0
        lda #$0E
        sta COLPF3
        lda red
        sta COLPM0
        jmp clear_rings
.endp

; All three rings to black.
.proc clear_rings
        lda #CLEAN
        ldx #$20
        jsr ?from
        jsr hide_picture        ; it was loaded where the next ring starts
screens
        lda #SCR0               ; only the two that are shown
        ldx #$40
?from   sta p0+1
        lda #0
        sta p0
        tay
?page   sta (p0),y
        iny
        bne ?page
        inc p0+1
        dex
        bne ?page
        sta r_n
        sta r_n+1
        rts
.endp

;------------------------------------------------------------------------------
; Draw lcount background lines from world line p2 into all three rings.
; Lines about to appear are outside both visible windows, so this is safe
; while the other ring is on screen.
;------------------------------------------------------------------------------
.proc background
?row    lda p2+1                ; rows + (Y/8)*2 holds the address of its cells
        sta t1
        lda p2
        lsr t1
        ror
        lsr t1
        ror
        and #$FE
        sta p0
        lda t1
        clc
        adc #>rows
        sta p0+1
        ldy #<rows
        lda (p0),y
        sta ?cells+1
        iny
        lda (p0),y
        sta ?cells+2

?line   lda p2
        tax
        and #7
        ora #>glyphs
        sta ?shape+2
        lda linelo,x
        ora #6                  ; the world is 20 bytes in a 32-byte line
        sta ?a+1
        sta ?b+1
        sta ?c+1
        lda linehi,x
        ora #SCR0
        sta ?a+2
        eor #SCR0^SCR1
        sta ?b+2
        lda linehi,x
        ora #CLEAN
        sta ?c+2
        ldy #19
?cells  ldx $FFFF,y
?shape  lda glyphs,x
?a      sta $4000,y
?b      sta $6000,y
?c      sta $8000,y
        dey
        bpl ?cells
        inc p2
        bne ?low
        inc p2+1
?low    dec lcount
        beq ?done
        lda p2
        and #7
        bne ?line
        jmp ?row
?done   rts
.endp

; Bring the rings from ccam to cam.
.proc scroll
        sec
        lda cam
        sbc ccam
        sta t0
        lda cam+1
        sbc ccam+1
        bmi ?up
        bne ?all
        lda t0
        beq ?done
        cmp #200
        bcs ?all
        sta lcount              ; down: lines ccam+240 .. cam+240
        clc
        lda ccam
        adc #VIEW_H
        sta p2
        lda ccam+1
        adc #0
        sta p2+1
        jsr background
        jmp ?keep
?up     cmp #$FF
        bne ?all
        lda t0
        cmp #56
        bcc ?all
        eor #$FF
        clc
        adc #1
        sta lcount
        lda cam
        sta p2
        lda cam+1
        sta p2+1
        jsr background
?keep   lda cam
        sta ccam
        lda cam+1
        sta ccam+1
?done   rts
?all    ; falls into the full redraw
.endp

.proc redraw_all                ; the whole view, with the screen dark
        jsr blank
        lda #0
        sta frames
        lda cam
        sta p2
        sta ccam
        lda cam+1
        sta p2+1
        sta ccam+1
        lda #VIEW_H
        sta lcount
        jsr background
        lda #0
        sta r_n
        sta r_n+1
        lda #$80
        sta o_mode              ; players 1-3 must be filled again
        rts
.endp

;------------------------------------------------------------------------------
; Rectangles
;------------------------------------------------------------------------------
; Remember lines A.. (t1 of them), byte column t2, width t3 for ring `back`.
.proc remember
        pha
        ldy back
        ldx r_n,y
        cpx #MAXRECT
        bcs ?full
        txa
        cpy #0
        beq ?first
        ora #MAXRECT
?first  tax
        pla
        sta r_line,x
        lda t1
        sta r_h,x
        lda t2
        sta r_col,x
        lda t3
        sta r_w,x
        lda r_n,y
        clc
        adc #1
        sta r_n,y
        rts
?full   pla
        rts
.endp

; Copy every remembered rectangle of ring `back` from the clean ring.
.proc restore
        ldy back
        lda r_n,y
        bne ?some
        rts
?some   sta t7
        lda #0
        sta r_n,y
        tya
        beq ?first
        lda #MAXRECT
?first  sta t6
?rect   ldx t6
        lda r_h,x
        sta t1
        lda r_line,x
        sta t0
        lda r_w,x
        cmp #3
        beq ?three
        sta t3
        clc
        adc r_col,x
        sec
        sbc #1
        sta t2                  ; last column
?line   ldx t0
        lda linelo,x
        sta p0
        sta p1
        lda linehi,x
        ora #CLEAN
        sta p1+1
        eor bufhi
        sta p0+1
        ldy t2
        ldx t3
?byte   lda (p1),y
        sta (p0),y
        dey
        dex
        bne ?byte
        inc t0
        dec t1
        bne ?line
        beq ?next
?three  ldy t0                  ; sprites: Y walks through a page of 8 lines
        lda linehi,y
        ora #CLEAN
        sta p1+1
        eor bufhi
        sta p0+1
        lda linelo,y
        ora r_col,x
        tay
        lda #0
        sta p0
        sta p1
        ldx t1
        clc
?line3  lda (p1),y
        sta (p0),y
        iny
        lda (p1),y
        sta (p0),y
        iny
        lda (p1),y
        sta (p0),y
        tya
        adc #30
        tay
        bcs ?page
?line3b dex
        bne ?line3
?next   inc t6
        dec t7
        beq ?done
        jmp ?rect
?done   rts
?page   inc p0+1
        inc p1+1
        lda p1+1
        and #$1F
        clc
        bne ?line3b
        lda p0+1                ; past the end of the ring
        sbc #$1F                ; carry is clear: minus $20
        sta p0+1
        lda p1+1
        sbc #$20
        sta p1+1
        clc
        bcc ?line3b
.endp

; Carry set when a sprite whose first line is oy can touch the view. The ring
; keeps 16 spare lines, so sprites up to 16 lines never need clipping.
.proc in_view
        sec
        lda oy
        sbc cam
        tax
        lda oy+1
        sbc cam+1
        beq ?below
        cmp #$FF
        bne ?no
        cpx #<-15
        rts
?below  cpx #VIEW_H
        bcs ?no
        sec
        rts
?no     clc
        rts
.endp

; OR a 16-pixel-wide shape at (p2) into ring `back`: left edge ox-8 world
; pixels, first line oy, t1 lines. X limits: ox 0..200.
.proc draw
        lda ox
        clc
        adc #40                 ; six side bytes, less half the width
        sta t0
        lsr
        lsr
        lsr
        sta t2
        lda #3
        sta t3
        lda oy
        jsr remember
        lda t0
        and #7
        ora #>shift_r
        sta ?r0+2
        sta ?r1+2
        eor #>shift_r^>shift_l
        sta ?l0+2
        sta ?l1+2
        lda p2
        sta ?s0+1
        sta ?s0b+1
        clc
        adc #1
        sta ?s1+1
        sta ?s1b+1
        lda p2+1
        sta ?s0+2
        sta ?s0b+2
        adc #0
        sta ?s1+2
        sta ?s1b+2
        lda t2
        sta ?c0+1
        clc
        adc #1
        sta ?c1+1
        adc #1
        sta ?c2+1
        ldx oy
        lda linelo,x
        sta p0
        lda linehi,x
        ora #CLEAN
        eor bufhi
        sta p0+1
        ldx #0
?line
?s0     ldy $FFFF,x
        beq ?left_empty
?r0     lda shift_r,y
?c0     ldy #0
        ora (p0),y
        sta (p0),y
?s0b    ldy $FFFF,x
?l0     lda shift_l,y
        sta t4
?s1     ldy $FFFF,x
?r1     lda shift_r,y
        ora t4
?c1     ldy #0
        ora (p0),y
        sta (p0),y
?s1b    ldy $FFFF,x
        beq ?right_empty
?l1     lda shift_l,y
?c2     ldy #0
        ora (p0),y
        sta (p0),y
?right_empty
        inx
        inx
        dec t1
        beq ?done
        lda p0
        clc
        adc #32
        sta p0
        bcc ?line
        inc p0+1
        lda p0+1
        and #$1F
        bne ?line
        lda p0+1                ; past the end of the ring
        sec
        sbc #$20
        sta p0+1
        jmp ?line
?left_empty
        sty t4
        beq ?s1
?done   rts
.endp

; The same for a mover, from shapes shifted beforehand: whole rooms are full
; of them.
.proc draw_mover
        lda #16
        sta t1
        lda ox
        clc
        adc #40
        sta t0
        lsr
        lsr
        lsr
        sta t2
        lda #3
        sta t3
        lda oy
        jsr remember
        lda t0
        and #7
        tax
        clc
        lda #<mover_shapes
        adc times48lo,x
        sta ?s0+1
        sta ?s1+1
        sta ?s2+1
        lda #>mover_shapes
        adc times48hi,x
        sta ?s0+2
        sta ?s1+2
        sta ?s2+2
        ldx oy
        lda linehi,x
        ora #CLEAN
        eor bufhi
        sta p0+1
        lda linelo,x
        ora t2
        tay
        lda #0
        sta p0
        tax
        clc
?line
?s0     lda $FFFF,x
        ora (p0),y
        sta (p0),y
        iny
        inx
?s1     lda $FFFF,x
        ora (p0),y
        sta (p0),y
        iny
        inx
?s2     lda $FFFF,x
        ora (p0),y
        sta (p0),y
        inx
        tya
        adc #30
        tay
        bcs ?page
?same   cpx #48
        bcc ?line
        rts
?page   inc p0+1
        lda p0+1
        and #$1F
        bne ?ok
        lda p0+1                ; past the end of the ring
        sec
        sbc #$20
        sta p0+1
?ok     clc
        bcc ?same
.endp
times48lo dta <0,<48,<96,<144,<192,<240,<288,<336
times48hi dta >0,>48,>96,>144,>192,>240,>288,>336

; Horizontal rope: two lines from world X t4 to t5 (t4 < t5) at line oy.
.proc draw_rope
        lda t5
        clc
        adc #48
        sta t5
        lda t4
        clc
        adc #48
        sta t4
        lsr
        lsr
        lsr
        sta t2
        lda t5
        lsr
        lsr
        lsr
        sec
        sbc t2
        sta t3
        inc t3
        lda #2
        sta t1
        lda oy
        jsr remember
        lda t4
        and #7
        tax
        lda left_mask,x
        sta t6
        lda t5
        and #7
        tax
        lda right_mask,x
        sta t7
        ldx oy
        jsr ?one
        ldx oy
        inx
?one    lda linelo,x
        sta p0
        lda linehi,x
        ora #CLEAN
        eor bufhi
        sta p0+1
        ldy t2
        ldx t3
        lda t6
        dex
        beq ?last
?run    ora (p0),y
        sta (p0),y
        iny
        lda #$FF
        dex
        bne ?run
?last   and t7
        ora (p0),y
        sta (p0),y
        rts
.endp
left_mask  dta $FF,$7F,$3F,$1F,$0F,$07,$03,$01
right_mask dta $80,$C0,$E0,$F0,$F8,$FC,$FE,$FF

;------------------------------------------------------------------------------
; Change 2x2 cells of the world: X/Y = column 0..18 and biased Y of the block,
; A = stamp number. Used for flags and for thwomps that stand still.
;------------------------------------------------------------------------------
.proc stamp                     ; ox = left pixel, oy = first line, A = stamp
        asl
        asl
        sta t5
        lda oy+1                ; address of the first cell
        sta t1
        lda oy
        lsr t1
        ror
        lsr t1
        ror
        and #$FE
        sta p1
        lda t1
        clc
        adc #>rows
        sta p1+1
        lda ox
        lsr
        lsr
        lsr
        ldy #<rows
        clc
        adc (p1),y
        sta p0
        iny
        lda (p1),y
        adc #0
        sta p0+1
        ldx t5
        ldy #0
        lda stamp_cells,x
        sta (p0),y
        iny
        lda stamp_cells+1,x
        sta (p0),y
        ldy #20
        lda stamp_cells+2,x
        sta (p0),y
        iny
        lda stamp_cells+3,x
        sta (p0),y

        ; Redraw the 16 lines that the rings hold now, in the clean ring.
        lda #16
        sta t6
        lda ox
        lsr
        lsr
        lsr
        clc
        adc #6
        sta t7
        lda oy
        sta p2
        lda oy+1
        sta p2+1
?line   sec
        lda p2
        sbc ccam
        tay
        lda p2+1
        sbc ccam+1
        bne ?skip
        cpy #VIEW_H
        bcs ?skip
        lda p2
        and #7
        ora #>glyphs
        sta ?g0+2
        sta ?g1+2
        ldx p2
        lda linelo,x
        ora t7
        sta p1
        lda linehi,x
        ora #CLEAN
        sta p1+1
        ldx t5
        lda p2                  ; second cell row?
        eor oy
        and #8
        beq ?top
        inx
        inx
?top    ldy stamp_cells,x
?g0     lda glyphs,y
        ldy #0
        sta (p1),y
        ldy stamp_cells+1,x
?g1     lda glyphs,y
        ldy #1
        sta (p1),y
?skip   inc p2
        bne ?low
        inc p2+1
?low    dec t6
        bne ?line

        ; Both screen rings pick the block up when they are drawn next.
        lda #16
        sta t1
        lda t7
        sta t2
        lda #2
        sta t3
        jsr ?both
        lda back
        eor #1
        sta back
        jsr ?both
        lda back
        eor #1
        sta back
        rts
?both   lda oy
        jmp remember
.endp

;------------------------------------------------------------------------------
; Display list for ring `back` at camera cam, then ask the VBI to show it.
;------------------------------------------------------------------------------
.proc present
        lda back
        ora #>dlists
        sta p0+1
        lda #0
        sta p0
        ldx back                ; undo the previous patches of this list
        lda x3,x
        tax
        lda #3
        sta t0
?undo   ldy d_seg,x
        cpy #$FF
        beq ?undone
        lda #$0F
        sta (p0),y
        iny
        sta (p0),y
        iny
        sta (p0),y
?undone inx
        dec t0
        bne ?undo
        ldx back
        ldy d_end,x
        lda #$0F
        sta (p0),y
        iny
        sta (p0),y
        iny
        sta (p0),y
        lda back
        asl
        asl
        asl
        sta t6                  ; 8 colour slots per ring
        tax
        ldy #8
?undli  sty t0
        ldy d_dli,x
        cpy #$FF
        beq ?nodli
        lda (p0),y
        and #$7F
        sta (p0),y
        lda #$FF
        sta d_dli,x
?nodli  inx
        ldy t0
        dey
        bne ?undli

        ; Segments: ANTIC cannot count across a 4K line, and the ring wraps.
        lda cam
        sta t4                  ; ring line of the segment
        lda #0
        sta t1                  ; screen line
        sta t2                  ; list position
        sta t3                  ; segment
        ldx back
        lda x3,x
        sta t5
?seg    ldx t5
        lda t2
        sta d_seg,x
        ldx t3
        lda t1
        sta seg_start,x
        ldy t2
        lda #$4F
        sta (p0),y
        iny
        ldx t4
        lda linelo,x
        sta (p0),y
        iny
        ldx back
        lda ringhi,x
        ldx t4
        ora linehi,x
        sta (p0),y
        ; lines up to the next multiple of 128
        lda t4
        ora #$7F
        sec
        sbc t4
        clc
        adc #1                  ; 1..128
        sta t0
        clc
        adc t1
        bcs ?last
        cmp #VIEW_H
        bcs ?last
        sta t1
        lda t0
        clc
        adc t2
        adc #2
        sta t2
        lda t4
        clc
        adc t0
        sta t4
        inc t5
        inc t3
        jmp ?seg
?last   inc t3
        ldx t3
        lda #$FF
        cpx #3
        bcs ?all_set
        inc t5
        ldx t5
        sta d_seg,x
        ldx t3
        sta seg_start,x
        inx
        cpx #3
        bcs ?all_set
        sta seg_start,x
        ldx t5
        sta d_seg+1,x
?all_set
        lda t3                  ; end: 240 lines and 2 extra bytes per LMS
        asl
        clc
        adc #VIEW_H
        tay
        ldx back
        sta d_end,x
        lda #$41
        sta (p0),y
        iny
        lda #0
        sta (p0),y
        iny
        lda p0+1
        sta (p0),y

        lda cam
        sta d_cam,x
        lda cam+1
        sta d_cam+2,x
        jsr depth_colours
        lda #1
        sta swap
        rts
.endp
x3      dta 0,3
ringhi  dta SCR0,SCR1
seg_start dta 0,0,0

; Fill the colour slots of this ring and set the DLI bits. The wall tint of
; src/depthFilter.ts becomes the hue of the hi-res background.
.proc depth_colours
        ldy #DEPTHS-1           ; last band that starts at or above the view
?find   lda depth_lo,y
        cmp cam
        lda depth_hi,y
        sbc cam+1
        bcc ?found
        dey
        bne ?find
?found  ldx t6
        jsr ?colour
?more   iny
        cpy #DEPTHS
        bcs ?done
        sec
        lda depth_lo,y
        sbc cam
        sta t0
        lda depth_hi,y
        sbc cam+1
        bne ?done
        lda t0
        beq ?same
        cmp #VIEW_H
        bcs ?done
        sty t7
        sec
        sbc #1                  ; interrupt on the line above
        sta t0
        ldy #0
        ldx #0
?which  lda seg_start,x
        cmp t0
        beq ?exact
        bcs ?counted
        iny                     ; that segment's LMS bytes are behind us
        inx
        cpx #3
        bcc ?which
?counted
        tya
        asl
        clc
        adc t0
        jmp ?mark
?exact  tya
        asl
        clc
        adc t0
?mark   tay
        lda (p0),y
        ora #$80
        sta (p0),y
        ldx t6
        tya
        sta d_dli,x
        inc t6
        ldx t6
        ldy t7
        jsr ?colour
        jmp ?more
?same   ldx t6
        jsr ?colour
        jmp ?more
?colour lda depth_pf2,y
        sta c_pf2,x
        lda depth_pf1,y
        sta c_pf1,x
?done   rts
.endp

; Biased Y where each tint starts.
DEPTHS = 13
depth_lo dta <0,<308,<548,<568,<1244,<1260,<1276,<1844,<1860,<1876,<3336,<3352,<3368
depth_hi dta >0,>308,>548,>568,>1244,>1260,>1276,>1844,>1860,>1876,>3336,>3352,>3368
; The chosen caves hue is nearly black at brightness 0 with tan lines, like the caves of the web game.
; PAL and NTSC number the other hues differently.
depth_pf2 dta $00,$00,$E0,$E0,$E0,$00,$90,$90,$00,$00,$00,$D0,$C0
depth_pf1 dta $0E,$0E,$0C,$0C,$0C,$0A,$0C,$0C,$0C,$0C,$0C,$0C,$0C
depth_ntsc dta $00,$00,$20,$20,$20,$00,$90,$90,$00,$00,$00,$D0,$C0
