; ------------------------------------------------------------ pop-up lists
; (overlay 0) The PC's f_296a / f_2c1d / hosts 91 9a 9b be c0: a list of
; strings (NUL each, an empty one ends; prefixes '^' '}' '~') drawn as a
; box of 20-pixel rows, its items (x, y, w, h) for menu host 6a.
; Box: black, white border, white text (XOR 7 by 6a = black on white).
V_POP   = $6c000                ; what the box covers (up to 16K)
POPS    = G_BASE+$b1e           ; the PC's DS:19F0 strings
POPT    = G_BASE+$e88           ; the PC's DS:1D5A items

pp_x    = ovar+24               ; box x, y, width, height (PC pixels)
pp_y    = ovar+26
pp_w    = ovar+28
pp_h    = ovar+30
pp_fl   = ovar+32
pp_mk   = ovar+33               ; enabled mask (word)
pp_n    = ovar+35
pp_mw   = ovar+36               ; widest string (word)
pp_bt   = ovar+38               ; this item's bit (word)
pp_rm   = ovar+40               ; result: mask without '~' items
pp_dst  = ovar+42
pp_id   = ovar+44
pp_i    = ovar+46
pp_sv   = ovar+48               ; saved box: on (1), its x, y line, bytes, lines
pp_svx  = ovar+49
pp_svy  = ovar+51
pp_svb  = ovar+52
pp_svl  = ovar+53

; c0(s): the address after the string
o_c0    lda ha
        sta p3
        lda ha+1
        sta p3+1
        ldy #0
oc0_l   lda (p3),y
        beq oc0_x
        iny
        bne oc0_l
        inc p3+1
        bne oc0_l
oc0_x   iny
        tya
        clc
        adc p3
        sta hret
        lda p3+1
        adc #0
        sta hret+1
        rts

; be(dst, n): system message n's lines (NUL each, then an empty one) to dst
; -> the address of the final NUL
o_be    lda ha
        sta pp_dst
        lda ha+1
        sta pp_dst+1
        lda ha+2
        sta ha
        lda ha+3
        sta ha+1
        jsr rcall
        dta a(h_88)
obe_c   lda pp_dst              ; copy TEXTBUF to the first empty line
        sta p3
        lda pp_dst+1
        sta p3+1
        ldy #0
obe_l   lda TEXTBUF,y
        sta (p3),y
        bne obe_n
        cpy #0                  ; an empty line: the end
        beq obe_e
        lda TEXTBUF-1,y
        beq obe_e
obe_n   iny
        bne obe_l
        dey
obe_e   lda #0
        sta (p3),y
        tya
        clc
        adc p3
        sta hret
        lda p3+1
        adc #0
        sta hret+1
        rts

; 91(first, last, step, mask, mark): messages first..last (step) as a list
; (item 'mark' with '}'), shown over the command bar: -> chosen item / -1
; 92(x, y, first, last, step, mask, ?, mark): 91 at a position (MACHI5's
; question) - shown where 91 shows it
o_92    ldx #0
o92_l   lda ha+4,x
        sta ha,x
        inx
        cpx #8
        bne o92_l
        lda ha+14
        sta ha+8
        lda ha+15
        sta ha+9
o_91    lda ha+6
        sta pp_mk
        lda ha+7
        sta pp_mk+1
        lda ha
        sta pp_id
        lda ha+1
        sta pp_id+1
        lda #<POPS
        sta pp_dst
        lda #>POPS
        sta pp_dst+1
        lda #0
        sta pp_i
        ldx #9                  ; (ha + 2 .. ha + 9 kept: be uses ha)
o91_s   lda ha+2,x
        sta o91_a,x
        dex
        bpl o91_s
o91_l   lda o91_a+1             ; while id <= last
        cmp pp_id+1
        bcc o91_e
        bne o91_1
        lda o91_a
        cmp pp_id
        bcc o91_e
o91_1   lda pp_i
        cmp o91_a+6             ; the marked one: '}'
        bne o91_2
        lda o91_a+7
        bne o91_2
        lda pp_dst
        sta p3
        lda pp_dst+1
        sta p3+1
        ldy #0
        lda #'}'
        sta (p3),y
        inc pp_dst
        bne o91_2
        inc pp_dst+1
