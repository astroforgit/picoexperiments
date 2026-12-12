; Graphics: cartridge streams, pictures, VBXE blitter fills, text glyphs,
; palettes.
;
; The original draws on a 640x400 VGA screen with a second page and a
; memory page; here each is 640x200 HR in VRAM (V_PAGE0/1, V_MEMPG): an
; original y becomes y/2.  Routines here take Atari coordinates: x in
; pixels (0-639), y in lines.

V_PAGE0 = $00000
V_PAGE1 = $10000
V_MEMPG = $20000
V_FONT  = $50000
V_SAVE  = $60000            ; rectangles saved by host 7a            ; 256 glyphs x 32 bytes (8x8, HR nibbles)

; ------------------------------------------------------------ streams
; A stream runs to $BF00 of a bank and goes on at $8000 of the next.
; sr_open: A = bank, X/Y = address
sr_open sta srbank
        sta cbank
        sta CARTSEL
        stx srp
        sty srp+1
        rts

; next stream byte -> A (Y kept)
sr_get  sty srsy
        ldy #0
        lda (srp),y
        ldy srsy
        inc srp
        bne sr_g1
        inc srp+1
        pha
        lda srp+1
        cmp #$bf
        bne sr_g0
        lda #$80
        sta srp+1
        inc srbank
        lda srbank
        sta cbank
        sta CARTSEL
sr_g0   pla
        rts
sr_g1   cmp #0                  ; flags as the byte read
        rts

; ------------------------------------------------------------ VRAM address
; va = page (gpage: 0..2) base + y * 320 + x / 2   (A = y, X/Y = x)
vaddr   sta t0
        stx t2
        sty t3
        lsr t3                  ; x / 2
        ror t2
        ; y * 320 = y * 256 + y * 64
        lda #0
        sta t1
        lda t0
        asl
        rol t1
        asl
        rol t1
        asl
        rol t1
        asl
        rol t1
        asl
        rol t1
        asl
        rol t1                  ; t1:A = y * 64
        clc
        adc t2
        sta va0
        lda t1
        adc t0                  ; + y * 256
        sta va1
        lda gpage
        adc #0
        sta va2
        clc
        lda va1
        adc t3
        sta va1
        bcc *+4
        inc va2
        rts

; ------------------------------------------------------------ pictures
; pic_show: X/A = picture number -> on page gpage; C = 1 if missing.
; Its palette (if any) goes to pal_cur.
pic_show
        stx t0
        sta t1
        asl t0
        rol t1
        asl t0
        rol t1
        clc
        lda t0
        adc #<($8000+PIC_DIR)
        sta p0
        lda t1
        adc #>($8000+PIC_DIR)
        sta p0+1
        lda #DIR_BANK
        sta cbank
        sta CARTSEL
        ldy #3
        lda (p0),y
        bne pic_1
        jmp h_ptx               ; missing: a text picture? (scenes.json)
                                ; -> carry clear when its text was shown
pic_1   ldy #1
        lda (p0),y
        tax                     ; address
        iny
        lda (p0),y
        sta t2
        ldy #0
        lda (p0),y              ; bank
        ldy t2
        jsr sr_open
        ; header: x byte (word), y, width bytes (word), height, palette,
        ; 1 = rows KZ-compressed,
        ; then the PC's x, y, width, height (words) -> G+13E6..13EC
        ldx #0
pic_h   jsr sr_get
        sta pic_hd,x
        inx
        cpx #16
        bne pic_h
        ldx #7
pic_g   lda pic_hd+8,x
        sta G_BASE+$13e6,x
        dex
        bpl pic_g
        lda pic_hd+8            ; x / 8, width / 8
        ldx pic_hd+9
        jsr shr3
        sta G_BASE+$13ee
        stx G_BASE+$13ef
        lda pic_hd+12
        ldx pic_hd+13
        jsr shr3
        sta G_BASE+$13f0
        stx G_BASE+$13f1
        lda pic_hd+6
        beq pic_np
        ldx #0
pic_p   jsr sr_get
        ldy G_BASE+$1485        ; (2: keep the palette)
        cpy #2
        beq pic_p1
        sta pal_cur,x
pic_p1  inx
        cpx #48
        bne pic_p
        ldy G_BASE+$1485
        cpy #2
        beq pic_np
        jsr pal_tog
pic_np  ; destination of the first row
        lda pic_hd+0
        asl
        tax
        lda pic_hd+1
        rol
        tay
        lda pic_hd+2
        jsr vaddr
        lda pic_hd+7            ; compressed rows (src/kz.asm)
        beq pic_row
        jmp kz_pic
