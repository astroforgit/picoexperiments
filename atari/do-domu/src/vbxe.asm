; VBXE: blitter list, drawing of figures, loading from the cartridge

        .macro vset
        ldy #:1
        sta (VB),y
        .endm

; select the 4K block A of the video memory
vsel    ora #$80
        ldy #VB_BANK
        sta (VB),y
        rts

; ------------------------------------------------------------ list
; The list lies in block $7f, which stays selected while the game runs.
list_begin
        ldy #VB_BLIT
list_begin_w
        lda (VB),y
        bne list_begin_w
        sta nblk
        lda #<(MEMW+$100)
        sta lp
        lda #>(MEMW+$100)
        sta lp+1
        rts

; start the list and wait until it is done
list_run
        lda nblk
        beq list_run_x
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
list_run_w
        lda (VB),y
        bne list_run_w
list_run_x
        rts

; next block; a full list is run first
blk_next
        clc
        lda lp
        adc #21
        sta lp
        bcc blk_next_1
        inc lp+1
blk_next_1
        inc nblk
        lda nblk
        cmp #BLKMAX
        bcc blk_next_x
        jsr list_run
        jmp list_begin
blk_next_x
        rts

        .macro put              ; next byte of the block
        sta (lp),y
        iny
        .endm

; draw frame fid at fx, fy (top left corner of the whole frame, y + 24),
; cut off at the edges of the screen
draw    lda fid                 ; record = ftable + 8 * fid
        asl
        sta fp
        lda fid+1
        rol
        asl fp
        rol
        asl fp
        rol
        sta fp+1
        clc
        lda fp
        adc #<ftable
        sta fp
        lda fp+1
        adc #>ftable
        sta fp+1
        ldy #0
        lda (fp),y
        sta sa0
        iny
        lda (fp),y
        sta sa1
        iny
        lda (fp),y
        sta sa2
        iny
        lda (fp),y
        sta dw
        iny
        lda (fp),y
        sta dh
        iny                     ; left edge
        lda mirror
        bpl draw_plain
        ldy #7                  ; mirrored: frame width - x - width
        lda (fp),y
        ldy #5
        sec
        sbc (fp),y
        sec
        sbc dw
        jmp draw_left
draw_plain
        lda (fp),y
draw_left
        clc
        adc fx
        sta dl
        lda #0
        adc fx+1
        sta dl+1
        ldy #6                  ; top edge
        lda (fp),y
        clc
        adc fy
        sec
        sbc #24
        sta dtop
        bcs draw_top
        eor #$ff                ; above the screen: skip rows
        adc #1
        tax
        eor #$ff
        sec
        adc dh
        beq draw_no
        bcc draw_no
        sta dh
draw_skip
        clc
        lda sa0
        adc dw
        sta sa0
        bcc draw_skip1
        inc sa1
        bne draw_skip1
        inc sa2
draw_skip1
        dex
        bne draw_skip
        stx dtop
draw_top
        lda dw                  ; source step y = full width
        ldy #3
        sta (lp),y
        sta t1                  ; full width
        lda #0
        sta t0                  ; columns cut off on the left
        lda dl+1
        bpl draw_right
        lda #0                  ; left of the screen
        sec
        sbc dl
        sta t0
        cmp dw
        bcs draw_no
        lda dw
        sec
        sbc t0
        sta dw
        lda #0
        sta dl
        sta dl+1
        beq draw_src
draw_no rts
draw_right
        beq draw_src            ; x < 256: may still cross the edge? w <= 240
        sec
        lda #<320
        sbc dl
        sta t2                  ; room
        lda #>320
        sbc dl+1
        bcc draw_no
        bne draw_src
        lda t2
        beq draw_no
        cmp dw
        bcs draw_src
        sta dw
draw_src
        lda mirror
        bpl draw_src1
        lda t1                  ; start at the right end
        sec
        sbc #1
        sec
        sbc t0
        jmp draw_src2
draw_src1
        lda t0
draw_src2
        ldy #0
        clc
        adc sa0
        put
        lda sa1
        adc #0
        put
        lda sa2
        adc #0
        put
        iny
        lda #0
        put                     ; (4)
        lda mirror
        ora #1
        put                     ; source step x: 1 or -1
        ldx dtop
        jsr put_dst
        lda dw
        sec
        sbc #1
        put
        lda #0
        put
        lda dh
        sec
        sbc #1
        put
        lda #1                  ; colour 0 is transparent
; bytes 15-20 with mode A
put_end sta t0
        lda #$ff
        put
        lda #0
        put
        put
        put
        put
        lda t0
        ora #8
        put
        jmp blk_next

; bytes 6-11: target = picture + X * 320 + dl
put_dst clc
        lda mul320_0,x
        adc dl
        sta t2
        lda mul320_1,x
        adc dl+1
        sta t3
        lda mul320_2,x
        adc #0
        sta t0
        clc
        lda t2
        adc tg0
        put
        lda t3
        adc tg1
        put
        lda t0
        adc tg2
        put
        lda #<320
        put
        lda #>320
        put
        lda #1
        put
        rts

