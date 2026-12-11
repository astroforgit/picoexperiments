; ------------------------------------------------------------ 80: status panel
; (f_0e5d) Drawn on the back page and copied to the front page: per party
; member (G+442 + n * $38, flag $80 = in the party) at its y (+$0C): name
; (+$28), level pips (+$11 / +$12), status word (message $157C + st), icon
; box, HP bar (+$06 of +$04, half a pixel per point); then the command bar
; (f_1261 / f_12bc, f_1347). Not drawn (yet): the MP bar (f_1563), and
; the gold line (host 86) and the HP digits, which the PC prints in colour
; 7 (black here).
PNX     equ $20
pc_mk   = ovar                  ; (variables: RAM, the overlay is ROM)
pn_off  = ovar+2
pn_fl   = ovar+3
pn_y    = ovar+4
pn_i    = ovar+6
pn_x    = ovar+7
pn_mx   = ovar+8
pn_cu   = ovar+9
pn_m    = ovar+10
pn_n    = ovar+12
pn_cx   = ovar+14
pn_bt   = ovar+16

o_80    lda G_BASE+$14a6
        beq *+3
        rts
        jsr h_b1
        ldx #<$130              ; clear the member rows
        ldy #>$130
        lda #$36
        jsr pn_clr
        lda #0
        sta pn_off
pn_ml   ldx pn_off
        lda G_BASE+$442+$0e,x
        bmi *+5
        jmp pn_mn
        sta pn_fl
        lda G_BASE+$442+$0c,x
        sta pn_y
        lda G_BASE+$442+$0d,x
        sta pn_y+1
        lda #7                  ; name (white: XOR 7 = black on white)
        jsr pn_col
        lda #<PNX
        ldx #0
        jsr pn_at
        clc
        lda pn_off
        adc #<(G_BASE+$442+$28)
        sta p2
        lda #>(G_BASE+$442+$28)
        adc #0
        sta p2+1
        lda #0
        sta fa_i
        jsr pf_run
        lda pn_fl               ; level pips in a frame
        and #4
        bne pn_st
        lda #$70
        sta ha
        lda #$bf
        jsr pn_box
        lda #1
        sta pn_i
        lda #$78
        sta pn_x
pn_pl   ldx pn_off
        lda #2
        ldy G_BASE+$442+$12,x
        cpy pn_i
        bcc pn_p1
        lda #3
        ldy G_BASE+$442+$11,x
        cpy pn_i
        bcc pn_p1
        lda #6
pn_p1   sta ha+8
        lda pn_x
        sta ha
        lda #0
        sta ha+1
        sta ha+5
        sta ha+7
        lda #6
        sta ha+4
        lda #8
        sta ha+6
        lda #4
        jsr pn_yy
        jsr h_42
        clc
        lda pn_x
        adc #8
        sta pn_x
        inc pn_i
        lda pn_i
        cmp #9
        bne pn_pl
pn_st   lda #7                  ; status word
        jsr pn_col
        lda #$e0
        ldx #0
        jsr pn_at
        ldx pn_off
        clc
        lda G_BASE+$442+$13,x
        adc #<$157c
        sta ha
        lda #>$157c
        adc #0
        sta ha+1
        jsr rcall
        dta a(h_ce)
        lda #<$128              ; icon box
        sta ha
        lda #<$137
        jsr pn_box
        jsr pn_hp
        jsr pn_mp
pn_mn   clc
        lda pn_off
        adc #$38
        sta pn_off
        cmp #$a8
        beq *+5
        jmp pn_ml
        jsr pn_cmd
        lda #<$5f04             ; 1000($5F04, back, 72, 72, $5F04, front)
        sta ha
        sta ha+8
        lda #>$5f04
        sta ha+1
        sta ha+9
        lda G_BASE+$1396
        sta ha+10
        eor #1
        sta ha+2
        lda #72
        sta ha+4
        sta ha+6
        lda #0
        sta ha+3
        sta ha+5
        sta ha+7
        sta ha+11
        jsr h_1000
        jsr h_b0
        lda #$ff
        sta G_BASE+$1338
        sta G_BASE+$1339
        sta G_BASE+$133a
        sta G_BASE+$133b
        rts

