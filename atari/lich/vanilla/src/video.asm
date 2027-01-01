; ------------------------------------------------------------------
; The lines of the screen: display lists, display interrupt tables, colours, players.
; 22 character lines of the dungeon (23 while it scrolls, 177 lines of the picture either way),
; two lines for messages and the status line.  A window replaces some lines of the dungeon.
; ------------------------------------------------------------------
NL      = 32                ; entries per screen in the tables below
; colour sets (4 colours each, see colours)
CS_MAP  = 0
CS_MSG  = 1
CS_HUD  = 2
CS_TXT  = 3
CS_PIC  = 4
CS_ORN  = 5
NCS     = 6
colours :NCS*4 dta 0
pmcol   dta $ca,$24,$0c,$26     ; the hero and the weapon
shade   :NCS*4 dta 0            ; the same, as dark as the fade asks
pmsh    dta 0,0,0,0
faded   dta $ff                 ; the fade that shade was made for
dt_ch   :2*NL dta 0
dt_c0   :2*NL dta 0
dt_c1   :2*NL dta 0
dt_c2   :2*NL dta 0
dt_c3   :2*NL dta 0
dt_set  :2*NL dta 0
commit_req dta 0
shown   dta 0
dl_fx   dta 0,0                 ; HSCROL and VSCROL of both screens
dl_fy   dta 0,0
vmode   dta 0                   ; 0 dungeon, 1 a picture or the title have the screen
vdl     dta a(0)                ; their display list
vdma    dta 0
dl_b    dta 0
dl_y    dta 0
win_top dta 0                   ; first line of the window, its lines (0: none)
win_n   dta 0
win_pic dta 0                   ; 1: with a picture
hx_old  dta 0                   ; top line of the players in memory

video_vbi
        lda vmode
        jne vv_pic
        lda commit_req
        beq vv_1
        lda #0
        sta commit_req
        lda #1
        sec
        sbc shown
        sta shown
        jsr hero_show
        lda #$3e
        sta DMACTL
        lda #3
        sta GRACTL
vv_1    ldx shown
        lda dlp_lo,x
        sta DLISTL
        lda dlp_hi,x
        sta DLISTH
        lda dl_fx,x
        sta HSCROL
        lda dl_fy,x
        sta VSCROL
        lda dli_0,x
        tax
        lda dt_ch,x
        sta CHBASE
        lda dt_c0,x
        sta COLPF0
        lda dt_c1,x
        sta COLPF1
        lda dt_c2,x
        sta COLPF2
        lda dt_c3,x
        sta COLPF3
        inx
        stx dl_i
        jsr dli_next
        lda #0
        sta COLBK
        lda #$c0
        sta NMIEN
        ldx #3
vv_2    lda pmsh,x
        ldy hero_fl
        beq vv_3
        lda #$0e
vv_3    sta COLPM0,x
        dex
        bpl vv_2
        rts
vv_pic  lda #$40
        sta NMIEN
        lda #>SETF              ; (nmi writes it every time)
        sta dl_ch
        sta CHBASE
        lda vdl
        sta DLISTL
        lda vdl+1
        sta DLISTH
        lda vdma
        sta DMACTL
        lda #0
        sta GRACTL
        ldx #7
vv_4    sta HPOSP0,x
        dex
        bpl vv_4
        ldx #4
vv_5    sta $d00d,x
        dex
        bpl vv_5
        rts
dlp_lo  dta <DL0,<DL1
dlp_hi  dta >DL0,>DL1
dli_0   dta 0,NL

; the hero's 16 lines into the players
hero_show
        ldx hx_old
        lda #0
        ldy #16
hh_c    sta PM0,x
        sta PM1,x
        sta PM2,x
        sta PM3,x
        inx
        dey
        bne hh_c
        ldx hero_y
        stx hx_old
hh_l    jsr hh_hid              ; not where a window is
        bcs hh_n
        lda hs0,y
        sta PM0,x
        lda hs0+16,y
        sta PM1,x
        lda hs2,y
        sta PM2,x
        lda hs2+16,y
        sta PM3,x
hh_n    inx
        iny
        cpy #16
        bne hh_l
        lda hero_x
        sta HPOSP0
        sta HPOSP0+1
        clc
        adc wpn_dx
        sta HPOSP0+2
        sta HPOSP0+3
        rts
