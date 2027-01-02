; ------------------------------------------------------------------
; The system bank: controls (called in the vertical blank) and the renderer.
; A picture is drawn into the hidden screen, from what has changed since that
; screen was drawn last: tiles, new columns and rows, tiles under sprites.
; ------------------------------------------------------------------
        opt h-
        icl '../gen/ram-labels.asm'
        org $A000
        jmp render
        jmp read_input

render  .rept ZSAVE
        lda $00+#
        sta rend_zp+#
        .endr
        inc drawn
        jsr title_credit
        jsr view
        jsr row_table
        jsr clear_players
        jsr new_columns
        jsr characters
        jsr draw_rows
        lda r_mode
        bne re_1
        jsr hide_mark
        jsr draw_status
re_1    jsr bands
        ldx back
        lda dl_dirty
        and screen_bit,x
        ora r_redo
        beq re_2
        jsr colour_sources
        jsr display_list
re_2    jsr colours
        jsr sprites
        ; done: remember what this screen shows, hand it over
        ldx back
        lda r_mode
        sta b_mode,x
        lda r_top
        sta b_top,x
        lda r_fy
        sta b_fy,x
        lda r_x
        sta b_x,x
        lda #1
        sta b_ok,x
        lda r_fx
        lsr
        eor #$FF
        clc
        adc #5                  ; 4 - fine scroll
        sta hscr,x
        lda screen_bit,x
        eor #$FF
        and any_dirty
        sta any_dirty
        lda #0
        sta pal_dirty
        .rept ZSAVE
        lda rend_zp+#
        sta $00+#
        .endr
        lda #1
        sta pending
        rts
screen_bit dta 1,2

; ---- the title screen: one line of our own instead of the licence lines
title_credit
        lda bg_bank
        cmp #27
        bne tc_x
        lda NT_B+25*32+10
        cmp #$DB                ; the L of LICENSED: the original is complete
        bne tc_x
        ldx #31
tc_1    lda #0
        sta NT_B+20*32,x
        sta NT_B+21*32,x
        sta NT_B+25*32,x
        sta NT_B+27*32,x
        lda credit_text,x
        sta NT_B+23*32,x
        lda #$FF                ; rows 20-27 again, on both screens
        sta DIRTY0+128+20*4,x
        sta DIRTY1+128+20*4,x
        dex
        bpl tc_1
        ldx #7
tc_2    sta ROWD0+32+20,x
        sta ROWD1+32+20,x
        dex
        bpl tc_2
tc_x    rts
; "ATARI CONVERSION ASTROFOR": A = $D0
credit_text
        :4 dta 0
        dta $D0,$E3,$D0,$E1,$D8,0,$D2,$DE,$DD,$E5,$D4,$E1,$E2,$D8,$DE,$DD,0
        dta $D0,$E2,$E3,$E1,$DE,$D5,$DE,$E1
        :3 dta 0
        ert *-credit_text <> 32

; ---- what to show: r_*
view    ldx #0
        lda hud_age
        cmp #4
        bcc vi_1
        inx
vi_1    stx r_mode
        ldy #31
        lda mirror
        cmp #2
        bne vi_2
        ldy #63
vi_2    sty r_mask
        lda lat_x
        and #7
        sta r_fx
        lda lat_ctrl
        lsr                     ; nametable bit for x
        lda lat_x
        ror
        lsr
        lsr
        and r_mask
        sta r_wc
        ; the ring position moves with it, the short way
        sec
        sbc r_x
        and r_mask
        sta zt
        lda r_mask
        lsr
        cmp zt
        bcs vi_3
        lda r_mask              ; to the left
        eor #$FF
        ora zt
        sta zt
vi_3    lda r_x
        clc
        adc zt
        sta r_x
        sec
        sbc #4
        cmp #206
        bcc vi_4
        lda r_wc                ; out of the ring: start again in the middle
        clc
        adc #64
        sta r_x
vi_4    ; the top row
        ldx r_mode
        lda lat_y
        clc
        adc top_line,x
        sta zt
        lda #0
        rol
        sta bits
        lda lat_ctrl
        and #2
        beq vi_5
        lda mirror
        cmp #2
        beq vi_5
        lda zt
        clc
        adc #240
        sta zt
        bcc vi_5
        inc bits
vi_5    lda zt
        and #7
        sta r_fy
        lsr bits
        ror zt
        lda zt
        lsr
        lsr
        cmp #60
        bcc vi_6
        sbc #60