; 84(member): only its HP bar, on the shown page (f_... : the PC redraws
; the bar alone while HP counts up)
o_84    lda G_BASE+$14a6
        bne o84_x
        sec
        lda ha
        sbc #<(G_BASE+$442)
        sta pn_off
        lda G_BASE+$1396
        jsr rcall
        dta a(h_b0)
        ldx pn_off
        lda G_BASE+$442+$0e,x
        bpl o84_x
        lda G_BASE+$442+$0c,x
        sta pn_y
        lda G_BASE+$442+$0d,x
        sta pn_y+1
        jsr pn_hp
o84_x   rts

; 85(member): Luna's MP line, on the shown page (kx.exe 1563)
o_85    sec
        lda ha
        sbc #<(G_BASE+$442)
        sta pn_off
        jsr rcall
        dta a(h_b0)
; "MP:cur/max" at ($70, y) and the MP bar at (200, $154) of member pn_off
; when its flags have $84
pn_mp   ldx pn_off
        lda G_BASE+$442+$0e,x
        and #$84
        cmp #$84
        beq *+3
        rts
        lda G_BASE+$442+$0c,x
        sta pn_y
        lda G_BASE+$442+$0d,x
        sta pn_y+1
        clc
        lda #$70
        ldx #'M'
        ldy #$08
        jsr pn_num
        ldx pn_off              ; the bar: max / 4, current / 4 (both / 2
        lda G_BASE+$442+$09,x   ; and colour $F past 88)
        lsr
        sta t1
        lda G_BASE+$442+$08,x
        ror
        lsr t1
        ror
        ldy t1
        beq *+4
        lda #$ff
        sta pn_mx
        lda G_BASE+$442+$0b,x
        lsr
        sta t1
        lda G_BASE+$442+$0a,x
        ror
        lsr t1
        ror
        ldy t1
        beq *+4
        lda #$ff
        sta pn_cu
        ldy #7
        lda pn_mx
        cmp #$59
        bcc pmp_1
        lsr pn_mx
        lsr pn_cu
        ldy #$0f
pmp_1   sty t3
        lda pn_mx
        cmp #$58
        bcc *+4
        lda #$58
        sta pn_mx
        lda pn_cu
        cmp pn_mx
        bcc *+5
        lda pn_mx
        sta pn_cu
        lda #0
        sta pn_x
        lda pn_cu
        ldy t3
        jsr pmp_b
        sec
        lda pn_mx
        sbc pn_cu
        ldy #2
; a piece A wide at (200 + pn_x, $154), 14 high, colour Y
pmp_b   sta ha+4
        sty ha+8
        tay
        beq pmpb_x
        clc
        lda pn_x
        adc #200
        sta ha
        lda #0
        adc #0
        sta ha+1
        lda #<$154
        sta ha+2
        lda #>$154
        sta ha+3
        lda #0
        sta ha+5
        sta ha+7
        sta ha+9
        lda #14
        sta ha+6
        jsr h_42
        clc
        lda pn_x
        adc ha+4
        sta pn_x
pmpb_x  rts
; "xP:cur/max" (X = 'H' / 'M') at (C:A, pn_y): max = word +Y, cur = +Y+2
; of member pn_off, white on black
pn_num  stx pnn_t
        sty t3
        pha
        lda #0
        rol
        pha
        lda #7
        jsr pn_col
        lda #0
        sta dbg
        pla
        tax
        pla
        jsr pn_at
        ldx #10
pnn_f   lda pnn_t,x
        sta sh_buf,x
        dex
        bpl pnn_f
        clc
        lda pn_off
        adc t3
        tax
        lda #<sh_buf
        sta p2
        lda #>sh_buf
        sta p2+1
        lda G_BASE+$442+2,x
        sta ha+2
        lda G_BASE+$442+3,x
        sta ha+3
        lda G_BASE+$442,x
        sta ha+4
        lda G_BASE+$442+1,x
        sta ha+5
        lda #2
        sta fa_i
        jmp pf_run
pnn_t   dta c'HP:%3u/%3u',0

