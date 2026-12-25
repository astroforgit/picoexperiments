;==============================================================================
; Vertical blank and display list interrupts
;==============================================================================
.proc nmi
        bit NMIST
        bpl vbi
        pha
        txa
        pha
        ldx dli_i
        lda c_pf2,x
        pha
        lda c_pf1,x
        tax
        pla
        sta WSYNC
        sta COLPF2
        sta COLBK
        stx COLPF1
        inc dli_i
        pla
        tax
        pla
        rti
.endp

.proc vbi
        pha
        txa
        pha
        tya
        pha
        cld
        inc frames
        lda title_on
        beq ?game
        lda #<T_LIST
        sta DLISTL
        lda #>T_LIST
        sta DLISTH
        lda #$90                ; as in dance.asm, but the hero's hair
        sta COLBK
        lda red
        sta COLPF1
        sec
        sbc #HAIR_DARK
        sta COLPF0
        lda #$1E
        sta COLPF2
        lda #%00100010
        sta DMACTL
        jmp ?old
?game   lda swap
        beq ?same
        lda back                ; show the finished ring, draw the other one
        sta shown
        lda #%00111101          ; narrow, players, missiles, single line
        sta DMACTL
?same   lda #0                  ; every frame: after 240 lines ANTIC has not
        sta DLISTL              ; read the jump at the end of the list yet
        lda shown
        ora #>dlists
        sta DLISTH
        lda shown
        asl
        asl
        asl
        tax
        lda c_pf2,x
        ldy fade                ; the end: all colour fades into white
        beq ?colour
        tya
?colour sta COLPF2
        sta COLBK
        lda c_pf1,x
        ora fade
        sta COLPF1
        inx
        stx dli_i
        lda swap
        beq ?old
        jsr players
        lda back
        eor #1
        sta back
        lda #0
        sta swap
?old
        lda ntsc                ; NTSC: drop every sixth step to keep 50 Hz
        beq ?step
        dec ntsc6
        bpl ?step
        lda #5
        sta ntsc6
        bne ?done
?step   inc ticks
        jsr sound_tick
?done   pla
        tay
        pla
        tax
        pla
        rti
.endp
shown   dta 0

; Player memory for the frame that starts now.
.proc players
        ldx #1                  ; hair of the hero (P0) and the boss (P1)
?hair   ldy o_hy,x
        beq ?gone
        lda hair_page,x
        sta vp+1
        lda #0
        sta vp
        sta o_hy,x
        stx v0
        ldx #16
?wipe   sta (vp),y
        iny
        dex
        bne ?wipe
        ldx v0
?gone   dex
        bpl ?hair

        lda s_mode
        cmp o_mode
        beq ?same_mode
        jsr new_mode
        jmp ?layers
?same_mode
        cmp #0
        beq ?eyes
        jsr zone_scroll
        jmp ?layers
?eyes   jsr eyes
?layers
        ldx #1
?draw   ldy s_hy,x
        beq ?nohair
        tya
        sta o_hy,x
        lda hair_page,x
        sta vp+1
        lda #0
        sta vp
        lda s_hlo,x
        sta ?src+1
        lda s_hhi,x
        sta ?src+2
        lda s_hx,x
        sta HPOSP0,x
        stx v0
        ldx #0
?src    lda $FFFF,x
        sta (vp),y
        iny
        inx
        cpx #16
        bne ?src
        ldx v0
?nohair dex
        bpl ?draw
        ldx #1
?ropes  lda s_rx,x
        sta HPOSM0,x
        jsr rope
        dex
        bpl ?ropes
        rts
.endp
hair_page dta >PM0,>[PM0+$100]
rope_bits dta $02,$08           ; one colour clock of missile 0 and 1

; Vertical rope X: change only the lines that differ from the last frame.
.proc rope
        lda rope_bits,x
        sta v1
        eor #$FF
        sta v2
        lda s_ra,x
        sta v3
        lda s_rb,x
        sta v4
        lda o_ra,x
        cmp o_rb,x
        beq ?fresh
        cmp v4                  ; no common part: clear the old one
        bcs ?drop
        lda v3
        cmp o_rb,x
        bcc ?trim
?drop   ldy o_ra,x
?dropl  lda MISS,y
        and v2
        sta MISS,y
        iny
        tya
        cmp o_rb,x
        bne ?dropl
?fresh  lda v3
        sta o_ra,x
        sta o_rb,x