hh_hid  cpx hide_0
        bcc hh_ok
        cpx hide_1
        bcs hh_ok
        sec
        rts
hh_ok   clc
        rts
hide_0  dta 0                   ; lines covered by the window
hide_1  dta 0

; ---------------------------------------------------------- display lists
; the list of screen back, with its table of colours
dl_make ldx back
        lda #0
        ldy fx
        beq dm_x
        lda #8
        sec
        sbc fx
dm_x    sta dl_fx,x
        lda fy
        and #7
        sta dl_fy,x
        ; the same lines as the last time on this screen?
        lda fx
        beq dm_k1
        lda #$80
dm_k1   ora fy
        and #$88
        sta dm_key
        lda modal_top
        sta dm_key+1
        bmi dm_k2
        jsr dm_hide
        ldx back
        bpl dm_k5
dm_k2   lda #0
        sta hide_1
dm_k5   lda win_top
        sta dm_key+2
        lda win_n
        sta dm_key+3
        lda win_pic
        sta dm_key+4
        lda col_gen
        sta dm_key+5
        ldy dmk_at,x
        ldx #5
dm_k3   lda dm_key,x
        cmp dm_old,y
        bne dm_new
        iny
        dex
        bpl dm_k3
        rts
dm_new  ldx back
        ldy dmk_at,x
        ldx #5
dm_k4   lda dm_key,x
        sta dm_old,y
        iny
        dex
        bpl dm_k4
        ldx back
        lda dlp_lo,x
        sta dp
        lda dlp_hi,x
        sta dp+1
        lda dli_0,x
        sta dl_i2
        ldy #0
        lda #$70
        sta (dp),y
        iny
        sta (dp),y
        iny
        lda modal_top
        jpl dm_win
        ; 23 lines, scrolled
        lda fy
        lsr
        lsr
        lsr
        sta dl_y
        lda #23
        sta dl_b
dm_l    lda #$f4                ; ANTIC 4, address, both scrolls, interrupt
        ldx dl_b
        cpx #1
        bne dm_l1
        lda #$54                ; the last one ends the scrolled part
dm_l1   ldx #2
        stx zt                  ; (offset while it is scrolled sideways)
        ldx fx
        bne dm_l2
        ldx #0
        stx zt
dm_l2   jsr dm_map
        dec dl_b
        bne dm_l
        lda #0                  ; its interrupt comes two lines later: it may be one line high,
        sta (dp),y              ; too short for two of them
        iny
        lda #$80
        sta (dp),y
        iny
dm_end  ; messages and status
        lda #0
        sta dl_b
dm_m    lda #$c2
        ldx dl_b
        cpx #2
        bne dm_m1
        lda #$42                ; (nothing to change after the last line)
dm_m1   sta (dp),y
        iny
        lda ln_lo,x
        sta (dp),y
        iny
        lda ln_hi,x
        sta (dp),y
        iny
        lda ln_set,x
        ldx #>SETF
        jsr dm_set
        inc dl_b
        lda dl_b
        cmp #3
        bne dm_m
        lda #$41
        sta (dp),y
        iny
        lda dp
        sta (dp),y
        iny
        lda dp+1
        sta (dp),y
        rts
ln_lo   dta <LINES,<(LINES+40),<(LINES+80)
ln_hi   dta >LINES,>(LINES+40),>(LINES+80)
ln_set  dta CS_MSG,CS_MSG,CS_HUD
; A = instruction: line dl_y of the dungeon
dm_map  sta (dp),y
        iny
        lda dl_y
        lsr
        tax
        lda row50l,x
        sec
        sbc dm_off
        clc
        adc zt
        sta (dp),y
        iny
        lda row50h,x
        adc #0
        ldx back
        clc
        adc scr_hi,x
        sta (dp),y
        iny
        lda dl_y
        lsr
        ldx #>SETU
        bcc dm_map2
        ldx #>SETL
dm_map2 inc dl_y
        lda #CS_MAP
; table entry of the next line: letters X, colours A; keeps Y
dm_set  sty zt+1
        ldy dl_i2
        sta dt_set,y
        cmp dt_set-1,y          ; bit 0: other colours than the line above
        beq dm_same
        inx
