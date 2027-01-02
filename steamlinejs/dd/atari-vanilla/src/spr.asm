; ------------------------------------------------------------------
; Sprites. 64 banks (16 sprite sheets, 4 shifts) hold this same code at the
; same addresses next to their own tables, so that the loop may change the
; bank under its feet.
;   $A000 tiles, line by line   $A800 the same mirrored
;   $B000 ML MR VL VR WL WR     masks and values, left and right screen byte:
;                               V leaves the clothes to a player, W draws them
;   $B600 N0 N4 T0              bits for the player: clothes (left, right half
;                               of it), or all colours
; ------------------------------------------------------------------
        opt h-
        icl '../gen/ram-labels.asm'
        icl '../gen/shift.asm'
        org $A000
        ins '../gen/sprite-source.bin'
        ins '../gen/sprite-tables.bin'
SRCN = $A000
SRCF = $A800
ML = $B000
MR = $B100
VL = $B200
VR = $B300
WL = $B400
WR = $B500
NIB0 = $B600
NIB4 = $B700
TIB0 = $B800
        ert * <> $B900
        ert * <> SPR_START
; zero page of the loop (sprite number, column, lines into the tile row, ...)
z_i     = $1A
z_col   = $1B
z_dy    = $1C
z_key   = $1D                   ; object, window, palette of the last sprite
z_pl    = $20                   ; its player, $FF none
z_d     = $21
z_py    = $22
z_ly    = $23
z_cur   = $26
        lda #0                  ; ntp: this screen's map of tiles to restore
        sta ntp
        lda #>DIRTY0
        clc
        adc back
        sta ntp+1
        lda #$FF
        sta z_ly
        lda spr_bk
        sta z_cur
        ldx spr_i
        jmp sl_next
sl_go   ldx z_i
sl_skip dex
        dex
        dex
        dex
        cpx spr_end
        bne sl_next
        rts
sl_next ldy $0200,x
        cpy #$EF
        bcs sl_skip
        lda $0202,x
        and #$20                ; behind the background: hidden, as on VBXE
        bne sl_skip
        cpy z_ly                ; beside the last one?
        beq sl_same
        jsr new_line
        bcs sl_skip
sl_same stx z_i
        lda $0203,x
        clc
        adc r_fx
        ror
        sta z_col
        and #3
        ora spr_bk
        cmp z_cur
        beq sl_bank
        sta z_cur
        sta hwb
        tay
        sta CART,y              ; the same code goes on in the other bank
sl_bank lda z_col
        lsr
        lsr
        sta z_col
        ; these tiles must be restored in this screen's next picture
        clc
        adc r_wc
        and r_mask
        tax
        lda colbyte,x
        ora z_d
        tay
        lda (ntp),y
        ora two0,x
        sta (ntp),y
        lda z_dy
        beq sl_m2
        iny
        iny
        iny
        iny
        lda (ntp),y
        ora two0,x
        sta (ntp),y
sl_m2   lda two0,x
        cmp #128
        beq sl_wide
sl_m3   ldx z_i
        ; the tile's 8 bytes
        ldy $0201,x
        lda $0202,x
        asl
        bmi fe_f
        .rept 8
        lda SRCN+#*256,y
        sta src+#
        .endr
        bcs fe_u
        bcc fe_x
; the tile's second column lies in the next byte of the map, or in byte 0
sl_wide inx
        txa
        and r_mask
        tax
        lda colbyte,x
        ora z_d
        tay
        lda (ntp),y
        ora #1
        sta (ntp),y
        lda z_dy
        beq sl_m3
        iny
        iny
        iny
        iny
        lda (ntp),y
        ora #1
        sta (ntp),y
        bne sl_m3
fe_f    .rept 8
        lda SRCF+#*256,y
        sta src+#
        .endr
        bcc fe_x
fe_u    .rept 4                 ; upside down
        lda src+#
        ldy src+7-#
        sta src+7-#
        sty src+#
        .endr
        ; who draws the clothes? Mostly the same as for the last sprite
fe_x    lda $0202,x
        and #$1B
        ora SPOBJ,x
        cmp z_key
        beq sl_k
        sta z_key
        jsr who
sl_k    lda z_pl
        jmi plain
        ldy z_col               ; not over the right edge
        cpy #32
        jcs plain
        lda $0202,x
        ldy z_py
        and #4
        bne pl_r
        .rept 8
        ldx src+#
        lda NIB0,x
        beq *+6
        ora (pmp),y
        sta (pmp),y
        .if #<7
        iny
        .endif
        .endr
        jmp dr_a
pl_r    .rept 8
        ldx src+#
        lda NIB4,x
        beq *+6
        ora (pmp),y
        sta (pmp),y
        .if #<7
        iny
        .endif
        .endr

; one line: value tables, number
        .macro sline LEFT,RIGHT,N
        ldx src+:3
        beq skip
        lda (lp+2*:3),y
        and ML,x
        ora :1,x
        sta (lp+2*:3),y
        .if SHIFT
        iny
        lda (lp+2*:3),y
        and MR,x
        ora :2,x
        sta (lp+2*:3),y
        dey
        .endif
skip
        .endm
