; Host functions: kx.exe natives the scripts call (see HOSTS.md).
; In: hargc, argument words ha, ha+2, ...  Out: hret.  X, Y, all work
; variables free (the VM saved its state).

.macro GW                       ; G word / byte address
        G_BASE+:1
.endm

; ------------------------------------------------------------ simple
h_f3    lda #$34                ; copy check
        sta hret
        lda #$12
        sta hret+1
        rts

h_107                           ; close
h_e8                            ; KX.CRD check
h_4                             ; (sound driver: wait for the fade)
        rts
h_106                           ; open a VOL entry: not found -> 0
        lda #0
        sta hret
        sta hret+1
        rts

; ------------------------------------------------------------ pages
h_ad    lda #0
        beq set_page
h_ae    lda #2
        bne set_page
h_af    lda #3
        bne set_page
h_b0    lda G_BASE+$1396
        jmp set_page
; b2(n): page n shown and drawn on (the display shows page 0 only)
h_b2    lda ha
        sta G_BASE+$1396
        lda #0
        sta G_BASE+$1397
        lda ha
        jmp set_page
h_b1    lda G_BASE+$1396
        eor #1
; G+139C = A: 0 / 1 = VGA pages, 2 / 3 = memory page
set_page
        sta G_BASE+$139c
        ldx #0
        stx G_BASE+$139d
        cmp #2                  ; (a memory page: pictures and blits only;
        bcs sp_m                ; text and boxes stay on the VGA page, as
        sta gpage               ; the PC's G+1350)
        rts
sp_m    sta mempg
        rts
mempg   dta 2

; clear the page
h_74    lda #0
        sta rx0
        sta rx0+1
        sta ry0
        sta rcol
        lda #<639
        sta rx1
        lda #>639
        sta rx1+1
        lda #SCRH-1
        sta ry1
        jmp rect_fill

; ------------------------------------------------------------ pictures
h_51
h_52    lda gpage               ; (a memory page selected: there)
        pha
        lda G_BASE+$139c
        cmp #2
        bcc h52_v
        lda mempg
        sta gpage
h52_v   ldx ha
        lda ha+1
        jsr pic_show
        pla
        sta gpage
        lda #0
        rol
        sta hret
        beq h51_x
        jmp h_74                ; not on the cartridge (story pictures): black
h51_x   rts

; ------------------------------------------------------------ palettes
h_70    ldx #<pal_def
        lda #>pal_def
        jmp set_pal16
h_71    lda G_BASE+$1491
        ora G_BASE+$1482
        bne h71_x
        ldx #<pal_cur
        lda #>pal_cur
        jmp set_pal16
h71_x   rts
h_73    lda G_BASE+$1491
        ora G_BASE+$1482
        bne h71_x
        sec
        jmp pal_fade

; ------------------------------------------------------------ text banks
; load message bank n: 1 if it exists (G+14A7 too)
h_58    lda ha
        sta t0
        lda #0
        sta t1
        asl t0
        rol t1
        asl t0
        rol t1
        clc
        lda t0
        adc #<($8000+TXT_DIR)
        sta p0
        lda t1
        adc #>($8000+TXT_DIR)
        sta p0+1
        lda #DIR_BANK
        sta cbank
        sta CARTSEL
        ldy #3
        lda (p0),y
        beq h58_x
        ldy #0
        lda (p0),y
        sta txt_bank
        iny
        lda (p0),y
        sta txt_addr
        iny
        lda (p0),y
        sta txt_addr+1
        lda #1
h58_x   sta hret
        sta G_BASE+$14a7
        rts

txt_bank dta 0
txt_addr dta a(0)

; ------------------------------------------------------------ driver
h_29    lda ha                  ; cursor := x, y
        sta dcx
        sta dleft
        lda ha+1
        sta dcx+1
        sta dleft+1
        lda ha+2
        sta dcy
        lda ha+3
        sta dcy+1
        rts
h_3b    lda ha+4
        sta d3
h_2a    lda ha
        sta dfg
        lda ha+2
        sta dbg
        rts
h_37    lda dattr               ; attribute bits on (-> old)
        sta hret
        ora ha
        sta dattr
        lda dattr+1
        sta hret+1
        ora ha+1
        sta dattr+1
        rts
