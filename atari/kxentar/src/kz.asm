; KZ picture decoder (format: tools/kz/kz.c).  Lives in the RAM under the
; OS at $FC00 (its own segment, above the script call frames, which end at
; $FBFF): the pictures' data shares the cartridge window with the
; overlays, and the main program is full.
;
; The rows of a picture (wb bytes each, SCRW apart on the page) come
; compressed as one stream.  Literals are written through the MEMAC window.
; A match is cut where the destination or the source row ends; a piece
; whose source is in the window too (and that ends before the window's
; end) is copied by the CPU, forwards, so a short offset repeats a pattern
; as LZ wants; else by the blitter (overlapping itself: offset 1 as a fill,
; else `offset` bytes a blit).
;
; kz_pic: va = the first row's address, wb at pic_hd+3, the stream open
; (srp / srbank) after the header -> C = 0

; (zero page: kz_bb .. kz_off, src/equ.asm)

        .macro getb             ; next stream byte -> A
        ldy #0
        lda (srp),y
        inc srp
        bne *+5
        jsr kz_pg
        .endm

kz_pic  ldx #2
zkp_r   lda va0,x
        sta kz_rw,x
        dex
        bpl zkp_r
        lda pic_hd+3
        sta kz_wb
        sta kz_rem
        lda pic_hd+4
        sta kz_wb+1
        sta kz_rem+1
        sec
        lda #<SCRW
        sbc kz_wb
        sta kz_k
        lda #>SCRW
        sbc kz_wb+1
        sta kz_k+1
        lda #0
        sta kz_col
        sta kz_col+1
        sta kz_dc+1
        sta t0
        lda #1
        sta kz_dc
        sta kz_sk
        lda #$80
        sta kz_bb
        jsr kz_dv
zkz_lit jsr kz_gam              ; literals
zkl_l   getb
        ldx kz_sk
        beq zkl_w
        pha
        jsr kz_vs
        pla
zkl_w   ldy #0
        sta (vp),y
        inc vp
        bne zkl_1
        inc vp+1
        bpl zkl_1               ; ($8000: the window's end)
        jsr vnext
zkl_1   inc kz_col
        bne *+5
        inc kz_col+1
        lda kz_rem
        bne *+4
        dec kz_rem+1
        dec kz_rem
        lda kz_rem
        ora kz_rem+1
        bne *+5
        jsr kz_row
        lda kz_g
        bne *+4
        dec kz_g+1
        dec kz_g
        lda kz_g
        ora kz_g+1
        bne zkl_l
        jsr kz_bit
        bcs zkz_new
        jsr kz_gam              ; match at the last offset
        jsr kz_cp
zkz_aft jsr kz_bit
        bcc zkz_lit
zkz_new jsr kz_gam              ; new offset: rows + 1, columns
        lda kz_g+1
        beq zkn_1
        clc                     ; 256: the end
        rts
zkn_1   ldx kz_g
        dex
        stx t0
        getb
        sta kz_dc
        lda #0
        sta kz_dc+1
        lda kz_wb+1             ; (rows over 256 bytes: one more bit)
        beq zkn_2
        jsr kz_bit
        rol kz_dc+1
zkn_2   jsr kz_dv
        jsr kz_gam              ; length - 1
        inc kz_g
        bne *+4
        inc kz_g+1
        jsr kz_cp
        jmp zkz_aft

; the stream ran off a page (A kept)
kz_pg   pha
        inc srp+1
        lda srp+1
        .ifdef INTRO
        cmp #>MEMW              ; (the intro's buffer: $4000-$6FFF, then
        bne zpg_x               ; $8000-$BFFF)
        lda #$80
        sta srp+1
        .else
        cmp #$bf
        bne zpg_x
        lda #$80
        sta srp+1
        inc srbank
        lda srbank
        sta cbank
        sta CARTSEL
        .endif
zpg_x   pla
        rts

; next bit -> C
kz_bit  asl kz_bb
        bne zkb_x
        getb
        sec
        rol
        sta kz_bb
zkb_x   rts

; gamma -> kz_g
kz_gam  lda #1
        sta kz_g
        lda #0
        sta kz_g+1
        tax
zkg_z   asl kz_bb
        bne zkg_a
        getb
        sec
        rol
        sta kz_bb
zkg_a   bcs zkg_r
        inx
        bne zkg_z
zkg_r   dex
        bmi zkb_x
        asl kz_bb
        bne zkg_b
        getb
        sec
        rol
        sta kz_bb
zkg_b   rol kz_g
        rol kz_g+1
        jmp zkg_r

; the next row
kz_row  lda kz_wb
        sta kz_rem
        lda kz_wb+1
        sta kz_rem+1
        lda #0
        sta kz_col
        sta kz_col+1
        clc
        lda kz_rw
        adc #<SCRW
        sta kz_rw
        lda kz_rw+1
        adc #>SCRW
        sta kz_rw+1
        bcc *+5
        inc kz_rw+2
        lda #1
        sta kz_sk
        rts

; t2:t3 = column (wb - rem)
kz_colm lda kz_col
        sta t2
        lda kz_col+1
        sta t3
        rts

; va = row + column, window there
kz_vs   jsr kz_colm
        clc
        lda kz_rw
        adc t2
        sta va0
        lda kz_rw+1
        adc t3
        sta va1
        lda kz_rw+2
        adc #0
        sta va2
        lda #0
        sta kz_sk
        jmp vseek