?trim   ldy o_ra,x
?a1     cpy v3
        beq ?end
        bcs ?a2
        lda MISS,y
        and v2
        sta MISS,y
        iny
        bne ?a1
?a2     dey
        lda MISS,y
        ora v1
        sta MISS,y
        cpy v3
        bne ?a2
?end    tya
        sta o_ra,x
        ldy o_rb,x
?b1     cpy v4
        beq ?set
        bcc ?b2
        dey
        lda MISS,y
        and v2
        sta MISS,y
        jmp ?b1
?b2     lda MISS,y
        ora v1
        sta MISS,y
        iny
        cpy v4
        bne ?b2
?set    tya
        sta o_rb,x
        rts
.endp

; Thwomp eyes in players 1-3, or the boss's hair (drawn by the caller).
.proc eyes
        ldx o_en
        beq ?clean
?old    dex
        lda o_ep,x
        clc
        adc #>PM0
        sta vp+1
        lda #0
        sta vp
        ldy o_ey,x
        stx v0
        ldx #6
?wipe   sta (vp),y
        iny
        dex
        bne ?wipe
        ldx v0
        bne ?old
?clean  lda s_en
        sta o_en
        beq ?done
        tax
?new    dex
        lda s_ep,x
        sta o_ep,x
        tay
        lda s_ex,y
        sta HPOSP0,y
        tya
        clc
        adc #>PM0
        sta vp+1
        lda #0
        sta vp
        lda s_ey,x
        sta o_ey,x
        stx v0
        lda s_ek,x
        beq ?awake
        ldy o_ey,x
        ldx #0
?act    lda eye_active+5,x
        sta (vp),y
        iny
        inx
        cpx #6
        bne ?act
        beq ?next
?awake  ldy o_ey,x
        ldx #0
?awk    lda eye_awake+5,x
        sta (vp),y
        iny
        inx
        cpx #6
        bne ?awk
?next   ldx v0
        bne ?new
?done   rts
.endp

; Players 1-3 change their job: fill all lines again.
.proc new_mode
        sta o_mode
        ldy #0
        tya
?wipe   sta PM0+$100,y
        sta PM0+$200,y
        sta PM0+$300,y
        iny
        bne ?wipe
        sta o_en
        sta o_hy+1
        lda o_mode
        bne ?zone
        sta SIZEP0+1
        sta SIZEP0+2
        sta SIZEP0+3
        lda red
        sta COLPM0+1
        sta COLPM0+2
        sta COLPM0+3
        lda cam+1               ; below the lava this player is the boss's hair
        cmp #>[2468+128]
        bcc ?noboss
        lda #$C6
        sta COLPM0+1
?noboss jmp eyes
?zone   lda #3
        sta SIZEP0+1
        sta SIZEP0+2
        sta SIZEP0+3
        ldx #PM_X
        ldy #$94                ; water
        lda o_mode
        cmp #1
        beq ?colour
        ldx #PM_X-2             ; lava, see tools/build.py
        ldy #$28
?colour stx HPOSP0+1
        sty COLPM0+1
        sty COLPM0+2
        sty COLPM0+3
        ldx #PM_X+32
        stx HPOSP0+2
        ldx #PM_X+64
        lda o_mode
        cmp #1
        beq ?third
        ldx #PM_X+66
?third  stx HPOSP0+3
        ldx back
        lda d_cam,x
        sta o_cam
        lda d_cam+2,x
        sta o_cam+1
        jsr zone_range
?run    stx v0
        ldy #VIEW_H             ; this run ends where the next one starts
        inx
        cpx v5
        bcs ?end
        jsr zone_line
        bcc ?end
        ldy #VIEW_H
?end    sty v1
        tya
        beq ?next
        ldx v0
        jsr zone_line
        bcs ?all
        jsr zone_fill
?next   ldx v0
        inx
        cpx v5
        bcc ?run
?all    rts
.endp

.proc zone_range                ; X first run, v5 end
        ldx #0
        lda #WATER_RUNS
        ldy o_mode
        cpy #1
        beq ?water
        ldx #WATER_RUNS
        lda #ZONE_RUNS
?water  sta v5
        rts
.endp

; Screen line of run X in A/Y for camera o_cam: carry set when it is below
; the view; lines above the view give 0.
.proc zone_line
        sec
        lda zone_lo,x
        sbc o_cam
        tay
        lda zone_hi,x
        sbc o_cam+1
        bmi ?above
        bne ?below
        cpy #VIEW_H
        rts