; "HP:cur/max" at ($148, y) and the HP bar of member pn_off at pn_y
pn_hp   sec
        lda #<$148
        ldx #'H'
        ldy #$04
        jsr pn_num
        ldx pn_off              ; HP bar: max / 2 (up to $B8), current / 2
        lda G_BASE+$442+$05,x
        lsr
        lda G_BASE+$442+$04,x
        ror
        cmp #$b8
        bcc *+4
        lda #$b8
        sta pn_mx
        lda G_BASE+$442+$07,x
        lsr
        lda G_BASE+$442+$06,x
        ror
        cmp pn_mx
        bcc pn_c1
        lda pn_mx
pn_c1   sta pn_cu
        lda #0
        sta pn_x
        lda pn_cu
        ldy #6
        jsr pn_bar
        sec
        lda pn_mx
        sbc pn_cu
        ldy #2
        jsr pn_bar
        sec
        lda #$b8
        sbc pn_mx
        ldy #0
        jsr pn_bar
        rts

; A = width of a bar piece at $1A0 + pn_x, colour Y
pn_bar  sta ha+4
        sty ha+8
        tay
        beq pnb_x
        clc
        lda pn_x
        adc #<$1a0
        sta ha
        lda #>$1a0
        adc #0
        sta ha+1
        lda #0
        sta ha+5
        sta ha+7
        lda #14
        sta ha+6
        lda #0
        jsr pn_yy
        jsr h_42
        clc
        lda pn_x
        adc ha+4
        sta pn_x
pnb_x   rts

; outline from x ha (< 256 or $128/$137) to A, rows y .. y + 15
pn_box  sta ha+4
        lda #0
        sta ha+5
        sta ha+1
        lda ha
        cmp #$70
        beq *+6
        inc ha+1
        inc ha+5
        lda #0
        jsr pn_yy
        clc
        lda ha+2
        adc #15
        sta ha+6
        lda ha+3
        adc #0
        sta ha+7
        lda #1
        sta ha+8
        lda #7
        sta dfg
        jmp h_44

; ha+2 = pn_y + A
pn_yy   clc
        adc pn_y
        sta ha+2
        lda pn_y+1
        adc #0
        sta ha+3
        rts

; cursor := (X:A, pn_y)
pn_at   sta ha
        stx ha+1
        lda pn_y
        sta ha+2
        lda pn_y+1
        sta ha+3
        jmp h_29

; colours A on 0, attributes off
pn_col  sta dfg
        lda #$ff                ; (transparent: the rows are cleared)
        sta dbg
        lda #0
        sta dattr
        rts

; clear rows Y:X, A high, x $20 .. $25F
pn_clr  stx ha+2
        sty ha+3
        sta ha+6
        lda #<PNX
        sta ha
        lda #>$240
        sta ha+5
        lda #<$240
        sta ha+4
        lda #0
        sta ha+1
        sta ha+7
        sta ha+8
        jmp h_42

; ------------------------------------------------------------ command bar
; enabled bits from $100 (f_1261: Item Magic Status Equip File System,
; messages $1522..; f_12bc when G+1496: 7 from $1536) -> G+133E; names in
; a row at y $166, greyed when off; their boxes at G+E38 (x, y, w, h).
pn_cmd  lda G_BASE+$1496
        bne pc_b
        lda #<$240f
        sta pn_m
        lda #>$240f
        sta pn_m+1
        lda #$10                ; File (f_32d3 = 1)
        ldx G_BASE+$296
        bne *+4
        ora #$08                ; Equip
        jsr pc_hi
        jsr pc_70
        jsr pc_80
        jsr pc_d5               ; Item: d5($70, $80, G+1348) or G+552
        bne pc_i
        lda G_BASE+$552
        ora G_BASE+$553
        ora G_BASE+$554
        ora G_BASE+$555
        beq pc_mg
pc_i    lda #$01
        jsr pc_hi
pc_mg   lda G_BASE+$133         ; Magic (host d8)
        beq pc_dr
        lda G_BASE+$4bd
        bmi pc_dr
        bne pc_m1
        lda G_BASE+$4bc
        cmp #5
        bcc pc_dr
pc_m1   lda #$02
        jsr pc_hi
        jmp pc_dr
