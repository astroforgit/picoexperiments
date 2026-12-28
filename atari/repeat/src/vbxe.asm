; VBXE access: detection, MEMAC window, load-time upload of the converted
; graphics, blitter list, XDL and palettes.

        .macro vset
        ldy #:1
        sta (VB),y
        .endm

; Find VBXE FX at $D600 or $D700.  C=1 found (VB set, MEMAC on).
detect
        lda #0
        sta VB
        lda $d640
        cmp #$10
        beq detect_d6
        lda $d740
        cmp #$10
        beq detect_d7
        clc
        rts
detect_d6     lda #$d6
        bne detect_set
detect_d7     lda #$d7
detect_set    sta VB+1
        lda #$98                ; window $9000, 4K, CPU access
        vset VB_MEMC
        lda #0
        sta vbank
        lda #1
        sta vb_ok
        sec
        rts
vb_ok   dta 0

; select MEMAC bank A (0..127)
vsel    ora #$80
        cmp vbank
        beq vsel_same
        sta vbank
        sty t7
        vset VB_BANK
        ldy t7
vsel_same   rts

; map va0..va2 into the window: vp -> byte, bank selected, Y = 0
vseek   lda va1
        and #$0f
        ora #>MEMW
        sta vp+1
        lda va0
        sta vp
        lda va2
        asl
        asl
        asl
        asl
        sta t7
        lda va1
        lsr
        lsr
        lsr
        lsr
        ora t7
        jsr vsel
        ldy #0
        rts

; store A at (vp) and advance (Y must be 0)
vput    sta (vp),y
        inc vp
        bne vput_ok
        inc vp+1
        pha
        lda vp+1
        cmp #>(MEMW+$1000)
        bne vput_nb
        lda #>MEMW
        sta vp+1
        lda vbank
        clc
        adc #1
        and #$7f
        jsr vsel
vput_nb     pla
vput_ok     rts

; load A from (vp) and advance (Y must be 0)
vget    lda (vp),y
        inc vp
        bne vget_ok
        inc vp+1
        pha
        lda vp+1
        cmp #>(MEMW+$1000)
        bne vget_nb
        lda #>MEMW
        sta vp+1
        lda vbank
        clc
        adc #1
        and #$7f
        jsr vsel
vget_nb     pla
vget_ok     rts

; ------------------------------------------------------------ upload (INI)
; Runs once per XEX data segment: decodes the stream staged at STAGE.
upload
        lda vb_ok
        bne upload_go
        jsr detect
        bcs upload_go
        rts
upload_go     lda #<STAGE
        sta p0
        lda #>STAGE
        sta p0+1
upload_cmd    jsr upload_next
        cmp #3
        beq upload_rle
        cmp #1
        bcs upload_c12
        rts                     ; 0: end
upload_c12
        bne upload_c2
        jmp upload_dest
upload_c2
        jmp upload_raw
upload_rle
        ; 3: RLE
        jsr upload_len
        jsr upload_next
        sta t2                  ; marker
upload_rl     lda t0
        ora t1
        bne upload_rm
        jmp upload_cmd
upload_rm
        jsr upload_next
        cmp t2
        bne upload_lit
        jsr upload_next
        beq upload_litm
        sta t3                  ; count
        jsr upload_next
        sta t4                  ; value
; a run: fill up to the end of the page at once
upload_rep
        lda #0
        sec
        sbc vp                  ; bytes left in the page (0 = 256)
        beq upload_all
        cmp t3
        bcc upload_part
upload_all
        lda t3
upload_part
        sta t7+1                ; bytes in this go
        tay
        lda t4
upload_fill
        dey
        sta (vp),y
        bne upload_fill
        sec
        lda t0
        sbc t7+1
        sta t0
        bcs upload_f1
        dec t1
upload_f1
        sec
        lda t3
        sbc t7+1
        sta t3
        clc
        lda vp
        adc t7+1
        sta vp
        bcc upload_f2
        inc vp+1
        lda vp+1
        cmp #>(MEMW+$1000)
        bne upload_f2
        lda #>MEMW
        sta vp+1
        lda vbank
        clc
        adc #1
        and #$7f
        jsr vsel
upload_f2
        lda t3
        bne upload_rep
        jmp upload_rl
upload_litm   lda t2
upload_lit    ldy #0
        jsr vput
        jsr upload_dec
        jmp upload_rl
upload_raw    jsr upload_len
upload_rw     lda t0
        ora t1
        bne upload_rwb
        jmp upload_cmd
upload_rwb
        jsr upload_next
        ldy #0
        jsr vput
        jsr upload_dec
        jmp upload_rw
upload_dest   jsr upload_next
        sta va0
        jsr upload_next
        sta va1
        jsr upload_next
        sta va2
        jsr vseek
        jmp upload_cmd
upload_next   ldy #0
        lda (p0),y
        inc p0
        bne upload_n1
        inc p0+1
upload_n1     cmp #0
        rts
upload_len    jsr upload_next
        sta t0
        jsr upload_next
        sta t1
        rts
upload_dec    lda t0
        bne upload_d1
        dec t1
upload_d1     dec t0
        rts

; ------------------------------------------------------------ blitter list
; The list is built in the window (bank $7f stays selected while the game
; runs) and started by FLUSH right after the vertical blank begins.
list_begin
        ldy #VB_BLIT
list_begin_w
        lda (VB),y
        bne list_begin_w
        lda #<(MEMW+$100)
        sta lp
        lda #>(MEMW+$100)
        sta lp+1
        rts