; t0 = rows back (dr), kz_dc = columns back -> kz_d1 = dr * SCRW + dc
; (source column at or before the destination's), kz_d2 = kz_d1 + SCRW -
; wb (source column past it: one row more), kz_off = the offset when dr =
; 0 (else $FFFF: a match never overlaps itself then)
kz_dv   lda #$ff
        sta kz_off
        sta kz_off+1
        lda t0
        bne zkd_x
        lda kz_dc
        sta kz_off
        lda kz_dc+1
        sta kz_off+1
zkd_x   lda t0                  ; dr * 320 = dr * 256 + dr * 64
        sta kz_d1+1
        lda #0
        sta kz_d1
        lsr t0
        ror kz_d1
        lsr t0
        ror kz_d1
        clc
        lda kz_d1+1
        adc t0
        sta kz_d1+1
        clc
        lda kz_d1
        adc kz_dc
        sta kz_d1
        lda kz_d1+1
        adc kz_dc+1
        sta kz_d1+1
        clc
        lda kz_d1
        adc kz_k
        sta kz_d2
        lda kz_d1+1
        adc kz_k+1
        sta kz_d2+1
        rts

; copy kz_g bytes from kz_off back
kz_cp   lda kz_g
        ora kz_g+1
        bne zkc_1
        rts
zkc_1   lda kz_rem              ; seg = bytes left in the row
        sta kz_s
        lda kz_rem+1
        sta kz_s+1
        jsr kz_colm             ; source column = column - dc (+ wb)
        lda t2
        cmp kz_dc
        lda t3
        sbc kz_dc+1
        bcc zkc_up
        ldx #0                  ; D1; room = rem + dc
        clc
        lda kz_rem
        adc kz_dc
        sta t2
        lda kz_rem+1
        adc kz_dc+1
        sta t3
        jmp zkc_m
zkc_up  ldx #2                  ; D2; room = dc - column
        sec
        lda kz_dc
        sbc t2
        sta t2
        lda kz_dc+1
        sbc t3
        sta t3
zkc_m   stx zkc_dx
        jsr kz_min              ; seg = min(seg, room)
        lda kz_g
        sta t2
        lda kz_g+1
        sta t3
        jsr kz_min              ; seg = min(seg, length)
        lda kz_sk
        beq *+5
        jsr kz_vs
        ldx zkc_dx              ; CPU copy: seg < 256, the source in the
        lda kz_s+1              ; window (vp - D >= MEMW), the piece
        bne zkc_bl              ; ending before the window's end
        sec
        lda vp
        sbc kz_d1,x
        sta kzs
        lda vp+1
        sbc kz_d1+1,x
        bcc zkc_bl
        cmp #>MEMW
        bcc zkc_bl
        sta kzs+1
        clc
        lda vp
        adc kz_s
        tax                     ; (the end, low)
        lda vp+1
        adc #0
        bmi zkc_bl
        sta t3
        ldy #0
zkc_cl  lda (kzs),y
        sta (vp),y
        iny
        cpy kz_s
        bne zkc_cl
        stx vp
        lda t3
        sta vp+1
        jmp zkc_nx
zkc_bl  jsr kz_blit
        lda #1
        sta kz_sk
zkc_nx  sec                     ; length -= seg, rem -= seg
        lda kz_g
        sbc kz_s
        sta kz_g
        lda kz_g+1
        sbc kz_s+1
        sta kz_g+1
        clc
        lda kz_col
        adc kz_s
        sta kz_col
        lda kz_col+1
        adc kz_s+1
        sta kz_col+1
        sec
        lda kz_rem
        sbc kz_s
        sta kz_rem
        lda kz_rem+1
        sbc kz_s+1
        sta kz_rem+1
        ora kz_rem
        bne *+5
        jsr kz_row
        jmp kz_cp
zkc_dx  dta 0

; the piece by the blitter (overlapping itself: offset 1 a fill, else
; offset bytes)
kz_blit lda #1
        sta bcb+5
        lda kz_off+1            ; offset < seg?
        cmp kz_s+1
        bcc zkb_ov
        bne zkb_go
        lda kz_off
        cmp kz_s
        bcs zkb_go
zkb_ov  lda kz_off+1
        bne zkb_o2
        lda kz_off
        cmp #1
        bne zkb_o2
        lda #0                  ; offset 1: a fill
        sta bcb+5
        beq zkb_go
zkb_o2  lda kz_off
        sta kz_s
        lda kz_off+1
        sta kz_s+1
zkb_go  jsr kz_vs               ; destination = row + column
        ldx zkc_dx
        ldy #2
zkb_d   lda va0,y
        sta bcb+6,y
        dey
        bpl zkb_d
        sec                     ; source = destination - D
        lda va0
        sbc kz_d1,x
        sta bcb+0
        lda va1
        sbc kz_d1+1,x
        sta bcb+1
        lda va2
        sbc #0
        sta bcb+2
        sec
        lda kz_s
        sbc #1
        sta bcb+12
        lda kz_s+1
        sbc #0
        sta bcb+13
        lda #0
        sta bcb+14
        sta bcb+16
        sta bcb+17
        sta bcb+18
        sta bcb+19
        sta bcb+20
        lda #$ff
        sta bcb+15
        lda #1
        sta bcb+11
        jmp blit_go

; kz_s = min(kz_s, t2:t3)
kz_min  lda t2
        cmp kz_s
        lda t3
        sbc kz_s+1
        bcs zkm_x
        lda t2
        sta kz_s
        lda t3
        sta kz_s+1
zkm_x   rts

kz_wb   dta a(0)
kz_rw   dta 0,0,0
kz_dc   dta a(0)
kz_d1   dta a(0)
kz_d2   dta a(0)
kz_col  dta a(0)
kz_k    dta a(0)                ; SCRW - wb
