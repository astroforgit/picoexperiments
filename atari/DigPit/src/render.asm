; Rendering: images (two blitter passes on the bit-sliced atlas), the tile
; cache (a 352x256 ring holding 11x8 cells of the level) and the picture.

; ---------------------------------------------------------------- images
ia0     dta 0                   ; atlas address of the image
ia1     dta 0
ia2     dta 0
iw      dta 0                   ; width-1
ih      dta 0                   ; height-1
ifl     dta 0                   ; slot | $40 white | $80 black
idx     dta 0                   ; offset from the anchor (signed)
idy     dta 0

; fetch the table entry of image img0/img1 (tables are page aligned)
img_load
        lda img0
        sta p0
        ldy #0
        clc
        lda #>img_a0
        adc img1
        sta p0+1
        lda (p0),y
        sta ia0
        clc
        lda #>img_a1
        adc img1
        sta p0+1
        lda (p0),y
        sta ia1
        clc
        lda #>img_w
        adc img1
        sta p0+1
        lda (p0),y
        sta iw
        clc
        lda #>img_h
        adc img1
        sta p0+1
        lda (p0),y
        sta ih
        clc
        lda #>img_f
        adc img1
        sta p0+1
        lda (p0),y
        sta ifl
        lsr
        lsr
        and #7
        sta ia2
        clc
        lda #>img_dx
        adc img1
        sta p0+1
        lda (p0),y
        sta idx
        clc
        lda #>img_dy
        adc img1
        sta p0+1
        lda (p0),y
        sta idy
        rts

slotbit dta 1,2,4,8

; add the black and white passes of the loaded image.  bc_src, bc_ssx,
; bc_dst, bc_dsy, bc_w, bc_h are set by the caller.
img_passes
        lda #0
        sta bc_xor
        sta bc_zoom
        sta bc_pat
        sta bc_col
        lda #1
        sta bc_ctl
        lda #<AW
        sta bc_ssy
        lda #>AW
        sta bc_ssy+1
        lda #1
        sta bc_dsx
        lda ifl
        and #3
        tax
        lda ifl
        bpl img_passes_w
        lda slotbit,x
        sta bc_and
        jsr blit_add
img_passes_w
        lda ifl
        and #$40
        beq img_passes_x
        lda ifl
        and #3
        tax
        lda slotbit,x
        asl
        asl
        asl
        asl
        sta bc_and
        jsr blit_add
img_passes_x     rts

; draw image img into the cache at the cell origin dx0..dx2 (step CW)
img_cache
        jsr img_load
        lda ia0
        sta bc_src
        lda ia1
        sta bc_src+1
        lda ia2
        sta bc_src+2
        lda #1
        sta bc_ssx
        ldx idy
        clc
        lda dx0
        adc mul352_0,x
        sta bc_dst
        lda dx1
        adc mul352_1,x
        sta bc_dst+1
        lda dx2
        adc mul352_2,x
        sta bc_dst+2
        clc
        lda bc_dst
        adc idx
        sta bc_dst
        bcc img_cache_1
        inc bc_dst+1
        bne img_cache_1
        inc bc_dst+2
img_cache_1
        lda #<CW
        sta bc_dsy
        lda #>CW
        sta bc_dsy+1
        lda iw
        sta bc_w
        lda #0
        sta bc_w+1
        lda ih
        sta bc_h
        jmp img_passes

; draw image img with its anchor at screen sx/sy (signed), mirrored if flip,
; clipped to the playfield, into the back framebuffer
img_screen
        jsr img_load
        ; x = sx + dx, or sx - dx - w when mirrored
        lda idx
        sta t0
        lda #0
        bit idx
        bpl img_screen_1
        lda #$ff
img_screen_1     sta t1
        lda flip
        beq img_screen_nf
        sec                     ; t = -(dx + w) = -dx - (iw+1)
        lda #0
        sbc t0
        sta t0
        lda #0
        sbc t1
        sta t1
        sec
        lda t0
        sbc iw
        sta t0
        lda t1
        sbc #0
        sta t1
        sec
        lda t0
        sbc #1
        sta t0
        lda t1
        sbc #0
        sta t1