vi_6    sta r_top
        ldy #25
        lda r_fy
        ora r_mode
        bne vi_7
        dey
        lda bg_bank             ; the arena has a third status line instead
        cmp #26                 ; of its empty last row
        bne vi_7
        dey
vi_7    sty r_rows
        ; has the layout of this screen changed?
        ldx back
        ldy #0
        lda b_ok,x
        beq vi_all
        lda r_mode
        cmp b_mode,x
        bne vi_all
        lda r_top
        cmp b_top,x
        bne vi_r
        lda r_fy
        cmp b_fy,x
        bne vi_r
        lda r_x
        cmp b_x,x
        beq vi_k
vi_r    iny
vi_k    sty r_redo
        rts
vi_all  lda #1
        sta r_redo
        lda #$FF                ; no row is valid
        ldy #24
        cpx #0
        bne vi_a1
vi_a0   sta SLOTROW,y
        dey
        bpl vi_a0
        bmi vi_a2
vi_a1   sta SLOTROW+$800,y
        dey
        bpl vi_a1
vi_a2   lda col_dirty
        ora #3
        sta col_dirty
        rts
top_line dta 8,16

; ---- the tables of the rows on the screen, one more for sprites that reach
; out of the last; rows that came into the picture are drawn whole
row_table
        lda r_redo
        ora r_mode
        jne rt_new
        lda r_top               ; are they those of the other screen?
        cmp t_top
        jne rt_new
        lda r_x
        cmp t_x
        jne rt_new
        lda r_rows
        cmp t_rows
        jne rt_new
        lda back
        cmp t_back
        jeq rt_x
        sta t_back
        .rept 26
        lda ROWHI+4*#
        eor #$20
        sta ROWHI+4*#
        .endr
        ldy t_24
rt_e    cpy #104
        bcs rt_x
rt_f    lda ROWHI,y             ; slot 24: +$800 instead of +$2000
        eor #$28
        sta ROWHI,y
        tya
        clc
        adc #100
        tay
        bcc rt_e
rt_x    rts
rt_new  lda r_top
        sta t_top
        lda r_x
        sta t_x
        lda r_rows
        sta t_rows
        lda back
        sta t_back
        lda #104
        sta t_24                ; the first row in a slot 24
rt_all
        ldx #0                  ; i * 4
        stx row_i
        lda back
        beq *+4
        lda #$20
        sta bits
        ldy r_top
rt_1    lda slot_lo,y
        clc
        adc r_x
        sta ROWLO,x
        lda slot_hi,y
        adc #0
        adc bits
        cpy #24                 ; the slots 24 lie elsewhere: +$800
        beq rt_24
        cpy #49
        bne rt_2
rt_24   cpx #100
        bcs *+5
        stx t_24
        ldy bits
        beq rt_2b
        sec
        sbc #$18
rt_2b
rt_2    sta ROWHI,x
        lda r_top
        clc
        adc row_i
        cmp #60
        bcc rt_3
        sbc #60
rt_3    tay
        lda row_dirty,y
        sta ROWD,x
        lda row_index,y
        sta ROWR,x
        ; is this row in its slot?
        stx zt
        lda slot_no,y
        tax
        lda back
        bne rt_s1
        lda SLOTROW,x
        jmp rt_s2
rt_s1   lda SLOTROW+$800,x
rt_s2   sta colm
        and #$7F
        sty t0
        cmp t0
        beq rt_ok
        lda row_i               ; (the extra row is not drawn)
        cmp r_rows
        bcs rt_ok
        tya
        sta colm
        ldy back
        bne rt_s3
        sta SLOTROW,x
        beq rt_s4
rt_s3   sta SLOTROW+$800,x
rt_s4   ldx zt
        jsr whole_row
rt_ok   ldx zt
        lda colm                ; bit 7: text
        asl
        lda #0
        rol
        sta ROWT,x
        ldy t0
        iny
        cpy #60
        bcc rt_4
        ldy #0
rt_4    inx
        inx
        inx
        inx
        inc row_i
        lda r_rows
        cmp row_i
        jcs rt_1
        rts

; X = i * 4: draw all tiles of this row
whole_row
        ldy ROWD,x
        lda back
        bne wr_1
        lda #$FF
        sta DIRTY0,y
        sta DIRTY0+1,y
        sta DIRTY0+2,y
        sta DIRTY0+3,y
        ldy ROWR,x
        sta ROWD0,y
        lda r_mask
        cmp #63
        bne wr_x
        ldy ROWD,x
        lda #$FF
        sta DIRTY0+128,y
        sta DIRTY0+129,y
        sta DIRTY0+130,y
        sta DIRTY0+131,y
        ldy ROWR,x
        sta ROWD0+32,y
        rts