; da = address of px,py in the target picture
dest    ldx py
        clc
        lda mul320_0,x
        adc px
        sta da0
        lda mul320_1,x
        adc px+1
        sta da1
        lda mul320_2,x
        adc #0
        sta da2
        clc
        lda da1
        adc tgt1
        sta da1
        lda da2
        adc tgt2
        sta da2
        rts

; append sprite A at px,py
sprite  pha
        jsr dest
        pla
        tax
        ldy #0
        lda spr_0,x
        sta (lp),y
        iny
        lda spr_1,x
        sta (lp),y
        iny
        lda spr_2,x
        sta (lp),y
        iny
        lda spr_w,x
        sta (lp),y              ; source step y = width
        iny
        lda #0
        sta (lp),y
        jsr blk_dst
        ldy #12
        lda spr_w,x
        sec
        sbc #1
        sta (lp),y
        iny
        lda #0
        sta (lp),y
        iny
        lda spr_h,x
        sec
        sbc #1
        sta (lp),y
        lda spr_m,x
        jmp blk_end

; bytes 5..11: source step x = 1, target address, steps
blk_dst ldy #5
        lda #1
        sta (lp),y
        iny
        lda da0
        sta (lp),y
        iny
        lda da1
        sta (lp),y
        iny
        lda da2
        sta (lp),y
        iny
        lda #<320
        sta (lp),y
        iny
        lda #>320
        sta (lp),y
        iny
        lda #1
        sta (lp),y
        rts

; bytes 15..20 with mode A, and the next block
blk_end ora #8                  ; chain
        ldy #20
        sta (lp),y
        dey
        lda #0
blk_end_z
        sta (lp),y
        dey
        cpy #15
        bne blk_end_z
        lda #$ff
        sta (lp),y
        clc
        lda lp
        adc #21
        sta lp
        bcc blk_end_x
        inc lp+1
blk_end_x
        rts

; append: rectangle px,py,rw,rh from the clean picture to the screen
restore jsr dest
        ldy #0
        lda da0
        sta (lp),y
        iny
        clc
        lda da1
        adc #<[V_CLEAN>>8]
        sta (lp),y
        iny
        lda da2
        adc #^V_CLEAN
        sta (lp),y
rect_rest
        ldy #3
        lda #<320
        sta (lp),y
        iny
        lda #>320
        sta (lp),y
        jsr blk_dst
        ldy #12
        sec
        lda rw
        sbc #1
        sta (lp),y
        iny
        lda rw+1
        sbc #0
        sta (lp),y
        iny
        lda rh
        sec
        sbc #1
        sta (lp),y
        lda #0
        jmp blk_end

; append: whole picture from page A (bits 8-15), X (bits 16-18) to the target
picture sta t0
        stx t1
        ldy #0
        tya
        sta (lp),y
        sta px
        sta px+1
        sta py
        iny
        lda t0
        sta (lp),y
        iny
        lda t1
        sta (lp),y
        jsr dest
        lda #<320
        sta rw
        lda #>320
        sta rw+1
        lda #224
        sta rh
        jmp rect_rest

to_screen
        lda #0
        sta tgt1
        sta tgt2
        rts
to_clean
        lda #<[V_CLEAN>>8]
        sta tgt1
        lda #^V_CLEAN
        sta tgt2
        rts

; run the list now / after the next vertical blank has begun
flush   jsr wait_frame
list_run
        sec
        lda lp
        sbc #1
        sta vp
        lda lp+1
        sbc #0
        sta vp+1
        ldy #0
        lda (vp),y
        and #7                  ; the last block ends the list
        sta (vp),y
        lda #1
        vset VB_BLIT
        rts

; ------------------------------------------------------------ display
xdl_data
        dta $24,$00,7                                   ; 8 blank lines
        dta $62,$88,223,0,0,0,<320,>320,$11,$ff         ; the screen
xdl_end

display_on
        lda #$7f
        jsr vsel
        ldx #xdl_end-xdl_data-1
display_c
        lda xdl_data,x
        sta MEMW,x
        dex
        bpl display_c
        lda #<V_LIST
        vset VB_BL0
        lda #<[V_LIST>>8]
        vset VB_BL1
        lda #^V_LIST
        vset VB_BL2
        lda #<V_XDL
        vset VB_XDL0
        lda #<[V_XDL>>8]
        vset VB_XDL1
        lda #^V_XDL
        vset VB_XDL2
        lda #$05                ; XDL on, colour 0 opaque
        vset VB_VCTL
        rts

; overlay palette 1; colour 0 of palette 0 (the border) = background colour
load_pal
        lda #<V_PAL
        sta va0
        lda #>V_PAL
        sta va1
        lda #^V_PAL
        sta va2
        jsr vseek
        lda #1
        vset VB_PSEL
        lda #0
        vset VB_CSEL
        ldx #0
load_pal_l
        ldy #0
        jsr vget
        sta t0
        jsr vget
        sta t1
        jsr vget
        sta t2
        jsr set_rgb
        inx
        bne load_pal_l
        lda #0
        vset VB_PSEL
        lda #0
        vset VB_CSEL
        lda #BACK_R
        sta t0
        lda #BACK_G
        sta t1
        lda #BACK_B
        sta t2
set_rgb lda t0
        vset VB_CR
        lda t1
        vset VB_CG
        lda t2
        vset VB_CB
        rts

wait_frame
        lda FRAMES
wait_frame_w
        cmp FRAMES
        beq wait_frame_w
        rts
