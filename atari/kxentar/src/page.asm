; Pages and rectangle copies.  The PC has two VGA pages (0, 1) and a
; 640x400 memory buffer, swapped with a second one (pages 2 and 3).  Here
; every page is a 640x200 HR screen at gpage * $10000; "page 2" in the
; copy hosts means the memory page last selected (mempg).

; offset (t0:t1, the PC's y * 80 + x / 8) on page A -> va
offva   cmp #2
        bcc ov_1
        lda mempg
ov_1    sta ov_pg
        lda #0
        sta t2
        ldx #16                 ; t0:t1 / 80 -> t0:t1, remainder t2
ov_d    asl t0
        rol t1
        rol t2
        lda t2
        cmp #80
        bcc ov_n
        sbc #80
        sta t2
        inc t0
ov_n    dex
        bne ov_d
        lsr t1                  ; y / 2
        ror t0
        lda #0
        sta t3
        lda t2                  ; x = remainder * 8
        asl
        asl
        asl
        rol t3
        tax
        ldy t3
        lda gpage
        pha
        lda ov_pg
        sta gpage
        lda t0
        jsr vaddr
        pla
        sta gpage
        rts
ov_pg   dta 0

; copy a block: source vs (step bc_ss), dest va (step bc_ds), width t4:t5
; bytes - 1, height t6 lines - 1, blitter mode X
bcopy   stx bcb+20
        ldx #2
bc_l    lda vs0,x
        sta bcb+0,x
        lda va0,x
        sta bcb+6,x
        dex
        bpl bc_l
        lda bc_ss
        sta bcb+3
        lda bc_ss+1
        sta bcb+4
        lda bc_ds
        sta bcb+9
        lda bc_ds+1
        sta bcb+10
        lda #1
        sta bcb+5
        sta bcb+11
        lda t4
        sta bcb+12
        lda t5
        sta bcb+13
        lda t6
        sta bcb+14
        lda #$ff
        sta bcb+15
        lda bc_xor
        sta bcb+16
        lda #0
        sta bcb+17
        sta bcb+18
        sta bcb+19
        jsr blit_go
        lda #<SCRW              ; (the usual steps again, here and in the BCB)
        sta bc_ss
        sta bc_ds
        sta bcb+9
        lda #>SCRW
        sta bc_ss+1
        sta bc_ds+1
        sta bcb+10
        rts
vs0     dta 0,0,0
va_vs   ldx #2
vv_l    lda va0,x
        sta vs0,x
        dex
        bpl vv_l
        rts
bc_ss   dta a(SCRW)
bc_ds   dta a(SCRW)
bc_xor  dta 0

; ------------------------------------------------------------ hosts
; 1000 / 1001(source offset, page, width / 8, height, dest offset, page):
; copy a block (1001: colour 8 is transparent, as the PC's colour compare;
; done as dest ^= $88, copy src ^ $88 skipping nibble 0, dest ^= $88)
h_1000  ldx #0
        beq hc_cp
h_1001  ldx #6
hc_cp   stx hc_m
        lda ha
        sta t0
        lda ha+1
        sta t1
        lda ha+2
        jsr offva
        jsr va_vs
        lda ha+8
        sta t0
        lda ha+9
        sta t1
        lda ha+10
        jsr offva
        lda ha+4                ; width * 4 - 1
        cmp #81
        bcc *+4
        lda #80
        jsr wb_t4
        lda ha+6                ; (height + 1) / 2 - 1
        ldx ha+7
        jsr rows_t6
        ldx hc_m
        bne hc_tr
        jmp bcopy
hc_tr   ldx #2
hc_sv   lda vs0,x
        sta hc_vs,x
        dex
        bpl hc_sv
        lda #$88
        sta bc_xor
        jsr hc_dx
        ldx #2
hc_rs   lda hc_vs,x
        sta vs0,x
        dex
        bpl hc_rs
        ldx #6
        jsr bcopy
        jsr hc_dx
        lda #0
        sta bc_xor
        rts
hc_dx   jsr va_vs               ; dest ^= $88
        ldx #0
        jmp bcopy
hc_m    dta 0
hc_vs   dta 0,0,0

; A = width / 8 -> t4:t5 = width * 4 - 1 (HR bytes)
wb_t4   ldx #0
        stx t5
        asl
        rol t5
        asl
        rol t5
        sec
        sbc #1
        sta t4
        bcs *+4
        dec t5
        rts
; X:A = PC lines -> t6 = Atari lines - 1
rows_t6 stx t6
        clc
        adc #1
        bcc *+4
        inc t6
        lsr t6
        ror
        sec
        sbc #1
        bcs *+4
        lda #0
        sta t6
        rts

; aa(page): push the page, select page; ab: back to the pushed page
h_aa    ldx pstk_n
        cpx #32
        bcs haa_1
        lda G_BASE+$139c
        sta pstk,x
haa_1   inc pstk_n
        lda ha
        jmp set_page
h_ab    ldx pstk_n
        beq hab_x
        dex
        stx pstk_n
        cpx #32
        bcs hab_x
        lda pstk,x
        jmp set_page
hab_x   rts
pstk_n  dta 0
pstk    :32 dta 0

; 50(n): picture n to the memory page
h_50    lda ha+1
        bmi h50_x
        sta h50_n+1
        lda ha
        sta h50_n
        lda #0
        sta h50_s
        lda G_BASE+$139c
        cmp #2
        bcs h50_1
        lda G_BASE+$139c        ; (aa(2))
        ldx pstk_n
        cpx #32
        bcs *+5
        sta pstk,x
        inc pstk_n
        lda #2
        jsr set_page
        inc h50_s
h50_1   lda #2
        sta G_BASE+$1485
        lda gpage
        pha
        lda mempg
        sta gpage
        ldx h50_n
        lda h50_n+1
        jsr pic_show
        pla
        sta gpage
        lda #0
        sta G_BASE+$1485
        lda h50_s
        beq h50_x
        jmp h_ab
h50_x   rts
h50_s   dta 0
h50_n   dta a(0)

; 5f: the hero's picture (0x71) to the memory page if G+23A asks for it
h_5f    lda G_BASE+$23a
        beq h5f_x
        lda #0
        sta G_BASE+$23a
        lda #$71
        sta ha
        lda #0
        sta ha+1
        jmp h_50
h5f_x   rts

; the rectangle of the last picture (G+13E8 y, 13EC height, 13EE x / 8,
; 13F0 width / 8) on the memory page -> va, t4:t5, t6
pic_rect
        lda G_BASE+$13ee        ; x px = (x / 8) * 8
        asl
        asl
        asl
        tax
        lda G_BASE+$13ee
        lsr
        lsr
        lsr
        lsr
        lsr
        tay
        lda G_BASE+$13e9
        lsr
        lda G_BASE+$13e8
        ror
        sta t7
        lda gpage
        pha
        lda mempg
        sta gpage
        lda t7
        jsr vaddr
        pla
        sta gpage
        lda G_BASE+$13f0
        jsr wb_t4
        lda G_BASE+$13ec
        ldx G_BASE+$13ed
        jmp rows_t6

; 7a: save that rectangle -> handle; 7b(handle): put it back, free it
h_7a    jsr pic_rect
        jsr va_vs
        lda #0
        sta va0
        lda sv_p
        sta va1
        sta hret
        lda sv_p+1
        sta va2
        sta hret+1
        jsr sv_step
        jsr sv_size             ; (width bytes * lines + 255) / 256 pages
        sta sv_n
        stx sv_n+1
        ldx #0
        jsr bcopy
        lda sv_n
        ldx sv_n+1
        clc
        adc sv_p
        sta sv_p
        txa
        adc sv_p+1
        sta sv_p+1
        cmp #$7f
        bcc h7a_x
        lda #<(V_SAVE >> 8)
        sta sv_p
        lda #>(V_SAVE >> 8)
        sta sv_p+1
h7a_x   rts

h_7b    jsr pic_rect
        lda #0
        sta vs0
        lda ha
        sta vs0+1
        sta sv_p
        lda ha+1
        sta vs0+2
        sta sv_p+1
        lda t4
        clc
        adc #1
        sta bc_ss
        lda t5
        adc #0
        sta bc_ss+1
        ldx #0
        jmp bcopy

sv_step lda t4                  ; dest step = width
        clc
        adc #1
        sta bc_ds
        lda t5
        adc #0
        sta bc_ds+1
        rts
; (t4:t5 + 1) * (t6 + 1) / 256 rounded up -> X:A
sv_size lda #0
        sta t0
        sta t1
        ldy t6
        iny
svs_l   clc
        lda t0
        adc bc_ds
        sta t0
        lda t1
        adc bc_ds+1
        sta t1
        dey
        bne svs_l
        lda t0
        cmp #1                  ; C = 1 if low byte <> 0
        lda t1
        adc #0
        ldx #0
        bcc *+3
        inx
        rts
sv_p    dta a(V_SAVE >> 8)
sv_n    dta a(0)