wr_1    lda #$FF
        sta DIRTY1,y
        sta DIRTY1+1,y
        sta DIRTY1+2,y
        sta DIRTY1+3,y
        ldy ROWR,x
        sta ROWD1,y
        lda r_mask
        cmp #63
        bne wr_x
        ldy ROWD,x
        lda #$FF
        sta DIRTY1+128,y
        sta DIRTY1+129,y
        sta DIRTY1+130,y
        sta DIRTY1+131,y
        ldy ROWR,x
        sta ROWD1+32,y
wr_x    rts

; ---- the picture moved sideways: draw the columns that came in
new_columns
        ldx back
        lda r_x
        sec
        sbc b_x,x
        beq wr_x
        bcs nc_r
        eor #$FF                ; to the left: columns 1 to n
        clc
        adc #1
        ldy #1
        bne nc_1
nc_r    pha                     ; to the right: columns 33-n to 32
        eor #$FF
        clc
        adc #34
        tay
        pla
nc_1    cmp #32
        bcc nc_2
        ldx #0                  ; everything is new
nc_a    txa
        pha
        jsr whole_row
        pla
        tax
        inx
        inx
        inx
        inx
        txa
        lsr
        lsr
        cmp r_rows
        bcc nc_a
        rts
nc_2    sta zt                  ; zt columns from screen column Y on
        lda #0
        ldx #7
nc_z    sta src,x
        dex
        bpl nc_z
nc_3    tya
        clc
        adc r_wc
        and r_mask
        pha
        and #7
        tax
        lda bit_of,x
        sta bits
        pla
        lsr
        lsr
        lsr
        tax                     ; 0-3, 4-7 in the second nametable
        lda src,x
        ora bits
        sta src,x
        iny
        dec zt
        bne nc_3
        ldx #0
nc_4    stx zt
        lda ROWR,x
        tay
        lda ROWD,x
        ldx back
        bne nc_s1
        tax
        lda #1
        sta ROWD0,y
        .rept 4
        lda DIRTY0+#,x
        ora src+#
        sta DIRTY0+#,x
        .endr
        lda r_mask
        cmp #63
        bne nc_n
        lda #1
        sta ROWD0+32,y
        .rept 4
        lda DIRTY0+128+#,x
        ora src+4+#
        sta DIRTY0+128+#,x
        .endr
        jmp nc_n
nc_s1   tax
        lda #1
        sta ROWD1,y
        .rept 4
        lda DIRTY1+#,x
        ora src+#
        sta DIRTY1+#,x
        .endr
        lda r_mask
        cmp #63
        bne nc_n
        lda #1
        sta ROWD1+32,y
        .rept 4
        lda DIRTY1+128+#,x
        ora src+4+#
        sta DIRTY1+128+#,x
        .endr
nc_n    lda zt
        clc
        adc #4
        tax
        lsr
        lsr
        cmp r_rows
        jcc nc_4
        rts
bit_of  dta 1,2,4,8,16,32,64,128

; ---- the character set of this tile sheet
characters
        lda bg_bank
        cmp chars_bank
        beq ch_x
        sta chars_bank
        ldy #12
        jmp bg_call
ch_x    rts
; Y = entry of sheet 0 in bg.asm
bg_call lda bg_bank
        and #1
        beq bc_1
        iny
        iny
        iny
bc_1    tya
        tax
        ldy #$B8
        lda bg_bank
        and #15
        lsr
        clc
        adc #BANK_BG
        jmp callb

; ---- the tiles of the visible rows
draw_rows
        ; row 0 of a nametable below row 29 of the other: sprites marked
        ; "row 30"
        ldy r_top
        lda slot30,y
        jeq dr_0                ; it is the top row
        lsr
        lsr
        cmp r_rows
        jcs dr_0
        lda slot30,y
        tax
        stx row_i
        ldy ROWD,x
        tya
        clc
        adc #120-128
        tax
        lda back
        bne dr_m1
        .rept 4
        lda DIRTY0+#,x
        ora DIRTY0+#,y
        sta DIRTY0+#,y
        lda #0
        sta DIRTY0+#,x
        .endr
        beq dr_m2
dr_m1   .rept 4
        lda DIRTY1+#,x
        ora DIRTY1+#,y
        sta DIRTY1+#,y
        lda #0
        sta DIRTY1+#,x
        .endr
dr_m2   ldx row_i
        ldy ROWR,x
        lda #1
        ldx back
        bne dr_m3
        sta ROWD0,y
        bne dr_0