pic_row lda pic_hd+5
        bne pic_r1
        clc
        rts
pic_r1  jsr vseek
        lda pic_hd+3
        sta cnt0
        lda pic_hd+4
        sta cnt1
        jsr sr_to_v
        clc
        lda va0
        adc #<SCRW
        sta va0
        lda va1
        adc #>SCRW
        sta va1
        bcc *+4
        inc va2
        dec pic_hd+5
        jmp pic_row

; copy cnt1:cnt0 bytes from the stream to the window (vp, after vseek)
sr_to_v ldy #0
stv_l   lda cnt0
        ora cnt1
        beq stv_x
        lda (srp),y
        sta (vp),y
        inc srp
        bne stv_1
        inc srp+1
        lda srp+1
        cmp #$bf
        bne stv_1
        lda #$80
        sta srp+1
        inc srbank
        lda srbank
        sta cbank
        sta CARTSEL
stv_1   inc vp
        bne stv_2
        inc vp+1
        lda vp+1
        cmp #>(MEMW+$1000)
        bne stv_2
        jsr vnext
        ldy #0
stv_2   lda cnt0
        bne *+4
        dec cnt1
        dec cnt0
        jmp stv_l
stv_x   rts

pic_hd  :16 dta 0

; X:A >> 3 -> X:A
shr3    stx t7
        lsr t7
        ror
        lsr t7
        ror
        lsr t7
        ror
        ldx t7
        rts

; ------------------------------------------------------------ blitter
; bcb: 21-byte blitter control block in RAM; blit_go copies it to V_BCB
; and starts it (after the previous blit ended).
blit_wait
        ldy #VB_BLIT
bw_l    lda (VB),y              ; (any bit: still loading or running)
        bne bw_l
        rts

blit_go jsr blit_wait
        lda #(V_BCB >> 12) & $7f
        jsr vsel
        ldy #20
bg_l    lda bcb,y
        sta MEMW+(V_BCB & $fff),y
        dey
        bpl bg_l
        ldy #VB_BL0
        lda #<V_BCB
        sta (VB),y
        iny
        lda #>V_BCB
        sta (VB),y
        iny
        lda #^V_BCB
        sta (VB),y
        ldy #VB_BLIT
        lda #1
        sta (VB),y
        rts

bcb     dta 0,0,0, 0,0, 0       ; source, step y, step x
        dta 0,0,0, <SCRW,>SCRW, 1 ; dest, step y, step x
        dta 0,0, 0              ; width - 1, height - 1
        dta 0, 0, 0, 0, 0, 0    ; and, xor, collision, zoom, pattern, control

; dest steps of the screen (keeps A)
bcb_scr pha
        lda #<SCRW
        sta bcb+9
        lda #>SCRW
        sta bcb+10
        lda #1
        sta bcb+11
        pla
        rts

; fill bytes: dest va, width t4 bytes (1-256 as t4 = w - 1 low, t5 high),
; height t6 lines (h - 1), xor A, mode X  (source unused: and = 0)
bfill   sta bcb+16
        stx bcb+20
        jsr bcb_scr
        lda va0
        sta bcb+6
        sta bcb+0
        lda va1
        sta bcb+7
        sta bcb+1
        lda va2
        sta bcb+8
        sta bcb+2
        lda #0
        sta bcb+3
        sta bcb+4
        sta bcb+5
        sta bcb+15
        sta bcb+17
        sta bcb+18
        sta bcb+19
        lda t4
        sta bcb+12
        lda t5
        sta bcb+13
        lda t6
        sta bcb+14
        jmp blit_go

; rect_fill: x0 (rx0), y0 (ry0), x1 (rx1), y1 (ry1) inclusive, colour rcol,
; page gpage
rect_fill
        lda ry1
        sec
        sbc ry0
        bcs *+3
        rts
        sta t6
        lda rcol
        and #15
        sta rcol
        asl
        asl
        asl
        asl
        ora rcol
        sta rcolb               ; colour in both nibbles
        ; left edge: x0 odd -> right nibble of byte x0/2
        lda rx0
        and #1
        beq rf_m
        ldx rx0
        ldy rx0+1
        lda ry0
        jsr vaddr
        lda #0
        sta t4
        sta t5
        lda #$f0
        ldx #4
        jsr bfill
        lda rcol
        ldx #3
        jsr bfill
        inc rx0                 ; (odd: carries only from $xFF)
        bne *+4
        inc rx0+1