dr_a    ldy z_col
        sline VL VR 0
        sline VL VR 1
        sline VL VR 2
        sline VL VR 3
        sline VL VR 4
        sline VL VR 5
        sline VL VR 6
        sline VL VR 7
        jmp sl_go
plain   lda spr_txt
        jne on_text
        ldy z_col
        sline WL WR 0
        sline WL WR 1
        sline WL WR 2
        sline WL WR 3
        sline WL WR 4
        sline WL WR 5
        sline WL WR 6
        sline WL WR 7
        jmp sl_go

; on a line of text (ANTIC 2) only a player can show a sprite: number 0
on_text ldx z_i
        lda #0
        jsr player
        lda #$FF
        sta z_key
        ldx back                ; its place
        beq ot_1
        ldx #4
ot_1    ldy z_i
        lda $0203,y
        lsr
        clc
        adc #64
        sta hpos,x
        ldy z_py
        ldx #0
ot_3    stx zt
        lda src,x
        tax
        lda TIB0,x
        ora (pmp),y
        sta (pmp),y
        iny
        ldx zt
        inx
        cpx #8
        bne ot_3
        jmp sl_go

; Y = a new line of sprites: everything that depends on it. C = 1: not in
; the picture. X is kept
new_line
        stx z_i
        sty z_ly
        tya
        clc
        adc spr_pk
        sta z_py
        tya
        clc
        adc spr_yk
        cmp spr_max
        jcs nl_out
        tay
        and #7
        sta z_dy
        tax
        tya
        lsr
        and #$FC
        tay                     ; row * 4
        lda ROWD,y
        sta z_d
        lda ROWT,y
        sta spr_txt
        lda ROWBAND,y
        sta spr_b1
        sta spr_b2
        lda #$FF
        sta z_key
        ; the addresses of the 8 lines
        lda ROWLO,y
        clc
        adc line40,x
        sta lp
        lda ROWHI,y
        adc line40h,x
        tax
        stx lp+1
        lda lp
        .rept 7
        adc #40
        bcc *+4
        inx
        clc
        sta lp+2+2*#
        stx lp+3+2*#
        .endr
        lda z_dy
        beq nl_flag
        ; it reaches into the next row: 320 bytes further?
        lda ROWBAND+4,y
        sta spr_b2
        lda ROWLO,y
        eor #$40
        cmp ROWLO+4,y
        bne nl_cut
        lda ROWLO,y
        cmp #$C0                ; (carry of + $140)
        lda ROWHI,y
        adc #1
        cmp ROWHI+4,y
        beq nl_flag
nl_cut  lda #8                  ; no: the rest lies in another slot
        sec
        sbc z_dy
        asl
        tax
        sty kb
        lda ROWLO+4,y
        pha
        lda ROWHI+4,y
        tay
        pla
        clc
nl_c1   sta lp,x
        sty lp+1,x
        adc #40
        bcc nl_c2
        iny
nl_c2   inx
        inx
        cpx #16
        bcc nl_c1
        ldy kb
nl_flag ldx ROWR,y
        ldy z_dy
        lda back
        bne nl_f1
        lda #1
        sta ROWD0,x
        cpy #0
        beq nl_ok
        sta ROWD0+1,x
        bne nl_ok
nl_f1   sta ROWD1,x
        cpy #0
        beq nl_ok
        sta ROWD1+1,x
nl_ok   lda r_mask              ; two nametables side by side
        cmp #63
        bne nl_ok1
        lda #1
        ldy back
        bne nl_ok2
        sta ROWD0+32,x
        sta ROWD0+33,x
        bne nl_ok1
nl_ok2  sta ROWD1+32,x
        sta ROWD1+33,x
nl_ok1  clc
        ldx z_i
        rts
nl_out  lda #$FF                ; (ask again for the next one)
        sta z_ly
        sec
        ldx z_i
        rts

; A = object * 32 + window * 8 + palette: z_pl = its player. X is kept
who     ldy spr_txt
        bne wh_no
        tay
        and #$14                ; no object, or outside its windows
        bne wh_no
        tya
        lsr
        lsr
        lsr
        lsr                     ; object * 2, C = window 2
        and #$0E
        adc #0
        tay
        lda ply,y
        bpl player
wh_no   lda #$FF
        sta z_pl
        rts

; A = player, X = sprite: its colour, the lines used
player  sta z_pl
        tay
        lda $0202,x
        and #3
        tax
        lda clothes,x
        sta spr_q
        lda pmhead,y
        sta pmp+1
        lda clrow,y             ; colour table of the player and screen
        ora spr_cb
        sta spr_cm
        ora spr_b2
        tax
        lda spr_q
        sta CPM,x
        lda spr_b1
        ora spr_cm
        tax
        lda spr_q
        sta CPM,x
        tya
        ldx back
        beq pl_0
        ora #4
pl_0    tax
        lda z_py
        cmp pmlo,x
        bcs pl_1
        sta pmlo,x
pl_1    adc #7
        cmp pmhi,x
        bcc pl_2
        sta pmhi,x
pl_2    ldx z_i
        rts

line40  :9 dta <(#*40)
line40h :9 dta >(#*40)
colbyte :64 dta [#&31]/8+[#/32]*128
two0    :8 dta 3,6,12,24,48,96,192,128
clrow   dta 0,64,128,192
        .print 'sprite code end ', *
        ert * > $BFE0