dm_same
        sta zt+2
        txa
        sta dt_ch,y
        lda zt+2
        asl
        asl
        tax
        lda shade,x
        sta dt_c0,y
        lda shade+1,x
        sta dt_c1,y
        lda shade+2,x
        sta dt_c2,y
        lda shade+3,x
        sta dt_c3,y
        inc dl_i2
        ldy zt+1
        rts
dl_i2   dta 0
dm_off  dta 4                   ; a scrolled line starts four characters further left
; with a window: 22 resting lines, some of them the window's
dm_win  lda #0
        sta dl_y
        sta dm_off
        sta zt
dm_w    lda dl_y
        sec
        sbc win_top
        cmp win_n
        bcc dm_wl
        lda #$c4
        jsr dm_map
dm_wn   lda dl_y
        cmp #22
        bne dm_w
        lda #$20                ; three lines more, to keep the height
        sta (dp),y
        iny
        lda #4
        sta dm_off
        jmp dm_end
; the lines of the hero that the window hides
dm_hide lda win_top
        jsr times8a
        clc
        adc #24
        sta hide_0
        lda win_n
        jsr times8a
        clc
        adc hide_0
        sta hide_1
        rts
dm_key  :6 dta 0
dm_old  :12 dta $ff
dmk_at  dta 0,6
col_gen dta 0                   ; other colours in shade
; line A of the window: ornament, picture, text, ornament
dm_wl   tax
        beq dm_orn
        inx
        cpx win_n
        beq dm_orn
        dex
        dex
        lda win_pic
        beq dm_txt
        cpx #8
        bcs dm_txp
        lda #$c4
        sta (dp),y
        iny
        txa
        jsr dm_40
        lda zt
        adc #<PICSCR
        sta (dp),y
        iny
        lda zt+1
        adc #>PICSCR
        sta (dp),y
        iny
        lda #CS_PIC
        ldx #>SETP
        jmp dm_wd
dm_txp  txa
        sbc #8
        tax
dm_txt  lda #$c2
        sta (dp),y
        iny
        txa
        jsr dm_40
        lda zt
        adc #<TXT
        sta (dp),y
        iny
        lda zt+1
        adc #>TXT
        sta (dp),y
        iny
        lda #CS_TXT
        ldx #>SETF
        jmp dm_wd
dm_orn  lda #$c4
        sta (dp),y
        iny
        lda #<ORNSCR
        sta (dp),y
        iny
        lda #>ORNSCR
        sta (dp),y
        iny
        lda #CS_ORN
        ldx #>SETP
dm_wd   jsr dm_set
        lda #0
        sta zt
        inc dl_y
        jmp dm_wn
; zt = A * 40, C=0
dm_40   sta zt
        asl
        asl
        adc zt                  ; * 5
        sta zt
        lda #0
        sta zt+1
        asl zt
        rol zt+1
        asl zt
        rol zt+1
        asl zt
        rol zt+1
        clc
        rts

; ---------------------------------------------------------- colours
; the fade has changed: all colours of both screens again
recolor lda fade_k
        cmp faded
        bne rc_go
        rts
rc_go   jsr shade_all
        ldy #2*NL-1
rc_l    lda dt_set,y
        asl
        asl
        tax
        lda shade,x
        sta dt_c0,y
        lda shade+1,x
        sta dt_c1,y
        lda shade+2,x
        sta dt_c2,y
        lda shade+3,x
        sta dt_c3,y
        dey
        bpl rc_l
        rts
; shade = colours - 2 * fade_k
shade_all
        inc col_gen
        lda fade_k
        sta faded
        asl
        sta zt
        ldx #NCS*4+4+4-1        ; (colours and pmcol lie together, so do shade and pmsh)
sh_l    cpx #NCS*4+4
        bcs sh_n
        lda colours,x
        jsr darker
        sta shade,x
sh_n    dex
        bpl sh_l
        rts
; A = colour, darker by zt
darker  sta zt+1
        and #15
        sec
        sbc zt
        bcs dk_1
        lda #0
        ldy fade_k
        cpy #6
        bcs dk_r
dk_1    sta zt+2
        lda zt+1
        and #$f0
        ora zt+2
dk_r    cmp #$10                ; NTSC shows each hue one step further
        bcc dk_g
        clc
        adc hue
        bcc dk_g
        ora #$10
dk_g    rts
hue     dta 0
        .if pmcol != colours+NCS*4 || pmsh != shade+NCS*4
        .error "colour tables"
        .endif