rf_m    ; right edge: x1 even -> left nibble of byte x1/2
        lda rx1
        and #1
        bne rf_c
        lda rx1+1
        ora rx1
        beq rf_x                ; x1 = 0 and even: nothing left
        ldx rx1
        ldy rx1+1
        lda ry0
        jsr vaddr
        lda #0
        sta t4
        sta t5
        lda #$0f
        ldx #4
        jsr bfill
        lda rcol
        asl
        asl
        asl
        asl
        ldx #3
        jsr bfill
        lda rx1
        bne *+4
        dec rx1+1
        dec rx1                 ; now odd
rf_c    ; middle: bytes x0/2 .. x1/2 (x0 even, x1 odd)
        lda rx1+1
        cmp rx0+1
        bne *+6
        lda rx1
        cmp rx0
        bcc rf_x
        ; width - 1 = (x1 - x0) / 2
        sec
        lda rx1
        sbc rx0
        sta t4
        lda rx1+1
        sbc rx0+1
        lsr
        ror t4
        sta t5
        ldx rx0
        ldy rx0+1
        lda ry0
        jsr vaddr
        lda rcolb
        ldx #0
        jsr bfill
rf_x    rts

; ------------------------------------------------------------ text
; draw glyph A at x (gx, pixels, even) y (gy, line) on gpage in colours
; tfg / tbg (tbg = $ff: transparent)
glyph   jsr bcb_scr
        sta t7
        ldx gx
        ldy gx+1
        lda gy
        jsr vaddr
        lda va0
        sta bcb+6
        lda va1
        sta bcb+7
        lda va2
        sta bcb+8
        ; source V_FONT + 32 * c
        lda t7
        asl
        asl
        asl
        asl
        asl
        sta bcb+0
        lda t7
        lsr
        lsr
        lsr
        clc
        adc #>V_FONT
        sta bcb+1
        lda #^V_FONT
        sta bcb+2
        lda #4
        sta bcb+3
        lda #0
        sta bcb+4
        sta bcb+13
        sta bcb+17
        sta bcb+18
        sta bcb+19
        lda #1
        sta bcb+5
        lda #3
        sta bcb+12
        lda #7
        sta bcb+14
        lda tbg
        bmi gl_tr
        eor tfg
        and #15
        sta t7
        asl
        asl
        asl
        asl
        ora t7
        sta bcb+15              ; and = (fg ^ bg) * $11
        lda tbg
        and #15
        sta t7
        asl
        asl
        asl
        asl
        ora t7
        sta bcb+16              ; xor = bg * $11
        lda #0
        sta bcb+20
        jmp blit_go
gl_tr   lda tfg
        and #15
        sta t7
        asl
        asl
        asl
        asl
        ora t7
        sta bcb+15
        lda #0
        sta bcb+16
        lda #6
        sta bcb+20
        lda gdim
        bne gl_dim
        jmp blit_go
; dimmed: a checker of the glyph (even rows left pixels, odd rows right)
gl_dim  lda bcb+15
        sta t7
        and #$f0
        sta bcb+15
        lda #8
        sta bcb+3               ; every other row
        lda #<(2*SCRW)
        sta bcb+9
        lda #>(2*SCRW)
        sta bcb+10
        lda #3
        sta bcb+14
        jsr blit_go
        lda t7
        and #$0f
        sta bcb+15
        clc
        lda bcb+0
        adc #4
        sta bcb+0
        clc
        lda bcb+6
        adc #<SCRW
        sta bcb+6
        lda bcb+7
        adc #>SCRW
        sta bcb+7
        bcc gl_d1
        inc bcb+8
gl_d1   jsr blit_go
        lda #<SCRW
        sta bcb+9
        lda #>SCRW
        sta bcb+10
        rts
gdim    dta 0

; ------------------------------------------------------------ palettes
; pal_set: X/A = 48 bytes R, G, B (8 bit) -> overlay palette 1, 0-15
pal_set jmp set_pal16

; fade: palette = pal_cur * level / 16  (A = level 0..16)
pal_level
        sta t6
        ldx #0
pl_l    lda pal_cur,x
        lsr
        lsr
        lsr
        lsr                     ; 0..15
        sta t5
        ldy t6
        lda #0
pl_m    dey
        bmi pl_d
        clc
        adc t5
        jmp pl_m
pl_d    sta pal_tmp,x           ; 0..240
        inx
        cpx #48
        bne pl_l
        ldx #<pal_tmp
        lda #>pal_tmp
        jmp set_pal16

; fade in (C = 0) or out (C = 1) over 16 steps, one per frame
pal_fade
        bcs pfa_out