h_38    lda dattr               ; attribute bits off (-> old)
        sta hret
        lda ha
        eor #$ff
        and dattr
        sta dattr
        lda dattr+1
        sta hret+1
        lda ha+1
        eor #$ff
        and dattr+1
        sta dattr+1
        rts
h_3e    ldx dsp                 ; push the cursor
        cpx #32
        bcs h3e_x
        lda dcx
        sta dstk,x
        lda dcx+1
        sta dstk+1,x
        lda dcy
        sta dstk+2,x
        lda dcy+1
        sta dstk+3,x
        inx
        inx
        inx
        inx
        stx dsp
h3e_x   rts
h_3f    ldx dsp                 ; pop it
        beq h3e_x
        dex
        dex
        dex
        dex
        stx dsp
        lda dstk,x
        sta dcx
        sta hret
        lda dstk+1,x
        sta dcx+1
        sta hret+1
        lda dstk+2,x
        sta dcy
        lda dstk+3,x
        sta dcy+1
        rts

; colours: b7(fg, bg, c3), b6(fg, bg), ba(bg << 4 | fg)
h_b7    lda ha+4
        sta G_BASE+$144e
        sta d3
h_b6    lda ha
        sta G_BASE+$144a
        sta dfg
        lda ha+2
        sta G_BASE+$144c
        sta dbg
        rts
h_ba    lda ha
        and #15
        pha
        lda ha
        lsr
        lsr
        lsr
        lsr
        sta ha+2
        pla
        sta ha
        lda #0
        sta ha+1
        sta ha+3
        jmp h_b6

; filled box 42(x, y, w, h, colour)
h_42    lda ha                  ; x0 = x, x1 = x + w - 1
        sta rx0
        clc
        adc ha+4
        sta rx1
        lda ha+1
        sta rx0+1
        adc ha+5
        sta rx1+1
        lda rx1
        bne *+4
        dec rx1+1
        dec rx1
        lda ha+3                ; y0 = y / 2, y1 = (y + h - 1) / 2
        lsr
        lda ha+2
        ror
        sta ry0
        clc
        lda ha+2
        adc ha+6
        sta t0
        lda ha+3
        adc ha+7
        sta t1
        lda t0
        bne *+4
        dec t1
        dec t0
        lsr t1
        ror t0
        lda t0
        sta ry1
        lda ha+8
        sta rcol
        jmp rect_fill

; box outline 44(x1, y1, x2, y2, thickness) in the text colour: the frame,
; then thickness - 1 more lines right and below
h_44    lda dfg
        sta rcol
        jsr h44_ln
        dec ha+8
        beq h44_x
        bmi h44_x
        ; shadow: right and bottom
        inc ha+4
        bne *+4
        inc ha+5
        inc ha+6
        bne *+4
        inc ha+7
        lda dfg
        sta rcol
        jsr h44_ln
h44_x   rts
; outline (ha .. ha+7)
h44_ln  lda ha+3                ; top
        lsr
        lda ha+2
        ror
        sta ry0
        sta ry1
        jsr h44_hz
        lda ha+7                ; bottom
        lsr
        lda ha+6
        ror
        sta ry0
        sta ry1
        jsr h44_hz
        lda ha+3                ; left, right
        lsr
        lda ha+2
        ror
        sta ry0
        lda ha+7
        lsr
        lda ha+6
        ror
        sta ry1
        lda ha
        sta rx0
        sta rx1
        lda ha+1
        sta rx0+1
        sta rx1+1
        jsr rect_fill
        lda ha+4
        sta rx0
        sta rx1
        lda ha+5
        sta rx0+1
        sta rx1+1
        jmp rect_fill
h44_hz  lda ha
        sta rx0
        lda ha+1
        sta rx0+1
        lda ha+4
        sta rx1
        lda ha+5
        sta rx1+1
        jmp rect_fill

