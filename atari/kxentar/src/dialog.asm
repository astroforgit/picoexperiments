; Messages and dialogue windows (kx.exe f_4313 / f_71a1 parse a message,
; f_43ca / f_41a1 / f_3ddd show them).
;
; A parsed message is lines, each NUL-terminated, then an empty line.  A
; leading "[c:Name]" header sets the text colour (G+134A), the face
; (G+1466) and becomes the line "Name . . . ."; "@DM", "@RF", "@LN", "@SS"
; expand to names.

MSGRAW  = $c400             ; a message as stored (up to $200 bytes)
MSGBUF  = G_BASE+$81e       ; the PC's DS:16F0 (host 89's result)
SPW     = 6                 ; width of a space (the font's is 0; tools/pfont.py)

        .macro peek             ; A = byte at the address in :1 (Y = 0)
        lda :1
        sta p3
        lda :1+1
        sta p3+1
        ldy #0
        lda (p3),y
        .endm
        .macro inc16
        inc :1
        bne *+5
        inc :1+1
        .endm

; ------------------------------------------------------------ parsing
; message t0:t1 of the bank in A (0: the script's bank, else the system
; one) -> (p1) parsed; C = 1 if missing
; a system message (for overlays: rcall keeps no A)
msg_sys lda #1
msg_get pha
        lda t0
        pha
        lda t1
        pha
        pla
        sta t1
        pla
        sta t0
        pla
        bne mg_sys
        lda txt_bank
        sta mb_bank
        lda txt_addr
        sta mb_addr
        lda txt_addr+1
        sta mb_addr+1
        jmp mg_cp
mg_sys  lda t0
        pha
        lda t1
        pha
        lda #SYS_BANK
        jsr msg_bank
        pla
        sta t1
        pla
        sta t0
mg_cp   lda p1
        pha
        lda p1+1
        pha
        lda #<MSGRAW
        sta p1
        lda #>MSGRAW
        sta p1+1
        jsr msg_copy
        pla
        sta p1+1
        pla
        sta p1
        php
        jsr msg_parse
        plp
        rts

; parse MSGRAW into (p1)
msg_parse
        lda #$16
        sta G_BASE+$134a
        lda #0
        sta G_BASE+$134b
        sta G_BASE+$1328
        sta G_BASE+$1329
        lda #$ff
        sta G_BASE+$1466
        sta G_BASE+$1467
        lda #<MSGRAW
        sta p0
        lda #>MSGRAW
        sta p0+1
mp_line jsr mp_get
        beq mp_end
        cmp #'['
        bne mp_c
        ldx G_BASE+$1328
        bne mp_c
        jsr mp_head
mp_c    beq mp_eol
        cmp #'@'
        bne mp_s
        lda #1
        jsr mp_code
        jmp mp_nx
mp_s    jsr mp_put
mp_nx   jsr mp_get
        jmp mp_c
mp_eol  jsr mp_put
        inc G_BASE+$1328
        jmp mp_line
mp_end  jsr mp_put              ; (an empty message: two NULs, for do_2)
        lda #0
        jmp mp_put

mp_get  ldy #0
        lda (p0),y
        inc p0
        bne *+4
        inc p0+1
        cmp #0
        rts
mp_put  ldy #0
        sta (p1),y
        inc p1
        bne *+4
        inc p1+1
        rts

; the "[...]" header ('[' read) -> A = the next character (flags set)
mp_head ldy #1
        lda (p0),y
        cmp #':'
        bne mh_1
        dey
        lda (p0),y              ; text colour digit
        sec
        sbc #'0'
        cmp #$12
        bcc mh_0
        sbc #7
mh_0    sta G_BASE+$134a
        jsr mp_get
        jsr mp_get
mh_1    ldy #1
        lda (p0),y
        cmp #'#'
        beq mh_p
        cmp #'!'
        bne mh_2
mh_p    sta mh_t
        dey
        lda (p0),y              ; a picture from the table at G+146E
        sec
        sbc #'1'
        asl
        tax
        lda G_BASE+$146e,x
        sta G_BASE+$1464
        lda G_BASE+$146f,x
        ldy mh_t
        cpy #'#'
        bne *+4
        ora #$80
        sta G_BASE+$1465
        jsr mp_get
        jsr mp_get
mh_2    ldy #0
        lda (p0),y
        cmp #']'
        bne mh_3
        jsr mp_get
        jmp mp_get
mh_3    ldx #0
        cmp #'+'
        bne mh_4
        dex
        jsr mp_get
mh_4    stx G_BASE+$1466
        stx G_BASE+$1467
        ldy #2
        lda (p0),y
        cmp #']'
        bne mh_5
        lda #0                  ; a two-letter code
        jsr mp_code
        lda cd_dx
        sta G_BASE+$1466
        lda #0
        sta G_BASE+$1467
        jsr mp_get
        jmp mh_6
mh_5    jsr mp_get              ; a name up to ']'
        beq mh_6
        cmp #']'
        beq mh_6
        cmp #'@'
        bne mh_5s
        lda #1
        jsr mp_code
        jmp mh_5
mh_5s   jsr mp_put
        jmp mh_5
mh_6    ldx #0
        lda G_BASE+$148a
        beq mh_d
        ldx #mh_d2-mh_dots
mh_d    lda mh_dots,x
        jsr mp_put
        inx
        cmp #0
        bne mh_d
mh_sk   jsr mp_get              ; skip blanks
        cmp #' '
        beq mh_sk
        cmp #9
        beq mh_sk
        cmp #0
        rts
mh_t    dta 0
mh_dots dta c' . . . .',0
mh_d2   dta c' ....',0

; a code after '@' (A = 1) or in a header (A = 0): two letters
mp_code sta cd_at
        lda #0
        sta cd_dx
        jsr mp_get
        sta cd_c1
        jsr mp_get
        sta cd_c2
        ldx #0
cd_f    lda cd_tab,x
        beq cd_no
        cmp cd_c1
        bne cd_n
        lda cd_tab+1,x
        cmp cd_c2
        beq cd_y
cd_n    txa
        clc
        adc #6
        tax
        bne cd_f
cd_y    lda cd_tab+2,x
        sta cd_dx
        lda cd_tab+3,x
        sta p3
        lda cd_tab+4,x
        sta p3+1
        lda cd_tab+5,x
        sta cd_n2
        ldy #0
cd_s    lda (p3),y
        beq cd_x
        jsr mp_put1
        iny
        cpy cd_n2
        bne cd_s
cd_x    rts
cd_no   lda cd_at
        beq cd_n1
        lda #'@'
        jsr mp_put
cd_n1   lda cd_c1
        jsr mp_put
        lda cd_c2
        jmp mp_put
mp_put1 sty cd_y1               ; (keeps Y)
        jsr mp_put
        ldy cd_y1
        rts
; letters, face, string, most characters
cd_tab  dta c'DM',$24,a(G_BASE+$46a),255
        dta c'RF',$11,a(G_BASE+$4a2),255
        dta c'LN',$0a,a(G_BASE+$4da),255
        dta c'SS',0,a(G_BASE+$d7e),255
        dta c'R1',0,a(G_BASE+$4a2),2
        dta c'L1',0,a(G_BASE+$4da),2
        dta 0
cd_at   dta 0
cd_dx   dta 0
cd_c1   dta 0
cd_c2   dta 0
cd_n2   dta 0
cd_y1   dta 0

; ------------------------------------------------------------ hosts
; 88(n): system message n -> TEXTBUF; 89(n): script message n -> MSGBUF
h_88    lda #<TEXTBUF
        sta p1
        lda #>TEXTBUF
        sta p1+1
        lda #1
        bne h89_g
h_89    lda #<MSGBUF
        sta p1
        lda #>MSGBUF
        sta p1+1
        lda #0
h89_g   pha
        lda p1
        sta hret
        lda p1+1
        sta hret+1
        lda ha
        sta t0
        lda ha+1
        sta t1
        pla
        jmp msg_get

; dc(s): "name" capitalisation: first letter upper case, the rest lower

; c6(n, colour): palette entry n := the PC's GRB colour
h_c6    lda ha+3
        sta pg_hi
        ldx ha+2
        lda ha
; A = entry, X = $0GRB low byte (red, blue), pg_hi = high byte (green)
pal_grb sta t0
        asl
        tay
        txa                     ; (G+13F8 too)
        sta G_BASE+$13f8,y
        lda pg_hi
        sta G_BASE+$13f9,y
        lda t0
        asl
        adc t0
        tay                     ; 3 * n (n < 16)
        txa
        and #$0f                ; blue
        jsr x17
        sta pal_cur+2,y
        txa
        lsr
        lsr
        lsr
        lsr                     ; red
        jsr x17
        sta pal_cur,y
        lda pg_hi
        and #$0f                ; green
        jsr x17
        sta pal_cur+1,y
        ldx #<pal_cur
        lda #>pal_cur
        jmp set_pal16
x17     sta t1                  ; A * 17
        asl
        asl
        asl
        asl
        ora t1
        rts
pg_hi   dta 0

; dialogue: c8(n) = (0, n, n), c9(a, b) = (0, a, b), ca(n) = (G+1356, n, n),
; cb(a, b) = (G+1356, a, b), cc(n) = (-1, n, n)
h_c8    lda #0
        tax
        beq hc8_1
h_ca    lda G_BASE+$1356
        ldx G_BASE+$1357
hc8_1   sta dl_face
        stx dl_face+1
        lda ha
        sta dl_last
        lda ha+1
        sta dl_last+1
        jmp dlg_seq
h_c9    lda #0
        tax
        beq hc9_1
h_cb    lda G_BASE+$1356
        ldx G_BASE+$1357
hc9_1   sta dl_face
        stx dl_face+1
        lda ha+2
        sta dl_last
        lda ha+3
        sta dl_last+1
        jmp dlg_seq
h_cc    lda #$ff
        tax
        bne hc8_1

; messages ha .. dl_last, step G+13A2, in window style dl_face
dlg_seq lda ha
        sta dl_id
        lda ha+1
        sta dl_id+1
        jsr h_6d
ds_l    lda dl_last+1           ; while id <= last
        cmp dl_id+1
        bcc ds_x
        bne ds_1
        lda dl_last
        cmp dl_id
        bcc ds_x
ds_1    jsr dlg_one
        and #$40                ; Esc skips the rest of the set
        bne ds_x
ds_2    clc
        lda dl_id
        adc G_BASE+$13a2
        sta dl_id
        lda dl_id+1
        adc G_BASE+$13a3
        sta dl_id+1
        bcc ds_l
ds_x    lda #0
        sta hret
        sta hret+1
        rts

; one message: dl_id (0: the system text in TEXTBUF) -> A = the key
dlg_one lda dl_id
        ora dl_id+1
        bne do_1
        lda #<TEXTBUF
        sta dl_buf
        lda #>TEXTBUF
        sta dl_buf+1
        jmp do_2
do_1    lda #<MSGBUF
        sta p1
        sta dl_buf
        lda #>MSGBUF
        sta p1+1
        sta dl_buf+1
        lda dl_id
        sta t0
        lda dl_id+1
        sta t1
        lda #0
        jsr msg_get
do_2    peek dl_buf
        iny
        ora (p3),y
        bne do_3
        lda #0                  ; empty
        rts
do_3    lda gpage
        pha
        lda #0
        sta gpage
        jsr dlg_win
        jsr txt_colour
        jsr dlg_text
        sta dl_key
        pla
        sta gpage
        lda #0
        sta G_BASE+$145a
        sta G_BASE+$145b
        sta G_BASE+$1458
        sta G_BASE+$1459
        sta G_BASE+$1464
        sta G_BASE+$1465
        lda dl_key
        rts

; choose (and draw) the window -> dl_wx, dl_wy, dl_ww, dl_wh
dlg_win ldx #win_b-win_t        ; no in-game frame: the bottom panel
        lda G_BASE+$1495
        bne dw_g
        jmp dw_set
dw_g    lda dl_face+1
        bmi dw_nf               ; (custom windows: as without a face)
        lda G_BASE+$1467
        bmi dw_nf
        lda G_BASE+$1466
        bne dw_f1
        lda dl_face
dw_f1   sta dl_f
        sec
        sbc #1
        cmp #$25
        bcs dw_nf
        lda G_BASE+$1497        ; the face box, unless it shows this face
        and #2
        beq dw_fd
        lda dl_f
        cmp G_BASE+$1468
        beq dw_fs
dw_fd   lda #2                  ; (pictures without their palettes)
        sta G_BASE+$1485
        lda dl_f
        sta G_BASE+$1468
        ldx #<$17c
        lda #>$17c
        jsr pic_show
        clc
        lda dl_f
        adc #<$14d
        tax
        lda #>$14d
        adc #0
        jsr pic_show
        lda #0
        sta G_BASE+$1485
dw_fs   lda G_BASE+$1497
        ora #2
        sta G_BASE+$1497
        ldx #0
        beq dw_set
dw_nf   lda G_BASE+$1497        ; the plain box (after a face: the screen
        and #2                  ; again first, like the PC)
        beq dw_n1
        jsr h_7e
dw_n1   lda G_BASE+$1497
        and #1
        bne dw_ns
        lda #2
        sta G_BASE+$1485
        ldx #<$17d
        lda #>$17d
        jsr pic_show
        lda #0
        sta G_BASE+$1485
dw_ns   lda G_BASE+$1497
        ora #1
        sta G_BASE+$1497
        ldx #win_n-win_t
dw_set  ldy #0
dw_c    lda win_t,x
        sta dl_wx,y
        inx
        iny
        cpy #8
        bne dw_c
        lda G_BASE+$1330
        ora #2
        sta G_BASE+$1330
        rts
win_t   dta a(216),a(72),a(336),a(100)  ; with a face
win_n   dta a(152),a(72),a(336),a(100)  ; without
win_b   dta a(40),a(312),a(560),a(80)   ; no frame

; text colour (f_303d): palette entry 8 from the speaker's colour
txt_colour
        lda G_BASE+$134c
        bne tc_1
        lda G_BASE+$134a
        and #7
tc_1    sta G_BASE+$134e
        and #7
        asl
        tax
        lda tc_tab,x
        sta G_BASE+$1428
        sta t2
        lda tc_tab+1,x
        sta G_BASE+$1429
        sta pg_hi
        ldx t2
        lda #8
        jmp pal_grb
tc_tab  dta a($fff),a($66f),a($7f4),a($2ed),a($e44),a($e2f),a($ee5),a($eee)

; ------------------------------------------------------------ the text
; show dl_buf in the window: wrapped, justified, a page of lines at a
; time; -> A = the key that ended it
dlg_text
        lda dl_wh               ; lines a page = height / 20
        ldx #0
        sec
dt_d    sbc #20
        bcc dt_d1
        inx
        bne dt_d
dt_d1   stx dl_lpp
        jsr dlg_clr
        lda dl_buf
        sta dl_p
        lda dl_buf+1
        sta dl_p+1
dt_line peek dl_p               ; a source line
        beq dt_end
dt_seg  jsr seg_find
        lda dl_ln
        cmp dl_lpp
        bcc dt_dr
        jsr dlg_key             ; page full
        sta dl_k1
        and #$40                ; Esc: end the message here
        beq dt_pg
        lda dl_k1
        rts
dt_pg   jsr dlg_clr
dt_dr   jsr seg_draw
        inc dl_ln
        lda sg_last
        bne dt_nl
        lda sg_e                ; go on after the blanks
        sta dl_p
        lda sg_e+1
        sta dl_p+1
dt_bl   peek dl_p
        cmp #' '
        bne dt_seg
        inc16 dl_p
        jmp dt_bl
dt_nl   lda sg_e                ; next source line
        sta dl_p
        lda sg_e+1
        sta dl_p+1
        inc16 dl_p
        jmp dt_line
dt_end  lda dl_nw                ; (a text picture: no key)
        bne dt_nw
        jmp dlg_key
dt_nw   lda #0
        rts

dlg_clr lda #0
        sta dl_ln
        sta rcol
        lda dl_wx
        sta rx0
        clc
        adc dl_ww
        sta rx1
        lda dl_wx+1
        sta rx0+1
        adc dl_ww+1
        sta rx1+1
        lda rx1
        bne *+4
        dec rx1+1
        dec rx1
        lda dl_wy+1
        lsr
        lda dl_wy
        ror
        sta ry0
        clc
        lda dl_wy
        adc dl_wh
        sta t0
        lda dl_wy+1
        adc dl_wh+1
        lsr
        lda t0
        ror
        sec
        sbc #1
        sta ry1
        jmp rect_fill

; wait for Enter / Space / Esc -> A
dlg_key jsr wait_frame
        jsr key_new
        and #$70
        beq dlg_key
        pha
        jsr h_6d
        pla
        rts

; from dl_p: the words that fit -> sg_e (end), sg_w (width), sg_n (blanks
; inside), sg_last (1: the line ends there)
seg_find
        lda dl_p
        sta sg_i
        sta sg_e
        lda dl_p+1
        sta sg_i+1
        sta sg_e+1
        lda #0
        sta sg_w
        sta sg_w+1
        sta sg_n
        sta sg_last
sf_w    lda #0                  ; blanks before the next word
        sta sf_bw
        sta sf_bw+1
        sta sf_bn
sf_b    peek sg_i
        cmp #' '
        bne sf_b1
        inc sf_bn
        lda #SPW
        jsr sf_addb
        inc16 sg_i
        jmp sf_b
sf_b1   cmp #0
        bne sf_wd
        lda #1                  ; end of the line
        sta sg_last
        lda sg_w
        ora sg_w+1
        bne sf_x
        lda sg_i                ; (only blanks: the line is empty)
        sta sg_e
        lda sg_i+1
        sta sg_e+1
sf_x    rts
sf_wd   lda #0                  ; the word's width
        sta sf_ww
        sta sf_ww+1
        lda sg_i
        sta sf_k
        lda sg_i+1
        sta sf_k+1
sf_c    peek sf_k
        beq sf_c1
        cmp #' '
        beq sf_c1
        tax
        lda pwidth,x
        clc
        adc sf_ww
        sta sf_ww
        bcc *+5
        inc sf_ww+1
        inc16 sf_k
        jmp sf_c
sf_c1   clc                     ; t = width + blanks + word
        lda sg_w
        adc sf_bw
        sta t0
        lda sg_w+1
        adc sf_bw+1
        sta t1
        clc
        lda t0
        adc sf_ww
        sta t0
        lda t1
        adc sf_ww+1
        sta t1
        lda sg_w                ; the first word always goes
        ora sg_w+1
        beq sf_ok
        lda t0                  ; t >= window width: stop before it
        cmp dl_ww
        lda t1
        sbc dl_ww+1
        bcs sf_x
sf_ok   lda t0
        sta sg_w
        lda t1
        sta sg_w+1
        clc
        lda sg_n
        adc sf_bn
        sta sg_n
        lda sf_k
        sta sg_i
        sta sg_e
        lda sf_k+1
        sta sg_i+1
        sta sg_e+1
        jmp sf_w
sf_addb clc
        adc sf_bw
        sta sf_bw
        bcc *+5
        inc sf_bw+1
        rts

; draw dl_p .. sg_e on line dl_ln (justified unless the line ends)
seg_draw
        lda dl_wx
        sta gx
        lda dl_wx+1
        sta gx+1
        lda dl_nw               ; (a text picture: centred)
        beq sd_nc
        sec
        lda dl_ww
        sbc sg_w
        sta t0
        lda dl_ww+1
        sbc sg_w+1
        lsr
        ror t0
        sta t1
        clc
        lda gx
        adc t0
        sta gx
        lda gx+1
        adc t1
        sta gx+1
sd_nc
        lda dl_wy+1             ; gy = wy / 2 + 10 * line
        lsr
        lda dl_wy
        ror
        ldx dl_ln
        beq sd_y
        clc
        adc #10
        dex
        bne *-3
sd_y    sta gy
        lda #8
        sta tfg
        lda #0                  ; extra width a blank: (ww - w) / n
        sta sd_q
        sta sd_r
        lda sg_last
        bne sd_go
        lda sg_n
        beq sd_go
        sec
        lda dl_ww
        sbc sg_w
        sta t0
        lda dl_ww+1
        sbc sg_w+1
        sta t1
        ldx #0
sd_dv   lda t0                  ; (small: by subtraction)
        sec
        sbc sg_n
        tay
        lda t1
        sbc #0
        bcc sd_d1
        sta t1
        sty t0
        inx
        bne sd_dv
sd_d1   stx sd_q
        lda t0
        sta sd_r
sd_go   lda dl_p
        sta sd_i
        lda dl_p+1
        sta sd_i+1
sd_l    lda sd_i
        cmp sg_e
        bne sd_c
        lda sd_i+1
        cmp sg_e+1
        beq sd_x
sd_c    peek sd_i
        cmp #' '
        bne sd_g
        lda #SPW
        clc
        adc sd_q
        clc
        adc gx
        sta gx
        bcc *+4
        inc gx+1
        lda sd_r
        beq sd_n
        dec sd_r
        inc gx
        bne sd_n
        inc gx+1
        jmp sd_n
sd_g    cmp #9
        beq sd_n
        jsr pglyph
sd_n    inc16 sd_i
        jmp sd_l
sd_x    rts

dl_face dta a(0)
dl_last dta a(0)
dl_id   dta a(0)
dl_buf  dta a(0)
dl_nw   dta 0                   ; 1: dlg_text does not wait for a key
dl_key  dta 0
dl_k1   dta 0
dl_f    dta 0
dl_wx   dta a(0)
dl_wy   dta a(0)
dl_ww   dta a(0)
dl_wh   dta a(0)
dl_lpp  dta 0
dl_ln   dta 0
dl_p    dta a(0)
sg_i    dta a(0)
sg_e    dta a(0)
sg_w    dta a(0)
sg_n    dta 0
sg_last dta 0
sf_bw   dta a(0)
sf_bn   dta 0
sf_ww   dta a(0)
sf_k    dta a(0)
sd_q    dta 0
sd_r    dta 0
sd_i    dta a(0)