o91_2   lda pp_dst
        sta ha
        lda pp_dst+1
        sta ha+1
        lda pp_id
        sta ha+2
        lda pp_id+1
        sta ha+3
        jsr o_be
        lda hret
        sta pp_dst
        lda hret+1
        sta pp_dst+1
        clc
        lda pp_id
        adc o91_a+2
        sta pp_id
        lda pp_id+1
        adc o91_a+3
        sta pp_id+1
        inc pp_i
        jmp o91_l
o91_e   lda pp_dst
        sta p3
        lda pp_dst+1
        sta p3+1
        ldy #0
        tya
        sta (p3),y
        lda pp_mk
        sta ha
        lda pp_mk+1
        sta ha+1
        jsr o_9a
        lda #6
        sta ha
        lda #0
        sta ha+1
        lda pp_mk
        sta ha+2
        lda pp_mk+1
        sta ha+3
        jmp o_9b
o91_a   = ovar+56               ; (10 bytes)

; 9a(mask): the list POPS as a box over the command bar (x G+1340)
o_9a    lda ha
        sta pp_mk
        lda ha+1
        sta pp_mk+1
        lda G_BASE+$1340
        sta pp_x
        lda G_BASE+$1341
        sta pp_x+1
        lda #<$166
        sta pp_y
        lda #>$166
        sta pp_y+1
        lda #1
        sta pp_fl
        jmp pop_draw

; 9b(flags, mask): choose in the box (6a from the first enabled item), put
; back what it covered -> the item, or -1 for Esc / Space
o_9b    lda #<POPT
        sta ha+10
        lda #>POPT
        sta ha+11
        ldx #3                  ; 6a(POPT, flags, mask, $FFFF, -2)
o9b_s   lda ha,x
        sta ha+2,x
        dex
        bpl o9b_s
        lda ha+10
        sta ha
        lda ha+11
        sta ha+1
        lda #$ff
        sta ha+6
        sta ha+7
        sta ha+9
        lda #$fe
        sta ha+8
        lda #5
        sta hargc
        jsr rcall
        dta a(h_6a)
        lda hret
        and #$60
        sta pp_i
        lda hret+1
        and #$02
        ora pp_i
        sta pp_i
        jsr pop_back
        lda pp_i
        beq o9b_1
        lda #$ff
        sta hret
        sta hret+1
        rts
o9b_1   lda G_BASE+$132a
        sta hret
        lda G_BASE+$132b
        sta hret+1
        rts

; ------------------------------------------------------------ the box
; pp_x, pp_y (-1: centred; pp_fl & 1: y is the bottom), pp_mk; strings
; POPS -> items POPT, the box drawn on the shown page; hret = the mask
; without '~' items
pop_draw
        jsr rcall
        dta a(h_b0)
        lda #0                  ; the items: y = 20 * i, h = 20
        sta pp_n
        sta pp_mw
        sta pp_mw+1
        lda #<POPS
        sta p2
        lda #>POPS
        sta p2+1
        ldx #0
pq_l    ldy #0
        lda (p2),y
        bne pq_1
        jmp pq_e
pq_1    lda #0
        sta POPT,x
        sta POPT+1,x
        sta POPT+3,x
        sta POPT+7,x
        lda #20
        sta POPT+6,x
        lda pp_n                ; y = 20 * n
        asl
        asl
        sta t0
        asl
        asl
        clc
        adc t0
        sta POPT+2,x
        bcc *+5
        inc POPT+3,x