pc_b    lda #<$200f             ; (f_12bc)
        sta pn_m
        lda #>$200f
        sta pn_m+1
        jsr pc_70
        lda G_BASE+$1496
        cmp #1
        bne *+7
        lda #$40
        jsr pc_hi
        lda G_BASE+$4c0
        bpl pc_b5
        jsr pc_80
        lda G_BASE+$149f
        bne pc_b5
        ldx #0
pc_bl   lda G_BASE+$576,x
        beq pc_bn
        lda G_BASE+$4bd
        bmi pc_bn
        bne pc_bh
        lda G_BASE+$4bc
        cmp pc_need,x
        bcc pc_bn
pc_bh   lda pc_bit,x
        jsr pc_hi
pc_bn   inx
        cpx #4
        bne pc_bl
pc_b5   lda #$10                ; f_32e5 = d5($70, $80, $10)
        sta pc_mk
        lda #0
        sta pc_mk+1
        jsr pc_d5x
        beq *+7
        lda #$01
        jsr pc_hi
        lda #7
        ldx #<$1536
        ldy #>$1536
        bne pc_dr2
pc_dr   lda #6
        ldx #<$1522
        ldy #>$1522
pc_dr2  sta pn_i
        stx pn_n
        sty pn_n+1
        lda pn_m
        sta G_BASE+$133e
        lda pn_m+1
        sta G_BASE+$133f
        ldx #<$166
        ldy #>$166
        lda #$12
        jsr pn_clr
        lda #<$166
        sta pn_y
        lda #>$166
        sta pn_y+1
        lda #7
        jsr pn_col
        lda #<PNX
        sta pn_cx
        lda #0
        sta pn_cx+1
        sta pn_x                ; box offset
        lda #1
        sta pn_bt
pcm_l    ldx pn_x                ; box: x, y, w, h
        lda pn_cx
        sta G_BASE+$e38,x
        lda pn_cx+1
        sta G_BASE+$e39,x
        lda #<$166
        sta G_BASE+$e3a,x
        lda #>$166
        sta G_BASE+$e3b,x
        lda #$12
        sta G_BASE+$e3e,x
        lda #0
        sta G_BASE+$e3f,x
        ldy #0                  ; dimmed unless the bit is on
        lda pn_bt
        and pn_m+1
        bne *+4
        ldy #$20
        sty dattr
        lda pn_cx
        ldx pn_cx+1
        jsr pn_at
        lda pn_n
        sta ha
        lda pn_n+1
        sta ha+1
        jsr rcall               ; -> width
        dta a(h_ce)
        ldx pn_x
        lda hret
        sta G_BASE+$e3c,x
        lda #0
        sta G_BASE+$e3d,x
        clc
        lda hret
        adc #16
        adc pn_cx
        sta pn_cx
        bcc *+5
        inc pn_cx+1
        txa
        clc
        adc #8
        sta pn_x
        inc pn_n
        bne *+5
        inc pn_n+1
        asl pn_bt
        dec pn_i
        bne pcm_l
        ldx pn_x
        lda #$ff
        sta G_BASE+$e38,x
        sta G_BASE+$e39,x
        lda #0
        sta dattr
        rts
pc_hi   ora pn_m+1
        sta pn_m+1
        rts
pc_70   lda G_BASE+$488
        bpl pc_r
        lda #$70
        bne pc_lo
pc_80   lda G_BASE+$4c0
        bpl pc_r
        lda #$80
pc_lo   ora pn_m
        sta pn_m
pc_r    rts
pc_need dta 5,3,4,5
pc_bit  dta $02,$04,$08,$10

; d5($70, $80, mask): an item $70..$7F with a mask bit that the party holds
pc_d5   lda G_BASE+$1348
        sta pc_mk
        lda G_BASE+$1349
        sta pc_mk+1
pc_d5x  ldx #$70
pd_l    txa
        sec
        sbc #$70
        asl
        asl
        asl
        tay
        lda G_BASE+$f18+$380,y  ; (Y = (i - $70) * 8)
        and pc_mk
        bne pd_c
        lda G_BASE+$f19+$380,y
        and pc_mk+1
        beq pd_n
pd_c    lda G_BASE+$4ea,x
        bne pd_y
pd_n    inx
        cpx #$80
        bne pd_l
        lda #0
        rts
pd_y    lda #1
        rts