img_screen_nf
        clc
        lda sx0
        adc t0
        sta q0
        lda sx1
        adc t1
        sta q1
        ; y = sy + dy
        lda idy
        sta t0
        lda #0
        bit idy
        bpl img_screen_2
        lda #$ff
img_screen_2     sta t1
        clc
        lda sy0
        adc t0
        sta q2
        lda sy1
        adc t1
        sta q3
        ; reject when fully outside
        lda q1
        bmi img_screen_xneg
        beq img_screen_xok
        cmp #1
        beq img_screen_out      ; 256 <= x < 512: check < 320
        rts
img_screen_xneg
        ; x + w <= 0 ?
        sec
        lda q0
        adc iw                  ; x + iw + 1
        sta t0
        lda q1
        adc #0
        bmi img_screen_out2
        ora t0
        beq img_screen_out2
        jmp img_screen_xok
img_screen_out
        lda q0
        cmp #<PFW
        bcc img_screen_xok
img_screen_out2  rts
img_screen_xok
        lda q3
        bmi img_screen_yneg
        bne img_screen_out2
        lda q2
        cmp #PFH
        bcs img_screen_out2
        jmp img_screen_yok
img_screen_yneg
        sec
        lda q2
        adc ih
        sta t0
        lda q3
        adc #0
        bmi img_screen_out2
        ora t0
        beq img_screen_out2
img_screen_yok
        ; left cut L = max(0, -x)
        lda #0
        sta cl0
        sta ct0
        lda q1
        bpl img_screen_l0
        sec
        lda #0
        sbc q0
        sta cl0
        lda #0
        sta q0
        sta q1
img_screen_l0
        ; width after the left cut
        sec
        lda iw
        sbc cl0
        sta cw0                 ; (w-1) - L
        ; right cut: x + cw0 >= PFW -> cw0 = PFW-1-x
        clc
        lda q0
        adc cw0
        sta t0
        lda q1
        adc #0
        sta t1
        lda t1
        cmp #>PFW
        bcc img_screen_r0
        bne img_screen_r1
        lda t0
        cmp #<PFW
        bcc img_screen_r0
img_screen_r1
        sec
        lda #<(PFW-1)
        sbc q0
        sta cw0
img_screen_r0
        ; top cut
        lda q3
        bpl img_screen_t0
        sec
        lda #0
        sbc q2
        sta ct0
        lda #0
        sta q2
        sta q3
img_screen_t0
        sec
        lda ih
        sbc ct0
        sta ch0
        clc
        lda q2
        adc ch0
        bcs img_screen_b1
        cmp #PFH
        bcc img_screen_b0
img_screen_b1
        sec
        lda #PFH-1
        sbc q2
        sta ch0
img_screen_b0
        ; source: + T*AW (AW = 256), + L or the mirrored column
        clc
        lda ia1
        adc ct0
        sta bc_src+1
        lda ia2
        adc #0
        sta bc_src+2
        lda flip
        bne img_screen_sf
        lda #1
        sta bc_ssx
        clc
        lda ia0
        adc cl0
        jmp img_screen_s1
img_screen_sf
        lda #$ff
        sta bc_ssx
        sec                     ; column w-1-L
        lda iw
        sbc cl0
        clc
        adc ia0
img_screen_s1
        sta bc_src
        bcc img_screen_s2
        inc bc_src+1
        bne img_screen_s2
        inc bc_src+2
img_screen_s2
        ; destination: back FB + y*320 + x
        ldx q2
        ldy back
        clc
        lda mul320_0,x
        adc fb_lo,y
        sta bc_dst
        lda mul320_1,x
        adc fb_mi,y
        sta bc_dst+1
        lda mul320_2,x
        adc fb_hi,y
        sta bc_dst+2
        clc
        lda bc_dst
        adc q0
        sta bc_dst
        lda bc_dst+1
        adc q1
        sta bc_dst+1
        bcc img_screen_d1
        inc bc_dst+2