; ------------------------------------------------------------ messages
; 88(n): system message n -> TEXTBUF (pointer)
; ce(n): print system message n at the cursor -> its width
h_ce    jsr h_88
        lda #<TEXTBUF
        sta p2
        lda #>TEXTBUF
        sta p2+1
        lda #0
        sta fa_i
        lda dcx
        pha
        jsr pf_run
        pla
        sta t0
        sec
        lda dcx
        sbc t0
        sta hret
        lda #0
        sta hret+1
        rts

; 1005(fmt, ...): printf at the cursor
h_1005  lda ha
        sta p2
        lda ha+1
        sta p2+1
        lda #2
        sta fa_i
        jmp pf_run

; 1007(dst, fmt, ...): sprintf -> length
h_1007  lda ha
        sta p3
        lda ha+1
        sta p3+1
        lda ha+2
        sta p2
        lda ha+3
        sta p2+1
        lda #4
        sta fa_i
        lda #<pf_buf
        sta pf_out
        lda #>pf_buf
        sta pf_out+1
        jsr pf_run
        lda #0
        tay
        sta (p3),y
        sec
        lda p3
        sbc ha
        sta hret
        lda p3+1
        sbc ha+1
        sta hret+1
        lda #<dputc
        sta pf_out
        lda #>dputc
        sta pf_out+1
        rts

h_41    rts


; 90(picture): a story scene - black, then the picture (censored or text
; ones, see scenes.json: black stays), dialogue without the frame after it;
; drawn on page 0, not the memory page (the map's sprite sheet is there)
h_90    jsr h_73
        lda #0
        sta G_BASE+$1396
        sta G_BASE+$1397
        jsr h_ad
        jsr h_74
        lda G_BASE+$1330
        ora #$ff
        sta G_BASE+$1330
        lda #0
        sta G_BASE+$1497
        sta G_BASE+$1495
        lda G_BASE+$139c        ; straight onto the screen: the memory page
        pha                     ; holds the map's sprite sheet
        lda #0
        jsr set_page
        jsr h_52
        pla
        jsr set_page
        jmp h_72

; f2(): the title menu's "Credits" (no f2 in the game: tools/scripts.py
; puts it there in place of f0, exit to DOS): popup 0x1617, any key
h_f2    lda #<$1617
        sta ha
        lda #>$1617
        sta ha+1
        lda #$ff
        sta ha+2
        sta ha+3
        jmp h_95

; sound effects: TODO (KXEFF). ea(n) plays effect n (1 = played; 0 as
; with sound off), f4(n) = ea + 17, 17 waits for it; 27 starts music 0xfa0
h_e0                            ; (saves KX.CFG on the PC)
h_a9                            ; (map window size: not yet)
h_f4
h_16                            ; (sound driver housekeeping)
h_17
h_27
h_c4                            ; mouse off / on
h_c5
h_1                             ; sound driver / music: none
h_24
h_25
h_26
h_28
h_100
h_10a
h_0                             ; play effect (n, channel)
h_5                             ; stop all
h_8
h_3                             ; (sound driver: stop / fade a channel)
h_6
h_1e
h_21                            ; wait for the music's end
h_8b                            ; next story picture: none on the cartridge
h_47                            ; (STATUS debug menu keys)
h_9     rts

; f8: QUAKE's second memory buffer (its copy of the hidden page) - here page
; 3, the battle sheets (loaded again for every battle), so the map's sprite
; sheets on the memory page survive; f9 (o_f9) switches back
h_f8    lda mempg
        sta f8_pg
        lda #3
        sta mempg
        rts
f8_pg   dta 0                   ; (0: no f8 open)
h_48    lda #1                  ; (STATUS debug menu: a key -> leave)
        sta hret
        lda #0
        sta hret+1
        rts

; 102() / 103(): G+582 / 2 = 2 / 3 (f_348e)
h_102   lda #4
        bne h103_c
h_103   lda #6
h103_c  sta t0
        lda G_BASE+$582
        and #$fe
        ldx #0
        cmp t0
        bne *+3
        inx
        stx hret
        lda #0
        sta hret+1
        rts


; 34(x): the text cursor's x (ca5:0680); 45(c): the frame colour for 46
h_34    lda ha
        sta dcx
        lda ha+1
        sta dcx+1
        rts
h_45    lda ha
        sta sh_c45
        rts
sh_c45  dta 7