pal_fin lda #0                  ; (fade in)
        sta pf_lv
pfa_in  lda pf_lv
        jsr pal_level
        jsr wait_frame
        inc pf_lv
        lda pf_lv
        cmp #17
        bne pfa_in
        rts
pfa_out lda #16
        sta pf_lv
pfa_o   lda pf_lv
        jsr pal_level
        jsr wait_frame
        dec pf_lv
        bpl pfa_o
        rts

pf_lv   dta 0
; pal_cur -> G+13F8 (the PC's palette: 16 words $0GRB), and back
pal_tog ldx #0
        ldy #0
ptg_l   lda pal_cur,x           ; R << 4 | B
        and #$f0
        sta t5
        lda pal_cur+2,x
        lsr
        lsr
        lsr
        lsr
        ora t5
        sta G_BASE+$13f8,y
        lda pal_cur+1,x         ; G
        lsr
        lsr
        lsr
        lsr
        sta G_BASE+$13f9,y
        inx
        inx
        inx
        iny
        iny
        cpy #32
        bne ptg_l
        rts
pal_cur :48 dta 0
pal_tmp :48 dta 0

; ------------------------------------------------------------ fonts
V_PFONT = $40000            ; proportional font (tools/media.py prop_font)

; proportional glyph A at gx (pixels), gy (line), colour tfg, transparent
; background; gx advances by the glyph's width
pglyph  jsr bcb_scr
        sta t7
        tax
        lda pwidth,x
        sta t6                  ; width in pixels
        lda gx
        and #1
        sta t5                  ; pixel offset 0 / 1
        lda gx
        and #$fe
        tax
        ldy gx+1
        lda gy
        jsr vaddr
        lda va0
        sta bcb+6
        lda va1
        sta bcb+7
        lda va2
        sta bcb+8
        lda t5
        lsr
        ror
        sta bcb+0               ; s * 128
        lda t7
        sta bcb+1
        lda #^V_PFONT
        sta bcb+2
        lda #9
        sta bcb+3
        lda #0
        sta bcb+4
        sta bcb+13
        sta bcb+16
        sta bcb+17
        sta bcb+18
        sta bcb+19
        lda #1
        sta bcb+5
        ; bytes - 1 = (width + offset - 1) / 2
        clc
        lda t6
        adc t5
        beq pg_x                ; empty glyph
        sec
        sbc #1
        lsr
        sta bcb+12
        lda #9
        sta bcb+14
        lda tfg
        and #15
        sta t7
        asl
        asl
        asl
        asl
        ora t7
        sta bcb+15
        lda #6
        sta bcb+20
        jsr blit_go
pg_x    clc
        lda gx
        adc t6
        sta gx
        bcc *+4
        inc gx+1
        rts

; width of string (p0) in the proportional font -> t0:t1 (pixels)
pstr_width
        lda #0
        sta t0
        sta t1
        ldy #0
psw_l   lda (p0),y
        beq psw_x
        tax
        lda pwidth,x
        clc
        adc t0
        sta t0
        bcc *+4
        inc t1
        iny
        bne psw_l
psw_x   rts

; rect_xor: like rect_fill, but XOR (mode 5) with colour rcol
rect_xor
        lda ry1
        sec
        sbc ry0
        bcs *+3
        rts
        sta t6
        lda rcol
        and #15
        sta rcol
        asl
        asl
        asl
        asl
        ora rcol
        sta rcolb
        lda rx0
        and #1
        beq rx_m
        ldx rx0
        ldy rx0+1
        lda ry0
        jsr vaddr
        lda #0
        sta t4
        sta t5
        lda rcol                ; right nibble only
        ldx #5
        jsr bfill
        inc rx0
rx_m    lda rx1
        and #1
        bne rx_c
        ldx rx1
        ldy rx1+1
        lda ry0
        jsr vaddr
        lda #0
        sta t4
        sta t5
        lda rcol
        asl
        asl
        asl
        asl
        ldx #5
        jsr bfill
        lda rx1
        bne *+4
        dec rx1+1
        dec rx1
rx_c    lda rx1+1
        cmp rx0+1
        bne *+6
        lda rx1
        cmp rx0
        bcc rx_x
        sec
        lda rx1
        sbc rx0
        sta t4
        lda rx1+1
        sbc rx0+1
        lsr
        ror t4
        sta t5
        ldx rx0
        ldy rx0+1
        lda ry0
        jsr vaddr
        lda rcolb
        ldx #5
        jsr bfill
rx_x    rts