img_screen_d1
        lda #<PFW
        sta bc_dsy
        lda #>PFW
        sta bc_dsy+1
        lda cw0
        sta bc_w
        lda #0
        sta bc_w+1
        lda ch0
        sta bc_h
        jmp img_passes

fb_lo   dta <V_FB0,<V_FB1
fb_mi   dta >V_FB0,>V_FB1
fb_hi   dta ^V_FB0,^V_FB1

; ---------------------------------------------------------------- cache
rec_n   dta 0
rec_ids :16 dta 0               ; lo,hi pairs

; draw cell cx/cy of the level into its cache slot
cache_cell
        ; slot origin: V_CACHE + (cy&7)*32*CW + (cx mod 11)*32
        lda cy
        and #7
        tay
        ldx cx
        clc
        lda cellrow_0,y
        adc CMODLO,x
        sta dx0
        lda cellrow_1,y
        adc CMODHI,x
        sta dx1
        lda cellrow_2,y
        adc #0
        sta dx2
        ; outside the level: empty
        lda cx
        cmp lvw
        jcs cache_cell_empty
        lda cy
        cmp lvh
        jcs cache_cell_empty
        ; map entry: lv_map + (cy*W + cx)*2
        ldy cy
        clc
        lda ROWLO,y
        adc cx
        sta t0
        lda ROWHI,y
        adc #0
        sta t1
        asl t0
        rol t1
        clc
        lda t0
        adc mapa0
        sta va0
        lda t1
        adc mapa1
        sta va1
        lda mapa2
        adc #0
        sta va2
        jsr vseek
        jsr vget
        sta t0
        jsr vget
        sta t1
        clc
        lda t0
        adc reca0
        sta va0
        lda t1
        adc reca1
        sta va1
        lda reca2
        adc #0
        sta va2
        jsr vseek
        jsr vget
        sta rec_n
        and #$7f
        asl
        tax
        beq cache_cell_rd
        ldx #0
cache_cell_rl
        ldy #0
        jsr vget
        sta rec_ids,x
        inx
        jsr vget
        sta rec_ids,x
        inx
        txa
        lsr
        eor rec_n
        and #$7f
        bne cache_cell_rl
cache_cell_rd
        lda rec_n
        bmi cache_cell_draw
        jsr cache_clear
cache_cell_draw
        lda rec_n
        and #$7f
        beq cache_cell_x
        sta t6
        ldx #0
cache_cell_dl
        lda rec_ids,x
        sta img0
        lda rec_ids+1,x
        sta img1
        stx t5
        jsr img_cache
        ldx t5
        inx
        inx
        dec t6
        bne cache_cell_dl
cache_cell_x     rts
cache_cell_empty
        lda #0
        sta rec_n

; fill the cell slot at dx0..dx2 with colour 0
cache_clear
        lda #0
        sta bc_src
        sta bc_src+1
        sta bc_src+2
        sta bc_ssy
        sta bc_ssy+1
        sta bc_ssx
        sta bc_and
        sta bc_xor
        sta bc_zoom
        sta bc_pat
        sta bc_ctl
        sta bc_w+1
        lda dx0
        sta bc_dst
        lda dx1
        sta bc_dst+1
        lda dx2
        sta bc_dst+2
        lda #<CW
        sta bc_dsy
        lda #>CW
        sta bc_dsy+1
        lda #1
        sta bc_dsx
        lda #31
        sta bc_w
        sta bc_h
        jmp blit_add

; column cx (all 8 cache rows of the window)
cache_column
        lda r0
        sta cy
        lda #8
        sta t4
cache_column_l
        jsr cache_cell
        inc cy
        dec t4
        bne cache_column_l
        rts

; row cy (all 11 cache columns of the window)
cache_row
        lda c0
        sta cx
        lda #11
        sta t4
cache_row_l
        jsr cache_cell
        inc cx
        dec t4
        bne cache_row_l
        rts

; fill the whole window
cache_all
        lda r0
        sta cy
        lda #8
        sta t3
cache_all_l
        jsr cache_row
        inc cy
        dec t3
        bne cache_all_l
        rts