pq_p    lda (p2),y              ; skip the prefixes
        cmp #'^'
        bne pq_p1
        stx pp_ht               ; (the last '^' item: 99's digits)
        beq pq_pn
pq_p1   cmp #'}'
        beq pq_pn
        cmp #'~'
        bne pq_w
pq_pn   iny
        bne pq_p
pq_w    sty t1                  ; width = 8 * length
pq_wl   lda (p2),y
        beq pq_we
        iny
        bne pq_wl
pq_we   tya
        sec
        sbc t1
        sta t0
        lda #0
        asl t0
        rol
        asl t0
        rol
        asl t0
        rol
        sta t1
        lda t0                  ; widest
        cmp pp_mw
        lda t1
        sbc pp_mw+1
        bcc pq_nx
        lda t0
        sta pp_mw
        lda t1
        sta pp_mw+1
pq_nx   iny                     ; next string
        tya
        clc
        adc p2
        sta p2
        bcc *+4
        inc p2+1
        inc pp_n
        txa
        clc
        adc #8
        tax
        jmp pq_l
pq_e    lda #$ff
        sta POPT,x
        sta POPT+1,x
        clc                     ; w = (widest + 15) & ~7
        lda pp_mw
        adc #15
        and #$f8
        sta pp_mw
        bcc *+5
        inc pp_mw+1
        clc                     ; box: w + 16 by 20 n + 16
        lda pp_mw
        adc #16
        sta pp_w
        lda pp_mw+1
        adc #0
        sta pp_w+1
        lda pp_n
        asl
        asl
        sta t0
        asl
        asl
        clc
        adc t0
        sta pp_h
        lda #0
        rol
        sta pp_h+1
        clc
        lda pp_h
        adc #16
        sta pp_h
        bcc *+5
        inc pp_h+1
        lda pp_y+1              ; y
        bpl pq_y1
        sec                     ; centred: (400 - h) / 2
        lda #<400
        sbc pp_h
        sta pp_y
        lda #>400
        sbc pp_h+1
        lsr
        ror pp_y
        sta pp_y+1
        jmp pq_x
pq_y1   lda pp_fl
        and #1
        beq pq_y3
        sec                     ; the bottom: y - h, not above 0
        lda pp_y
        sbc pp_h
        sta pp_y
        lda pp_y+1
        sbc pp_h+1
        sta pp_y+1
        bcs pq_x
        lda #0
        sta pp_y
        sta pp_y+1
        beq pq_x
pq_y3   sec                     ; not below 400 - h
        lda #<400
        sbc pp_h
        sta t0
        lda #>400
        sbc pp_h+1
        sta t1
        lda t0
        cmp pp_y
        lda t1
        sbc pp_y+1
        bcs pq_x
        lda t0
        sta pp_y
        lda t1
        sta pp_y+1
pq_x    lda pp_x+1
        bpl pq_x1
        sec                     ; centred: (640 - w) / 2
        lda #<640
        sbc pp_w
        sta pp_x
        lda #>640
        sbc pp_w+1
        lsr
        ror pp_x
        sta pp_x+1
pq_x1   lda pp_x
        and #$f8
        sta pp_x
        lda pp_y                ; (even lines)
        and #$fe
        sta pp_y
        ldx #0                  ; items: x + 8, y + 8, w
pq_il   lda POPT+1,x
        bmi pq_ie
        clc
        lda pp_x
        adc #8
        sta POPT,x
        lda pp_x+1
        adc #0
        sta POPT+1,x
        clc
        lda POPT+2,x
        adc pp_y
        sta POPT+2,x
        lda POPT+3,x
        adc pp_y+1
        sta POPT+3,x
        clc
        lda POPT+2,x
        adc #8
        sta POPT+2,x
        bcc *+5
        inc POPT+3,x
        lda pp_mw
        sta POPT+4,x
        lda pp_mw+1
        sta POPT+5,x
        txa
        clc
        adc #8
        tax
        bne pq_il
pq_ie   jsr pop_save
        lda pp_x                ; the box: black, a white border
        sta ha
        lda pp_x+1
        sta ha+1
        lda pp_y
        sta ha+2
        lda pp_y+1
        sta ha+3
        lda pp_w
        sta ha+4
        lda pp_w+1
        sta ha+5
        lda pp_h
        sta ha+6
        lda pp_h+1
        sta ha+7
        lda #0
        sta ha+8
        jsr h_42
        clc                     ; outline x .. x + w - 1, y .. y + h - 2
        lda ha
        adc ha+4
        sta ha+4
        lda ha+1
        adc ha+5
        sta ha+5
        lda ha+4
        bne *+4
        dec ha+5
        dec ha+4
        clc
        lda ha+2
        adc ha+6
        sta ha+6
        lda ha+3
        adc ha+7
        sta ha+7
        sec
        lda ha+6
        sbc #2
        sta ha+6
        bcs *+4
        dec ha+7
        lda #1
        sta ha+8
        lda #7
        sta dfg
        jsr h_44
        clc                     ; and one inside it
        lda ha
        adc #2
        sta ha
        bcc *+4
        inc ha+1
        clc
        lda ha+2
        adc #2
        sta ha+2
        bcc *+4
        inc ha+3
        sec
        lda ha+4
        sbc #2
        sta ha+4
        bcs *+4
        dec ha+5
        sec
        lda ha+6
        sbc #2
        sta ha+6
        bcs *+4
        dec ha+7
        lda #1
        sta ha+8
        jsr h_44
        ; the strings
        lda #$ff
        sta dbg
        lda #7
        sta dfg
        lda #1
        sta pp_bt
        lda #0
        sta pp_bt+1
        sta pp_rm
        sta pp_rm+1
        lda #<POPS
        sta p2
        lda #>POPS
        sta p2+1
        ldx #0
pq_sl   lda POPT+1,x
        bpl pq_s0
        jmp pq_sx
pq_s0   stx pp_i
        lda POPT,x              ; cursor: the item, text 2 lines down
        sta dcx
        sta dleft
        lda POPT+1,x
        sta dcx+1
        sta dleft+1
        clc
        lda POPT+2,x
        adc #4
        sta dcy
        lda POPT+3,x
        adc #0
        sta dcy+1
        lda pp_rm               ; in the result
        ora pp_bt
        sta pp_rm
        lda pp_rm+1
        ora pp_bt+1
        sta pp_rm+1
        ldy #0                  ; dimmed unless on in the mask
        lda pp_bt
        and pp_mk
        bne pq_on
        lda pp_bt+1
        and pp_mk+1
        bne pq_on
        ldy #$20
pq_on   sty dattr
pq_c    ldy #0
        lda (p2),y
        beq pq_cn
        cmp #'^'
        beq pq_c1
        cmp #'}'
        beq pq_c1
        cmp #'~'
        bne pq_t
        lda #0                  ; '~': not dimmed, not in the result
        sta dattr
        lda pp_bt
        eor #$ff
        and pp_rm
        sta pp_rm
        lda pp_bt+1
        eor #$ff
        and pp_rm+1
        sta pp_rm+1
        jmp pq_c1
pq_t    cmp #9                  ; a tab: the rest right-aligned
        bne pq_ch
        ldy #0
pq_tl   iny
        lda (p2),y
        bne pq_tl
        dey                     ; (characters after the tab)
        sty t0
        lda #0
        asl t0
        rol
        asl t0
        rol
        asl t0
        rol
        sta t1
        ldx pp_i                ; x = item x + w - 8 n
        clc
        lda POPT,x
        adc POPT+4,x
        sta dcx
        lda POPT+1,x
        adc POPT+5,x
        sta dcx+1
        sec
        lda dcx
        sbc t0
        sta dcx
        lda dcx+1
        sbc t1
        sta dcx+1
        jmp pq_c1
pq_ch   jsr dputc
pq_c1   inc p2
        bne pq_c
        inc p2+1
        bne pq_c
pq_cn   inc p2                  ; past the NUL
        bne *+4
        inc p2+1
        asl pp_bt
        rol pp_bt+1
        lda pp_i
        clc
        adc #8
        tax
        jmp pq_sl
pq_sx   lda #0
        sta dattr
        lda pp_rm
        sta hret
        lda pp_rm+1
        sta hret+1
        rts

; what the box covers -> V_POP (pop_back: put it back)
pop_save
        lda #1
        sta pp_sv
        lda pp_x
        sta pp_svx
        lda pp_x+1
        sta pp_svx+1
        lda pp_y+1
        lsr
        lda pp_y
        ror
        sta pp_svy
        lda pp_w+1              ; bytes = w / 2
        lsr
        lda pp_w
        ror
        sta pp_svb
        lda pp_h+1
        lsr
        lda pp_h
        ror
        sta pp_svl
        jsr ps_scr
        jsr va_vs
        jsr ps_pop
        lda pp_svb
        sta bc_ds
        lda #0
        sta bc_ds+1
        jmp ps_go
pop_back
        lda pp_sv
        beq pb_x
        lda #0
        sta pp_sv
        jsr ps_pop
        jsr va_vs
        jsr ps_scr
        lda pp_svb
        sta bc_ss
        lda #0
        sta bc_ss+1
ps_go   ldx pp_svb
        dex
        stx t4
        lda #0
        sta t5
        ldx pp_svl
        dex
        stx t6
        ldx #0
        jmp bcopy
pb_x    rts
ps_scr  ldx pp_svx              ; va = the box on the shown page
        ldy pp_svx+1
        lda pp_svy
        jmp vaddr
ps_pop  lda #<V_POP
        sta va0
        lda #>V_POP
        sta va1
        lda #^V_POP
        sta va2
        rts

; 95(msg, mask): message msg's lines as a centred list -> the item counted
; from the first one in the shown mask, or -1
o_95    lda ha+2
        sta pp_mk
        lda ha+3
        sta pp_mk+1
        lda ha
        sta ha+2
        lda ha+1
        sta ha+3
        lda #<POPS
        sta ha
        lda #>POPS
        sta ha+1
        jsr o_be
        lda #$ff
        sta pp_x
        sta pp_x+1
        sta pp_y
        sta pp_y+1
        lda #0
        sta pp_fl
        jsr pop_draw
        lda hret                ; 9b(6, mask & shown)
        and pp_mk
        sta ha+2
        sta o95_m
        lda hret+1
        and pp_mk+1
        sta ha+3
        sta o95_m+1
        lda #6
        sta ha
        lda #0
        sta ha+1
        jsr o_9b
        lda hret+1
        bmi o95_x
        ldx #0                  ; minus the first shown item's number
        lda hret
o95_b   lsr o95_m+1
        ror o95_m
        bcs o95_s
        inx
        cpx #16
        bne o95_b
o95_s   stx o95_m
        sec
        sbc o95_m
        sta hret
        bcs o95_x
        lda #$ff
        sta hret
        sta hret+1
o95_x   rts
o95_m   = ovar+66
pp_ht   = ovar+68

; 99(msg, n): msg's lines over the command bar, then a choice of n digits
; on its last '^' line (16 pixels apart) -> 0 .. n - 1, or -1
o_99    lda ha+2
        sta o99_n
        lda ha
        sta ha+2
        lda ha+1
        sta ha+3
        lda #<POPS
        sta ha
        lda #>POPS
        sta ha+1
        jsr o_be
        lda #$ff
        sta pp_mk
        sta pp_mk+1
        lda G_BASE+$1340
        sta pp_x
        lda G_BASE+$1341
        sta pp_x+1
        lda #<$166
        sta pp_y
        lda #>$166
        sta pp_y+1
        lda #5
        sta pp_fl
        lda #0
        sta pp_ht
        jsr pop_draw
        ldx pp_ht               ; the '^' item's x, y
        lda POPT,x
        sta t0
        lda POPT+1,x
        sta t1
        lda POPT+2,x
        sta t2
        lda POPT+3,x
        sta t3
        ldx #0
        ldy o99_n
o99_l   lda t0
        sta POPT,x
        lda t1
        sta POPT+1,x
        lda t2
        sta POPT+2,x
        lda t3
        sta POPT+3,x
        lda #8
        sta POPT+4,x
        lda #20
        sta POPT+6,x
        lda #0
        sta POPT+5,x
        sta POPT+7,x
        clc
        lda t0
        adc #16
        sta t0
        bcc *+4
        inc t1
        txa
        adc #8
        tax
        dey
        bne o99_l
        lda #$ff
        sta POPT,x
        sta POPT+1,x
        lda #5                  ; 9b(5, $FFFF)
        sta ha
        lda #0
        sta ha+1
        lda #$ff
        sta ha+2
        sta ha+3
        jmp o_9b
o99_n   = ovar+69