?above  ldy #0
        clc
        rts
?below  sec
        rts
.endp

.proc zone_fill                 ; run X from line Y up to line v1
        lda zone_p1,x
        sta ?a+1
        lda zone_p2,x
        sta ?b+1
        lda zone_p3,x
        sta ?c+1
?l
?a      lda #0
        sta PM0+$108,y
?b      lda #0
        sta PM0+$208,y
?c      lda #0
        sta PM0+$308,y
        iny
        cpy v1
        bcc ?l
        rts
.endp

; The camera moved by a few lines: only the lines next to each run's start
; change. A longer jump fills everything again.
.proc zone_scroll
        ldx back
        lda d_cam,x
        sta v3
        lda d_cam+2,x
        sta v4
        sec
        lda v3
        sbc o_cam
        sta v2                  ; signed movement
        lda v4
        sbc o_cam+1
        beq ?down
        cmp #$FF
        bne ?jump
        lda v2
        cmp #<-24
        bcs ?go
?jump   lda o_mode
        jmp new_mode
?down   lda v2
        beq ?waves
        cmp #25
        bcs ?jump
?go     jsr zone_range
?run    stx v0
        sec                     ; old line of this run
        lda zone_lo,x
        sbc o_cam
        sta v1
        lda zone_hi,x
        sbc o_cam+1
        sta vp
        ; new line = old line - movement
        lda v2
        bmi ?up
        ; camera down: lines [new, old) take this run, and the two ripple
        ; lines under the old start are made whole again
        clc
        adc #2
        sta lcnt
        sec
        lda v1
        sbc v2
        tay
        lda vp
        sbc #0
        jsr ?paint
        jmp ?next
?up     ; camera up: lines [old, new) take the run before
        eor #$FF
        clc
        adc #1
        sta lcnt
        ldy v1
        lda vp
        dex
        bmi ?next
        cpx #WATER_RUNS-1
        bne ?before
        lda o_mode
        cmp #2
        beq ?next
        lda vp
?before jsr ?paint
?next   ldx v0
        inx
        cpx v5
        bcc ?run
        lda v3
        sta o_cam
        lda v4
        sta o_cam+1
?waves  jmp waves

; lcnt lines from line A:Y with the bytes of run X
?paint  sta v1
        lda zone_p1,x
        sta ?pa+1
        lda zone_p2,x
        sta ?pb+1
        lda zone_p3,x
        sta ?pc+1
        ldx lcnt
?line   lda v1
        bne ?out
        cpy #VIEW_H
        bcs ?out
?pa     lda #0
        sta PM0+$108,y
?pb     lda #0
        sta PM0+$208,y
?pc     lda #0
        sta PM0+$308,y
?out    iny
        bne ?low
        inc v1
?low    dex
        bne ?line
        rts
.endp
lcnt    dta 0

; Ripples: the top three lines of the water or lava surface.
.proc waves
        lda o_mode
        cmp #1
        bne ?lava
        ldx #1                  ; run 0 is empty, run 1 starts at the surface
        jsr ?surface
        rts
?lava   ldx #WATER_RUNS+1
?each   lda zone_top,x
        beq ?next
        jsr ?surface
?next   inx
        cpx #ZONE_RUNS
        bcc ?each
        rts
?surface
        stx v0
        jsr zone_line
        bcs ?none
        cpy #0
        beq ?none
        cpy #VIEW_H-3
        bcs ?none
        lda frames
        lsr
        lsr
        lsr
        and #7
        tax
        lda wave_bits,x
        sta v1
        lda wave_bits+3,x
        sta v3
        ldx v0
        lda zone_p1,x
        and v1
        sta PM0+$108,y
        lda zone_p2,x
        and v1
        sta PM0+$208,y
        lda zone_p3,x
        and v1
        sta PM0+$308,y
        lda zone_p1,x
        and v3
        ora PM0+$108,y
        sta PM0+$109,y
        lda zone_p2,x
        and v3
        ora PM0+$208,y
        sta PM0+$209,y
        lda zone_p3,x
        and v3
        ora PM0+$308,y
        sta PM0+$309,y
?none   ldx v0
        rts
.endp
wave_bits dta $66,$CC,$99,$33,$66,$CC,$99,$33,$66,$CC,$99