; move the window so it holds the camera view; draw what came in
cache_follow
        lda #0
        sta t2                  ; steps taken
cache_follow_l
        ; left column needed: camx >> 5
        lda camx1
        sta t0
        lda camx0
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        sta t1                  ; first visible column
        cmp c0
        bcs cache_follow_r
        dec c0
        lda c0
        sta cx
        jsr cache_column
        jmp cache_follow_n
cache_follow_r
        ; last visible column (camx+319)>>5 must be < c0+11
        clc
        lda camx0
        adc #<(PFW-1)
        sta t0
        lda camx1
        adc #>(PFW-1)
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        sec
        sbc #0
        lda t0
        sec
        sbc c0
        cmp #11
        bcc cache_follow_u
        clc
        lda c0
        adc #11
        sta cx
        inc c0
        jsr cache_column
        jmp cache_follow_n
cache_follow_u
        ; top row camy >> 5
        lda camy1
        sta t0
        lda camy0
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        cmp r0
        bcs cache_follow_d
        dec r0
        lda r0
        sta cy
        jsr cache_row
        jmp cache_follow_n
cache_follow_d
        clc
        lda camy0
        adc #PFH-1
        sta t0
        lda camy1
        adc #0
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        lda t0
        sec
        sbc r0
        cmp #8
        bcc cache_follow_x
        clc
        lda r0
        adc #8
        sta cy
        inc r0
        jsr cache_row
cache_follow_n
        inc t2
        lda t2
        cmp #24
        jcc cache_follow_l
        ; too far: rebuild around the camera
        jmp cache_reset
cache_follow_x     rts

; rebuild the whole cache around the camera
cache_reset
        lda camx1
        sta t0
        lda camx0
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        sta c0
        lda camy1
        sta t0
        lda camy0
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        sta r0
        jmp cache_all

; ---------------------------------------------------------------- compose
; copy the camera view from the cache into the back framebuffer
compose
        ; source x = (camx>>5 mod 11)*32 + (camx & 31), y = camy & 255
        lda camx1
        sta t0
        lda camx0
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        tax
        lda camx0
        and #31
        clc
        adc CMODLO,x
        sta q0                  ; sx (16 bit)
        lda CMODHI,x
        adc #0
        sta q1
        lda camy0
        sta q2                  ; sy
        ; widths: w1 = min(320, 352 - sx)
        sec
        lda #<CW
        sbc q0
        sta cw0
        lda #>CW
        sbc q1
        sta cw1
        lda cw1
        cmp #>PFW
        bcc compose_w1
        bne compose_wc
        lda cw0
        cmp #<PFW
        bcc compose_w1
compose_wc
        lda #<PFW
        sta cw0
        lda #>PFW
        sta cw1
compose_w1
        ; h1 = min(208, 256 - sy)
        sec
        lda #0
        sbc q2
        sta ch0                 ; 0 means 256
        beq compose_hc
        cmp #PFH
        bcc compose_h1
compose_hc
        lda #PFH
        sta ch0
compose_h1
        ; part 1: (sx,sy) -> (0,0), cw0 x ch0
        lda #0
        sta q3                  ; dest x
        sta t3                  ; dest y
        jsr compose_part_a
        ; part 2 (right): x 0 in cache -> dest x cw0, width 320-cw0
        sec
        lda #<PFW
        sbc cw0
        sta t4
        lda #>PFW
        sbc cw1
        sta t5
        ora t4
        beq compose_p3
        jsr compose_part_b
compose_p3
        ; parts 3/4 (bottom): cache y 0, dest y ch0, height PFH-ch0
        lda ch0
        cmp #PFH
        beq compose_x
        sta t3
        sec
        lda #PFH
        sbc ch0
        sta ch0
        lda #0
        sta q2
        jsr compose_part_a
        lda t4
        ora t5
        beq compose_x
        jsr compose_part_b
compose_x     rts