dr_m3   sta ROWD1,y
dr_0    lda r_rows
        asl
        asl
        sta dr_end
        ldx #0
        lda r_mask
        cmp #63
        beq dr_w
        lda back
        bne dr_1b
dr_1a   ldy ROWR,x
        lda ROWD0,y
        bne dr_row
dr_1n   inx
        inx
        inx
        inx
        cpx dr_end
        bcc dr_1a
        rts
dr_1b   ldy ROWR,x
        lda ROWD1,y
        bne dr_row
        inx
        inx
        inx
        inx
        cpx dr_end
        bcc dr_1b
        rts
dr_row  stx row_i
        lda #0
        jsr one_row
        ldx row_i
        lda back
        beq dr_1n
        inx
        inx
        inx
        inx
        cpx dr_end
        bcc dr_1b
        rts
dr_w    stx row_i
        lda #0
        jsr one_row
        ldx row_i
        lda #128
        jsr one_row
        lda row_i
        clc
        adc #4
        tax
        cpx dr_end
        bcc dr_w
        rts

; X = i * 4, A = 0 or 128: the second nametable beside the first
one_row sta bits
        lsr
        lsr
        clc
        adc ROWR,x
        tay
        lda back
        bne or_1
        lda ROWD0,y
        jeq or_x
        lda #0
        sta ROWD0,y
        beq or_2
or_1    lda ROWD1,y
        jeq or_x
        lda #0
        sta ROWD1,y
or_2    jsr row_source
        ; text or picture?
        ldx row_i
        lda r_mode
        beq or_3
        jsr text_row
        cmp ROWT,x
        beq or_3
        sta ROWT,x              ; it changes: all of the row
        lda #1
        sta r_redo
        lda ROWT,x
        jsr slot_type
        ldx row_i
        ldy ROWD,x
        lda back
        bne or_31
        lda #$FF
        .rept 4
        sta DIRTY0+#,y
        .endr
        bne or_3
or_31   lda #$FF
        .rept 4
        sta DIRTY1+#,y
        .endr
or_3    lda ROWD,x
        clc
        adc bits
        tay
        lda back
        bne or_4
        .rept 4
        lda DIRTY0+#,y
        sta t0+#
        lda #0
        sta DIRTY0+#,y
        .endr
        beq or_5
or_4    .rept 4
        lda DIRTY1+#,y
        sta t0+#
        lda #0
        sta DIRTY1+#,y
        .endr
or_5    lda ROWLO,x
        sta lp
        lda ROWHI,x
        sta lp+1
        lda bits                ; column k of the shadow -> column of the screen
        lsr
        lsr
        clc
        sbc r_wc                ; - (r_wc + 1)
        sta colk
        lda ROWT,x
        jne text_tiles
        ldy #0
        jmp bg_call
or_x    rts

; Y = ROWR index (+32): ntp = this row of the shadow nametable
row_source
        tya
        and #31
        sta zt
        cpy #32
        lda #0
        rol
        asl
        asl
        ora #>NT_A
        sta ntp+1
        lda zt
        lsr
        lsr
        lsr
        ora ntp+1
        sta ntp+1
        lda zt
        asl
        asl
        asl
        asl
        asl
        sta ntp
        rts

; A = 1: nothing but letters in this row, and at least one. X kept
text_row
        ldy #31
        lda #0
        sta zt
tr_1    lda (ntp),y
        beq tr_2
        sec
        sbc #$D0
        bcc tr_no
        stx colm
        tax
        lda letters,x
        beq tr_no2
        ldx colm
        inc zt
tr_2    dey
        bne tr_1
        lda zt
        beq tr_no
        lda #1
        rts
tr_no2  ldx colm
tr_no   lda #0
        rts
