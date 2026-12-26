; VBXE access: detection, MEMAC window, upload, blitter list, XDLs, palette
; (based on atari/DigPit/src/vbxe.asm)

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
        cmp #0
        beq upload_done
        cmp #1
        beq upload_dest
        cmp #2
        beq upload_raw
        ; 3: RLE
        jsr upload_len
        jsr upload_next
        sta t2                  ; marker
upload_rl     lda t0
        ora t1
        beq upload_cmd
        jsr upload_next
        cmp t2
        bne upload_lit
        jsr upload_next
        sta t3                  ; count
        jsr upload_next
        sta t4                  ; value
upload_rep    lda t4
        ldy #0
        jsr vput
        jsr upload_dec
        dec t3
        bne upload_rep
        beq upload_rl
upload_lit    ldy #0
        jsr vput
        jsr upload_dec
        jmp upload_rl
upload_raw    jsr upload_len
upload_rw     lda t0
        ora t1
        beq upload_cmd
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
upload_done   rts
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

; ------------------------------------------------------------ blitter
; RAM image of one blitter control block
bcb
bc_src  dta 0,0,0
bc_ssy  dta a(0)
bc_ssx  dta 1
bc_dst  dta 0,0,0
bc_dsy  dta a(PFW)
bc_dsx  dta 1
bc_w    dta a(0)                ; width-1
bc_h    dta 0                   ; height-1
bc_and  dta $ff
bc_xor  dta 0
bc_col  dta 0
bc_zoom dta 0
bc_pat  dta 0
bc_ctl  dta 0                   ; mode (0 copy, 1 skip zero)

BCB_AT  = $100                  ; list at $7f100 ($9100 in the window)
BCB_MAX = 180

blit_wait
        ldy #VB_BLIT
blit_wait_w      lda (VB),y
        bne blit_wait_w
        rts

; start a new list (waits for the previous one)
blit_begin
        jsr blit_wait
blit_open                       ; the same without waiting
        lda #<(MEMW+BCB_AT)
        sta bp
        lda #>(MEMW+BCB_AT)
        sta bp+1
        lda #0
        sta bl_n
        rts

; append the RAM BCB to the list (copy unrolled: ~250 cycles)
blit_add
        lda #$7f
        jsr vsel
        ldy #0
        lda bcb+0
        sta (bp),y
        iny
        lda bcb+1
        sta (bp),y
        iny
        lda bcb+2
        sta (bp),y
        iny
        lda bcb+3
        sta (bp),y
        iny
        lda bcb+4
        sta (bp),y
        iny
        lda bcb+5
        sta (bp),y
        iny
        lda bcb+6
        sta (bp),y
        iny
        lda bcb+7
        sta (bp),y
        iny
        lda bcb+8
        sta (bp),y
        iny
        lda bcb+9
        sta (bp),y
        iny
        lda bcb+10
        sta (bp),y
        iny
        lda bcb+11
        sta (bp),y
        iny
        lda bcb+12
        sta (bp),y
        iny
        lda bcb+13
        sta (bp),y
        iny
        lda bcb+14
        sta (bp),y
        iny
        lda bcb+15
        sta (bp),y
        iny
        lda bcb+16
        sta (bp),y
        iny
        lda bcb+17
        sta (bp),y
        ldy #20                 ; zoom and pattern stay 0 (clear_list)
        lda bc_ctl
        ora #8                  ; chain to the next block
        sta (bp),y
        clc
        lda bp
        adc #21
        sta bp
        bcc blit_add_nc
        inc bp+1
blit_add_nc     inc bl_n
        lda bl_n
        cmp #BCB_MAX
        bcc blit_add_ok
        jsr blit_run            ; list full: run it and start another
        jsr blit_begin
blit_add_ok     rts

; the list area starts as zeros
clear_list
        lda #$7f
        jsr vsel
        lda #>(MEMW+BCB_AT)
        sta p0+1
        lda #0
        sta p0
        tay
cl_l    sta (p0),y
        iny
        bne cl_l
        inc p0+1
        ldx p0+1
        cpx #>(MEMW+$1000)
        bne cl_l
        rts

; start the list (the last block ends it); does not wait
blit_run
        lda bl_n
        beq blit_run_none
        jsr blit_wait
        lda #$7f
        jsr vsel
        sec
        lda bp
        sbc #1
        sta p1
        lda bp+1
        sbc #0
        sta p1+1
        ldy #0
        lda (p1),y
        and #7
        sta (p1),y
        lda #<($7f000+BCB_AT)
        vset VB_BL0
        lda #>($7f000+BCB_AT)
        vset VB_BL1
        lda #$07
        vset VB_BL2
        lda #1
        vset VB_BLIT
blit_run_none   rts

; ------------------------------------------------------------ display
; XDLs at $7f000 (FB0) and $7f020 (FB1): playfield, then the instrument panel
setup_xdl
        lda #$7f
        jsr vsel
        ldx #xdl_end-xdl_data-1
setup_xdl_c      lda xdl_data,x
        sta MEMW,x
        dex
        bpl setup_xdl_c
        rts
        .macro one_xdl
        dta $24,$00,7
        dta $62,$08,PFH-1,<:1,>:1,^:1,<PFW,>PFW,$11,$ff
        dta $62,$88,HUDH-1,<V_HUD,>V_HUD,^V_HUD,<PFW,>PFW,$11,$ff
        dta 0,0,0,0,0,0,0,0,0
        .endm
xdl_data
        one_xdl V_FB0
        one_xdl V_FB1
xdl_end

; show XDL A (0 or $20); takes effect next frame
show_xdl
        pha
        lda #$f0
        vset VB_XDL1
        lda #$07
        vset VB_XDL2
        pla
        vset VB_XDL0
        rts

vbxe_on lda #$05                ; XDL on, colour 0 opaque
        vset VB_VCTL
        rts

; load overlay palette 1 from VRAM va0..va2 (768 bytes of R,G,B)
load_pal
        lda #1
        vset VB_PSEL
        lda #0
        vset VB_CSEL
        jsr vseek
        ldx #0
load_pal_l
        ldy #0
        jsr vget
        sta t0
        jsr vget
        sta t1
        jsr vget
        pha
        lda t0
        ldy #VB_CR
        sta (VB),y
        lda t1
        ldy #VB_CG
        sta (VB),y
        pla
        ldy #VB_CB
        sta (VB),y
        inx
        bne load_pal_l
        rts

; wait for the next TV frame
wait_frame
        lda FRAMES
wait_frame_w      cmp FRAMES
        beq wait_frame_w
        rts