; copy cache (q0/q1, q2) size cw0/cw1 x ch0 to dest (0, t3)
compose_part_a
        lda q0
        sta t0
        lda q1
        sta t1
        lda cw0
        sta t6
        lda cw1
        sta t7
        lda #0
        sta q3
        sta p1+1
        jmp compose_copy
; copy cache (0, q2) size t4/t5 x ch0 to dest (cw0, t3)
compose_part_b
        lda #0
        sta t0
        sta t1
        lda t4
        sta t6
        lda t5
        sta t7
        lda cw0
        sta q3
        lda cw1
        sta p1+1
compose_copy
        ldx q2
        clc
        lda #<V_CACHE
        adc mul352_0,x
        sta bc_src
        lda #>V_CACHE
        adc mul352_1,x
        sta bc_src+1
        lda #^V_CACHE
        adc mul352_2,x
        sta bc_src+2
        clc
        lda bc_src
        adc t0
        sta bc_src
        lda bc_src+1
        adc t1
        sta bc_src+1
        bcc compose_c1
        inc bc_src+2
compose_c1
        ldx t3
        ldy back
        clc
        lda mul320_0,x
        adc fb_lo,y
        sta bc_dst
        lda mul320_1,x
        adc fb_mi,y
        sta bc_dst+1
        lda mul320_2,x
        adc fb_hi,y
        sta bc_dst+2
        clc
        lda bc_dst
        adc q3
        sta bc_dst
        lda bc_dst+1
        adc p1+1
        sta bc_dst+1
        bcc compose_c2
        inc bc_dst+2
compose_c2
        lda #<CW
        sta bc_ssy
        lda #>CW
        sta bc_ssy+1
        lda #1
        sta bc_ssx
        sta bc_dsx
        lda #<PFW
        sta bc_dsy
        lda #>PFW
        sta bc_dsy+1
        sec
        lda t6
        sbc #1
        sta bc_w
        lda t7
        sbc #0
        sta bc_w+1
        ldx ch0
        dex
        stx bc_h
        lda #$ff
        sta bc_and
        lda #0
        sta bc_xor
        sta bc_zoom
        sta bc_pat
        sta bc_ctl
        jmp blit_add

; ---------------------------------------------------------------- front
; front layer tiles over the sprites
draw_front
        lda nfront
        jeq draw_front_x
        ; first column / row and counts
        lda camx1
        sta t0
        lda camx0
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        sta fr_c
        lda camy1
        sta t0
        lda camy0
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        lsr t0
        ror
        sta fr_r
        lda #8
        sta fr_nr
draw_front_row
        lda fr_r
        cmp lvh
        jcs draw_front_x
        lda #11
        sta fr_nc
        lda fr_c
        sta fr_x
draw_front_col
        lda fr_x
        cmp lvw
        bcs draw_front_nr
        ldy fr_r
        clc
        lda ROWLO,y
        adc fr_x
        sta p1
        lda ROWHI,y
        adc #>FRONTMAP
        sta p1+1
        ldy #0
        lda (p1),y
        beq draw_front_nc
        tay
        lda FRONT_LO,y
        sta img0
        lda FRONT_HI,y
        sta img1
        ; anchor = cell origin on screen
        lda fr_x
        sta sx0
        lda #0
        sta sx1
        ldx #5
draw_front_m1
        asl sx0
        rol sx1
        dex
        bne draw_front_m1
        sec
        lda sx0
        sbc camx0
        sta sx0
        lda sx1
        sbc camx1
        sta sx1
        lda fr_r
        sta sy0
        lda #0
        sta sy1
        ldx #5
draw_front_m2
        asl sy0
        rol sy1
        dex
        bne draw_front_m2
        sec
        lda sy0
        sbc camy0
        sta sy0
        lda sy1
        sbc camy1
        sta sy1
        lda #0
        sta flip
        jsr img_screen
draw_front_nc
        inc fr_x
        dec fr_nc
        bne draw_front_col
draw_front_nr
        inc fr_r
        dec fr_nr
        jne draw_front_row
draw_front_x     rts
fr_c    dta 0
fr_r    dta 0
fr_x    dta 0
fr_nc   dta 0
fr_nr   dta 0