; $D0-$FF: A-Z, digits, dots (the title's sheet has pictures in the others)
letters :26 dta 1
        dta 0
        :9 dta 1
        dta 0,0
        :10 dta 1-((#=0)|(#=1)|(#=3)|(#=7)|(#=8)|(#=9))

; A = type of the row ROWR: kept with the slot
slot_type
        lsr
        ror
        sta zt
        ldy ROWR,x
        tya
        cmp #32
        bcc st_1
        sbc #2
st_1    sta colm                ; row 0-59
        tay
        ora zt
        ldx slot_no,y
        ldy back
        bne st_2
        sta SLOTROW,x
        rts
st_2    sta SLOTROW+$800,x
        rts

; the letters of a text row at lp
text_tiles
        ldy #0                  ; left of column 1: nothing
        tya
        sta (lp),y
        ldx #3
tt_b    lda t0,x
        bne tt_c
tt_n    dex
        bpl tt_b
        rts
tt_c    sta bits
        stx kb
        txa
        asl
        asl
        asl
        sta colm
tt_l    lsr bits
        bcc tt_s
        ldy colm
        lda (ntp),y
        cmp #$C0
        bcs tt_0
        lda #0
tt_0    bne tt_1                ; character 0 is the blank: its own picture
        bcc tt_1                ; is kept in an unused one
        lda #$EF
tt_1    and #$3F
        tax
        tya
        clc
        adc colk
        and #31
        tay
        iny
        txa
        sta (lp),y
tt_s    inc colm
        lda bits
        bne tt_l
        ldx kb
        jmp tt_n

; ---- the factory (mission 1, second part) has a tile in the empty floor that
; marked the split of the NES screen, under a black sprite
hide_mark
        lda $3D
        bne hm_x
        ldy $3E
        dey
        bne hm_x
        lda ROWR+23*4
        cmp #32+24
        bne hm_x
        lda ROWLO+23*4
        sta lp
        lda ROWHI+23*4
        sta lp+1
        lda #31
        sec
        sbc r_wc
        and r_mask
        cmp #32
        bcs hm_x
        tay
        ldx #8
hm_1    lda #0
        sta (lp),y
        lda lp
        clc
        adc #40
        sta lp
        bcc *+4
        inc lp+1
        dex
        bne hm_1
hm_x    rts

; ---- the two status lines: rows 26 and 27 of their nametable. X = its number
draw_status
        ldx hud_nt
        lda nt_phys4,x
        lsr
        lda #26
        bcc ds_0
        lda #32+26
ds_0    sta row_i
        ldx #<HUDTXT
        jsr ds_row
        inc row_i
        ldx #<HUDTXT+32
        jsr ds_row
        lda bg_bank             ; the arena of mode B: energy
        cmp #26
        jne ds_x0
        inc row_i
        ldx #<HUDTXT3
        lda #>HUDTXT3
        bne ds_r1
ds_row  lda #>HUDTXT
ds_r1   stx lp
        sta lp+1
        ldy row_i
        lda back
        bne ds_1
        lda ROWD0,y
        beq ds_x
        lda #0
        sta ROWD0,y
        tya
        asl
        asl
        tax
        .rept 4
        lda DIRTY0+#,x
        sta t0+#
        lda #0
        sta DIRTY0+#,x
        .endr
        beq ds_2
ds_1    lda ROWD1,y
        beq ds_x
        lda #0
        sta ROWD1,y
        tya
        asl
        asl
        tax
        .rept 4
        lda DIRTY1+#,x
        sta t0+#
        lda #0
        sta DIRTY1+#,x
        .endr
ds_x0   rts
ds_2    jsr row_source
        lda t0                  ; column 0 is never seen
        and #$FE
        sta t0
        lda #31
        sta colk
        jmp text_tiles
ds_x    rts

; ---- the players of this screen's last picture
clear_players
        lda #0
        sta pmp
        ldx back
        beq *+4
        ldx #4
        lda back
        asl
        asl
        asl
        ora #>PM0+4
        sta pmp+1
        ldy #0
cp_0    sta pmhead,y
        clc
        adc #1
        iny
        cpy #4
        bne cp_0
        sty zt
cp_1    ldy pmlo,x
        cpy #$FF
        beq cp_3
        lda pmhi,x
        sta bits
cp_2    lda #0                  ; 8 lines at a time
        .rept 8
        sta (pmp),y
        iny
        .endr
        cpy bits
        bcc cp_2
        beq cp_2
        lda #$FF
        sta pmlo,x
        lda #0
        sta pmhi,x
cp_3    inx
        inc pmp+1
        dec zt
        bne cp_1
        rts

; ---- which palette covers most of a band of two tile rows
bands   lda band_dirty
        jeq ba_x
        bmi ba_all
        lda #2                  ; changed ones, two at most
        sta colm
        ldx #0
ba_3    lda ROWR,x
        lsr
        tay
        lda band_new,y
        bne ba_5
ba_4    inx
        inx
        inx
        inx
        txa
        lsr
        lsr
        cmp r_rows
        bcc ba_3
        lda colm                ; or the next one
        cmp #2
        jne ba_x
        dec band_dirty
        ldx bandn
        jmp ba_6
ba_5    lda #0
        sta band_new,y
        stx row_i
        lda colm
        pha
        jsr one_band
        pla
        sta colm
        ldx row_i
        dec colm
        bne ba_4
        rts
ba_6
        inx
        inx
        txa
        cmp r_rows
        bcc ba_1
        lda #0
ba_1    sta bandn
        asl
        asl
        tax
        jmp one_band
ba_all  lda #0
        sta band_dirty
        ldx #31
ba_7    sta band_new,x
        dex
        bpl ba_7
        ldx #0
ba_2    stx row_i
        jsr one_band
        lda row_i
        clc
        adc #8
        tax
        lsr
        lsr
        cmp r_rows
        bcc ba_2
        ldx r_rows              ; the band that is cut by the bottom
        dex
        txa
        asl
        asl
        tax
; X = i * 4
one_band
        lda ROWT,x
        jne ba_x
        lda ROWR,x
        and #$FE
        tay
        lsr
        sta colk
        jsr row_source
        tya
        and #2
        beq *+4
        lda #4
        pha
        lda ntp+1
        ora #3
        sta lp+1
        tya
        and #31
        lsr
        lsr
        asl
        asl
        asl
        ora #$C0
        sta lp
        pla
        sta zt
        ldy colk
        lda BPAL,y
        sta band_p
        ldx bg_bank             ; title, choice of fighters: by hand
        cpx #27
        bne ob_0
        tya
        eor #16+3               ; the two bands of the logo
        beq ob_01
        cmp #7
        bne ob_1
ob_01   lda #$15
        sta band_p
        bne ob_2
ob_0    cpx #31
        bne ob_1
        lda NT_B+$3D0
        cmp #$BB
        bne ob_1
        tya
        and #15
        tax
        lda choice_p,x
        bmi ob_1
        sta band_p
        bpl ob_2
ob_1    ldy #6
        jsr bg_call
        lda band_p
        and #3
        cmp #2
        bne ob_2
        lda bg_bank
        cmp #17                 ; the factory: two moving colours for the belt,
        bne ob_3                ; the third for the wall behind the pit: BELT in
        lda #$3A                ; tools/gfx.py
        sta band_p
ob_3    cmp #21                 ; the cave: the game swaps the light and the dark
        bne ob_2                ; colour of the waterfall all the time. The wall
        lda band_p              ; and the figures must not take part in it
        eor #3                  ; palette 2 -> 1
        sta band_p
ob_2
        ldy colk
        lda band_p
        cmp BPAL,y
        beq ba_x
        sta BPAL,y
        lda #3
        sta col_dirty
        sta dl_dirty
ba_x    rts

; rows of the choice of fighters: frame, hair, skin, names (palette * $15)
choice_p
        dta $FF,$FF,$FF,$3F,$00,$00,$15,$15,$3F,$00,$00,$15,$15,$3F,$3F,$3F

; ---- number the colour changes: one before every band, and wherever text
; begins or ends
colour_sources
        ldx back
        lda screen_bit,x
        eor #$FF
        and dl_dirty
        sta dl_dirty
        ldy #0                  ; change number
        ldx #0
cs_1    tya
        sta ROWBAND,x
        txa
        lsr
        lsr
        cmp r_rows
        bcs cs_x
        lda ROWR+4,x
        lsr
        bcc cs_2
        lda ROWT,x
        cmp ROWT+4,x
        beq cs_3
cs_2    lda ROWT,x              ; the same colours go on?
        ora ROWT+4,x
        bne cs_4
        stx zt
        lda ROWR,x
        lsr
        tax
        lda BPAL,x
        sta bits
        ldx zt
        lda ROWR+4,x
        lsr
        tax
        lda BPAL,x
        ldx zt
        cmp bits
        beq cs_3
        lda r_fy                ; no change between rows if one of them is a
        cmp #7                  ; single line: two changes on lines next to
        bne cs_5                ; each other are more than the 6502 can do
        cpx #0
        beq cs_3
cs_5    cmp #1
        bne cs_4
        txa
        lsr
        lsr
        adc #2
        cmp r_rows
        beq cs_3
cs_4    iny
cs_3    inx
        inx
        inx
        inx
        bne cs_1
cs_x    rts

; ---- the display list of this screen
display_list
        lda #0
        sta sp1
        lda back
        asl
        asl
        asl
        ora #>DL0
        sta sp1+1
        lda #$70                ; 24 empty lines; 16 on NTSC, where a normal
        tay                     ; screen ends with line 231
        ldx #$70
        bit ntsc
        bpl *+6
        ldy #$60
        ldx #$00
        sty bits
        ldy #0
        sta (sp1),y
        iny
        lda bits
        sta (sp1),y
        iny
        txa
        sta (sp1),y
        lda #3
        sta sp1
        ldx #0
dl_1    stx row_i
        ldy #0
        lda ROWT,x
        jne dl_text
        lda #8
        sta zt                  ; lines of this row
        lda ROWLO,x
        sec
        sbc #3
        sta lp
        lda ROWHI,x
        sbc #0
        sta lp+1
        lda r_fy
        beq dl_3
        cpx #0
        bne dl_2
        tax                     ; the first row begins at line r_fy
        lda lp
        clc
        adc fine_lo,x
        sta lp
        lda lp+1
        adc fine_hi,x
        sta lp+1
        lda #8
        sec
        sbc r_fy
        sta zt
        ldx #0
        beq dl_3
dl_2    txa
        lsr
        lsr
        clc
        adc #1
        cmp r_rows
        bne dl_3
        lda r_fy                ; the last one ends before it
        sta zt
dl_3    lda #$5E
        sta (sp1),y
        iny
        lda lp
        sta (sp1),y
        iny
        lda lp+1
        sta (sp1),y
        iny
        ldx zt
        dex
        beq dl_5
        lda #$1E
dl_4    sta (sp1),y
        iny
        dex
        bne dl_4
dl_5    ldx row_i
        jsr dl_change
        bcc dl_6
        dey
        cpy #2                  ; a row of one line: its LMS instruction
        bne dl_51
        ldy #0
dl_51   lda (sp1),y
        ora #$80
        sta (sp1),y
        cpy #0
        bne dl_52
        ldy #2
dl_52   iny
dl_6    tya
        clc
        adc sp1
        sta sp1
        bcc dl_7
        inc sp1+1
dl_7    txa
        clc
        adc #4
        tax
        lsr
        lsr
        cmp r_rows
        jcc dl_1
        ldy #0
        lda r_mode
        bne dl_end
        ldx #0
dl_8    lda status_dl,x
        sta (sp1),y
        iny
        inx
        cpx #status_end-status_dl
        bne dl_8
        lda bg_bank
        cmp #26
        bne dl_end
        tya                     ; the energy before the names, less space
        sec
        sbc #status_end-status_dl
        tay
        ldx #0
dl_9    lda arena_dl,x
        sta (sp1),y
        iny
        inx
        cpx #arena_end-arena_dl
        bne dl_9
dl_end  lda #$41
        sta (sp1),y
        iny
        lda #0
        sta (sp1),y
        iny
        lda back
        asl
        asl
        asl
        ora #>DL0
        sta (sp1),y
        rts
dl_text jsr dl_change
        lda #$42
        bcc *+4
        lda #$C2
        sta (sp1),y
        iny
        lda ROWLO,x
        sta (sp1),y
        iny
        lda ROWHI,x
        sta (sp1),y
        iny
        bne dl_6
; C = 1: the colours change after row X
dl_change
        lda ROWBAND,x
        cmp ROWBAND+4,x
        clc
        beq dl_c
        sec
dl_c    txa
        php
        lsr
        lsr
        clc
        adc #1
        cmp r_rows
        bne dl_c2
        plp
        lda r_mode              ; after the last: the status lines
        cmp #1
        rol
        eor #1
        lsr
        rts
dl_c2   plp
        rts
status_dl
        dta $30,$42,a(HUDTXT),$02
status_end
arena_dl
        dta $20,$42,a(HUDTXT3),$42,a(HUDTXT),$02
arena_end
fine_lo :8 dta <(#*40)
fine_hi :8 dta >(#*40)

; ---- the colours of every band
colours lda pal_dirty
        beq co_1
        lda #3
        sta col_dirty
co_1    lda r_redo
        bne co_2
        ldx back
        lda col_dirty
        and screen_bit,x
        jeq ba_x2
co_2    ldx back
        lda screen_bit,x
        eor #$FF
        and col_dirty
        sta col_dirty
        txa
        lsr
        ror
        ror
        ror
        sta bits                ; screen * 32
        ldx #0
co_3    stx row_i
        lda ROWBAND,x
        ora bits
        tay
        lda ROWT,x
        beq co_4
        jsr co_text
        jmp co_5
co_4    lda ROWR,x
        cpx #0
        bne co_41
        ldy r_fy                ; a first row of one line has the second's colours
        cpy #7
        bne co_40
        lda ROWR+4
co_40   ldy bits
co_41   lsr
        tax
        lda BPAL,x
        sta zt
        and #3
        asl
        asl
        tax
        lda PALSH+1,x
        ora col_set
        tax
        lda nes_colour,x
        sta CPF,y
        lda zt
        and #$0C
        tax
        lda PALSH+2,x
        ora col_set
        tax
        lda nes_colour,x
        sta CPF+64,y
        lda zt
        lsr
        lsr
        and #$0C
        tax
        lda PALSH+3,x
        ora col_set
        tax
        lda nes_colour,x
        sta CPF+128,y
co_5    ldx row_i               ; the next row with another number
        lda ROWBAND,x
        sta zt
co_6    inx
        inx
        inx
        inx
        txa
        lsr
        lsr
        cmp r_rows
        bcs co_7
        lda ROWBAND,x
        cmp zt
        beq co_6
        jne co_3
co_7    iny
co_text lda #$0E
        sta CPF,y
        sta CPF+64,y
        lda #0
        sta CPF+128,y
ba_x2   rts

; ---- players for the clothes of up to four figures, then all sprites
sprites ldx #15
        lda #$FF
sp_1    sta ply,x
        dex
        bpl sp_1
        ldx #3
        lda back
        beq *+4
        ldx #7
        ldy #3
        lda #0
sp_2    sta hpos,x
        dex
        dey
        bpl sp_2
        lda PPU_MASK_STATE
        and #$10
        beq ba_x2
        ldy #3
sp_3    ldx colour2,y
        lda PALSH,x
        ora col_set
        tax
        lda nes_colour,x
        sta clothes,y
        dey
        bpl sp_3
        ; a player for every figure, what is left for their second windows
        lda back
        asl
        asl
        sta bits                ; hpos index
        lda r_fx
        lsr
        sta colm
        lda #0
        sta zt                  ; players given
        ; always in the same order, the heroes first: the order of drawing
        ; changes, and with it the colours of the clothes would
        ldx #1
so_1    cpx ol_n
        bcs so_4
        stx kb
        ldy ol_id,x
        sty t0
so_2    lda ol_id-1,x
        cmp t0
        bcc so_3
        sta ol_id,x
        dex
        bne so_2
so_3    lda t0
        sta ol_id,x
        ldx kb
        inx
        bne so_1
so_4    ldx #0
sp_4    cpx ol_n
        bcs sp_5
        ldy ol_id,x
        lda ob_w1,y
        sta lp
        lda ob_h1,y
        sta lp+1
        tya
        asl
        jsr give
        bcs sp_7
        inx
        bne sp_4
sp_5    ldx #0
sp_6    cpx ol_n
        bcs sp_7
        ldy ol_id,x
        inx
        lda ob_f2,y
        beq sp_6
        lda ob_w2,y
        sta lp
        lda ob_h2,y
        sta lp+1
        tya
        asl
        ora #1
        jsr give
        bcc sp_6
sp_7    ; the loop's numbers
        lda back
        asl
        asl
        asl
        asl
        asl
        sta spr_cb
        ldx r_mode
        lda place_l,x
        clc
        adc r_fy
        sta spr_yk
        lda place_p,x
        bit ntsc                ; (the picture is 8 lines higher there)
        bpl *+5
        sec
        sbc #8
        sta spr_pk
        lda r_rows
        asl
        asl
        asl
        sec
        sbc #7
        sta spr_max
        lda obj_bank
        and #15
        asl
        asl
        adc #BANK_SPR
        sta spr_bk
        lda #$FC
        sta spr_i
        sta spr_end
        ldx r_mode
        bne sp_8
        ldx olow
        stx spr_end
        cpx #$FC
        beq sp_x
sp_8    ldx #<SPR_START
        ldy #>SPR_START
        lda spr_bk
        jmp callb
; A = entry of ply, lp = window: the next player; C = 1: none left
give    ldy zt
        cpy #4
        bcs sp_x
        stx kb
        tax
        tya
        sta ply,x
        clc
        adc bits
        tay
        lda lp
        adc r_fx
        sta lp
        lda lp+1
        adc #0
        lsr
        lda lp
        ror
        clc
        adc #64
        sec
        sbc colm
        sta hpos,y
        inc zt
        ldx kb
        clc
sp_x    rts
colour2 dta 18,22,26,30
place_l dta 1-8,1-16            ; NES line -> line of the picture
place_p dta 25,17               ;          -> line of the players

        icl '../gen/colours.asm'
slot_no :60 dta #%25
slot30  :60 dta [[60-#]%30]*4       ; where row 0 of a nametable is
row_dirty :60 dta [[#/30]*128+[#%30]*4]
row_index :60 dta [[#/30]*32+[#%30]]
        .print 'renderer end ', *

bitmask dta 1,2,4,8,16,32,64,128
        icl 'input.asm'
        .print 'system bank end ', *
        ert * > $BFE0