; copy a block of rows: from sa0-2, stride 320, to dl, X; size rw, rh
copy    ldy #0
        lda sa0
        put
        lda sa1
        put
        lda sa2
        put
        lda #<320
        put
        lda #>320
        put
        lda #1
        put
        jsr put_dst
        jsr put_size
        lda #0
        jmp put_end
put_size
        sec
        lda rw
        sbc #1
        put
        lda rw+1
        sbc #0
        put
        lda rh
        sec
        sbc #1
        put
        rts

; fill the rectangle dl, X, rw, rh with colour A
fill    sta t1
        ldy #0
        tya
        put
        put
        put
        put
        put
        put
        jsr put_dst
        jsr put_size
        lda #0                  ; and = 0, xor = colour
        put
        lda t1
        put
        lda #0
        put
        put
        put
        lda #8
        put
        jmp blk_next

; ------------------------------------------------------------ targets
to_back lda back
        bne to_back1
        sta tg0
        sta tg1
        sta tg2
        rts
to_back1
        lda #<V_SCREEN1
        ldx #>V_SCREEN1
        ldy #^V_SCREEN1
        jmp to_set
to_clean
        lda #<V_CLEAN
        ldx #>V_CLEAN
        ldy #^V_CLEAN
        jmp to_set
to_text lda #<V_TEXT
        ldx #>V_TEXT
        ldy #^V_TEXT
to_set  sta tg0
        stx tg1
        sty tg2
        rts

; the still picture into the back picture
from_clean
        lda #0
        sta dl
        sta dl+1
        sta sa0
        lda #>V_CLEAN
        sta sa1
        lda #^V_CLEAN
        sta sa2
        lda #<320
        sta rw
        lda #>320
        sta rw+1
        lda #232
        sta rh
        ldx #0
        jmp copy

; ------------------------------------------------------------ display
xdl_data
        dta $24,$00,3                                   ; 4 blank lines
        dta $62,$88,231,0,0,0,<320,>320,$11,$ff
        :3 dta 0
        dta $24,$00,3
        dta $62,$88,231,<V_SCREEN1,>V_SCREEN1,^V_SCREEN1,<320,>320,$11,$ff
xdl_end

display_init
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
        lda #>V_LIST
        vset VB_BL1
        lda #^V_LIST
        vset VB_BL2
        lda #>V_XDL
        vset VB_XDL1
        lda #^V_XDL
        vset VB_XDL2
        lda #0
        vset VB_XDL0
        rts
screen_on
        lda #$05                ; XDL on, colour 0 opaque
        vset VB_VCTL
        rts
screen_off
        lda #$00
        vset VB_VCTL
        rts

; show the back picture; the game runs at 25 (30) pictures per second
flip    ldx back
        lda xdl_no,x
        vset VB_XDL0
        txa
        eor #1
        sta back
flip_w  jsr wait_frame
        lda FRAMES
        sec
        sbc lastf
        cmp #2
        bcc flip_w
        lda FRAMES
        sta lastf
        rts
xdl_no  dta 0,16

wait_frame
        lda FRAMES
wait_frame_w
        cmp FRAMES
        beq wait_frame_w
        rts

; overlay palette from video block A, page X of the window (768 bytes)
load_pal
        stx vp+1
        jsr vsel
        lda #1
        vset VB_PSEL
        lda #0
        vset VB_CSEL
        sta vp
        ldx #0
load_pal_l
        jsr load_pal_b
        vset VB_CR
        jsr load_pal_b
        vset VB_CG
        jsr load_pal_b
        vset VB_CB
        inx
        bne load_pal_l
        lda #$7f
        jmp vsel
load_pal_b
        ldy #0
        lda (vp),y
        inc vp
        bne load_pal_1
        inc vp+1
load_pal_1
        rts

; ------------------------------------------------------------ cartridge
; picture group A into the video memory
load_group
        tax
        lda grp_src,x           ; 4K blocks, counted from bank 4
        clc
        adc #GFX_BANK*2
        sta t0
        lda grp_dst,x
        sta t1
        lda grp_cnt,x
        sta t2
load_g1 lda t0
        lsr
        tax
        lda #>CART
        bcc load_g2
        lda #>[CART+$1000]
load_g2 sta CARTSEL,x
        ldx #0
load_g3 sta load_cc+2,x         ; sources of the 16 page copies
        clc
        adc #1
        inx
        inx
        inx
        inx
        inx
        inx
        cpx #96
        bne load_g3
        lda t1
        jsr vsel
        ldx #0
load_cc .rept 16
        lda CART+#*256,x
        sta MEMW+#*256,x
        .endr
        inx
        bne load_cc
        inc t0
        inc t1
        dec t2
        bne load_g1x
        sta $d580
        lda #$7f
        jmp vsel
load_g1x
        jmp load_g1
