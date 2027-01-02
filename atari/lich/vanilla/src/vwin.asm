; ------------------------------------------------------------------
; Windows as text lines, messages, the status line; texts out of the cartridge.
; (Bank I.  The rules for windows are those of ../src/windows.asm.)
; ------------------------------------------------------------------
; texts that the VBXE version keeps in 4K banks of its memory: gen/layout.asm says where they are
;   $34 story and abilities, $35 junk lines and verses, $36 window pages, $2a and $24 verses
page_load                       ; page A (512 bytes) of bank X -> the backpack's text memory
        stx pl_bank
        asl
        sta ptr+1
        lda #0
        sta ptr
        mwa #inv_text ptr2
        lda pl_bank
        ldx #0
        jsr text_get
        inc ptr+1
        inc ptr2+1
        lda pl_bank
        ldx #128
        jsr text_get
        lda #128                ; (its number of rows)
        sta ptr
        mwa #SPARE1 ptr2
        lda pl_bank
        ldx #1
        jsr text_get
        lda SPARE1
        sta pg_n
        jmp memo_flush
pg_n    dta 0
pg_i    dta 0
pl_bank dta 0

; page A of the window pages: its rows become lines of w_i
page_window
        ldx #$36
        jsr page_load
page_lines
        lda #0
        sta pg_i
pgw_l   lda pg_i
        cmp pg_n
        bcs pgw_r
        jsr page_line
        jsr win_line
        inc pg_i
        bne pgw_l
pgw_r   rts

; alert with the one or two rows of junk line A
fluff_alert
        sta jk_line
        lda #0
        sta sa_hdr
        sta jk_i
        ldx #24
        jsr win_new
        lda #90
        sta sa_life
fla_l   jsr sb_clear
        lda jk_line             ; line * 64 + row * 32
        lsr
        lsr
        sta ptr+1
        lda jk_line
        lsr
        ror
        ror
        and #$c0
        ldx jk_i
        beq fla_r
        ora #$20
fla_r   sta ptr
        mwa #SPARE1 ptr2
        lda #$35
        ldx #32
        jsr text_get
        mwa #SPARE1 sp
        jsr sb_str
        lda sb_n
        beq fla_n
        lda jk_i
        jsr win_linebuf
fla_n   inc jk_i
        lda jk_i
        cmp #2
        bne fla_l
        jsr sa_fin
        lda #20                 ; after the menus have closed
        sta wn_dly,x
        rts

; verse page A -> the backpack's text memory.  Bank $2a starts with two bytes per page: its
; place, from $a000 on in bank $35, from $b000 on in bank $24.
verse_page
        asl
        sta ptr
        lda #0
        rol
        sta ptr+1
        mwa #SPARE1 ptr2
        lda #$2a
        ldx #2
        jsr text_get
        mwa #inv_text ptr2
        lda SPARE1
        sta ptr
        lda SPARE1+1
        pha
        and #$0f
        sta ptr+1
        pla
        ldy #$2a
        cmp #$a0
        bcc vp_1
        ldy #$35
        cmp #$b0
        bcc vp_1
        ldy #$24
vp_1    tya
        ldx #0
        jsr text_get
        jmp memo_flush

; ---------------------------------------------------------- the window about monster look_e
look_show
        ldy e_id,x
        sty look_k
        lda #4
        ldx #LOOK_TOP
        jsr win_new
        ldy look_k
        lda m_abil,y
        sta look_ab
        lda m_abil2,y
        sta look_ab+1
        lda m_abil3,y
        sta look_ab+2
        lda mname_lo,y
        sta sp
        lda mname_hi,y
        sta sp+1
        jsr win_line
        lda look_k
        ora #$40                ; (see face_pic)
        jsr pic_on
        jsr sb_clear
        mwa #s_look_hp sp
        jsr sb_str
        ldx look_e
        lda e_hp,x
        jsr sb_num
        lda #G_SLASH
        jsr sb_glyph
        ldx look_e
        lda e_hpmax,x
        jsr sb_num
        mwa #s_look_atk sp
        jsr sb_str
        ldx look_e
        lda e_atk,x
        jsr sb_num
        lda #0
        sta look_n
        sta look_k
        jsr win_linebuf
lsh_a   lsr look_ab+2
        ror look_ab+1
        ror look_ab
        bcc lsh_n
        jsr look_row
lsh_n   inc look_k
        lda look_k
        cmp #ABILITIES
        bne lsh_a
        lda look_n
        bne lsh_2
        jsr look_row            ; row ABILITIES: it has none
lsh_2   lda #0
        jsr win_finish
        lda #0
        jsr add_modal
        ldx w_i
        inx
        stx look_w
        lda #36
        jmp sfx
; text row look_k of the abilities is a new line of the window
look_row
        lda look_n
        cmp #10
        bcs lr_r
        inc look_n
        jsr page_line           ; sp -> its place in the backpack's text memory
        mwa sp ptr2
        lda look_k
        lsr
        lsr
        lsr
        clc
        adc #$0c
        sta ptr+1
        lda look_k
        asl
        asl
        asl
        asl
        asl
        sta ptr
        lda #$34
        ldx #32
        jsr text_get
        jsr memo_flush
        jmp win_line
lr_r    rts

; ---------------------------------------------------------- every tick: lives of the windows, and
; the lines of the screen when something has changed
win_draw
        jsr hud_check
        lda #$ff
        sta wd_msg
        lda #0
        sta wd_i
wd_l    ldy wd_i
        cpy nwin
        bcs wdr_e
        ldx win_list,y
        lda wn_dly,x
        beq wd_1
        dec wn_dly,x
        jmp wd_n
wd_1    lda wn_haslife,x
        beq wd_n
        dec wn_life,x
        beq wd_del
        bmi wd_del
        stx wd_msg              ; the newest message is the one to read
wd_n    inc wd_i
        bne wd_l
wd_del  jsr win_delete
        jmp wd_l
wdr_e    jsr messages
        jmp modal_draw

; ---------------------------------------------------------- messages
messages
        ldx wd_msg
        jmi ms_none
        cpx ms_w
        bne ms_new
        ldy ms_life
        dey
        tya
        sta ms_life
        cmp wn_life,x
        beq ms_r
ms_new  stx ms_w
        lda wn_life,x
        sta ms_life
        jsr ms_clear
        lda #0
        sta ln_n
        sta ln_buf
        ldy wn_hdr,x            ; what has happened with the thing
        beq ms_2
        lda hdr_lo-1,y
        sta sp
        lda hdr_hi-1,y
        sta sp+1
        jsr ln_add
ms_2    ldx ms_w
        lda wn_n,x
        cmp #2
        bcs ms_two
        ldy wl_base,x
        lda wn_lo,y
        sta sp
        lda wn_hi,y
        sta sp+1
        jsr ln_add
        jmp ln_out
ms_two  ldy wl_base,x
        tya
        pha
        jsr ms_line
        lda #0
        jsr ln_row
        pla
        tay
        iny
        jsr ms_line
        lda #1
        jmp ln_row
ms_line lda wn_lo,y
        sta sp
        lda wn_hi,y
        sta sp+1
        lda #0
        sta ln_n
        jmp ln_add
ms_r    rts
ms_none lda #$ff
        cmp ms_w
        beq ms_fl
        sta ms_w
        jsr ms_clear
; no message: words that float over somebody in the VBXE version
ms_fl   ldx #MAXFLT-1
mf_l    lda fl_on,x
        beq mf_n
        lda fl_dly,x
        bne mf_n
        txa
        asl
        asl
        asl
        asl
        clc
        adc #<fl_str
        sta sp
        lda #>fl_str
        adc #0
        sta sp+1
        ldy #4                  ; five letters or more
mf_c    lda (sp),y
        cmp #$ff
        beq mf_n
        dey
        bpl mf_c
        bmi mf_go
mf_n    dex
        bpl mf_l
        lda ms_fx
        bmi ms_r
        lda #$ff
        sta ms_fx
        jmp ms_clear
mf_go   cpx ms_fx
        bne mf_new
        lda fl_life,x           ; (a new one in the same place?)
        cmp ms_fl2
        sta ms_fl2
        bcc ms_r
        beq ms_r
mf_new  stx ms_fx
        lda fl_life,x
        sta ms_fl2
        jsr ms_clear
        lda #0
        sta ln_n
        jsr ln_add
        lda #0
        jmp ln_row

ms_clear
        ldx #79
        lda #0
mc_l    sta LINES,x
        dex
        bpl mc_l
        rts
ms_w    dta $ff
ms_life dta 0
ms_fx   dta $ff
ms_fl2  dta 0
wd_msg  dta 0
wd_i    dta 0
ln_n    dta 0
ln_k    dta 0
ln_buf  :64 dta 0
hdr_lo  dta <hdr_1,0,<hdr_3,0,<hdr_5
hdr_hi  dta >hdr_1,0,>hdr_3,0,>hdr_5

; ln_buf += the string at sp
ln_add  ldy #0
        ldx ln_n
la_l    lda (sp),y
        cmp #$ff
        beq la_r
        cpx #63
        bcs la_r
        sta ln_buf,x
        inx
        iny
        bne la_l
la_r    stx ln_n
        rts
; ln_buf in one or two centred rows
ln_out  lda ln_n
        cmp #39
        bcs lo_two
        lda #0
        jmp ln_row
lo_two  ldx #38                 ; the last space that lets both parts fit
lo_s    lda ln_buf,x
        beq lo_cut
        dex
        bne lo_s
        ldx #38
lo_cut  stx ln_k
        lda ln_n
        pha
        stx ln_n
        lda #0
        jsr ln_row
        pla
        sec
        sbc ln_k
        sta ln_n
        ldy #0
        ldx ln_k
lo_m    lda ln_buf+1,x
        sta ln_buf,y
        inx
        iny
        cpy #40
        bne lo_m
        dec ln_n
        lda #1
; ln_buf centred in message row A
ln_row  tax
        lda #40
        sec
        sbc ln_n
        bcs lw_1
        lda #40
        sta ln_n
        lda #0
lw_1    lsr
        cpx #0
        beq lw_2
        clc
        adc #40
lw_2    tay
        ldx #0
lw_l    cpx ln_n
        bcs lw_r
        lda ln_buf,x
        sta LINES,y
        iny
        inx
        bne lw_l
lw_r    rts

; ---------------------------------------------------------- the window in front
modal_draw
        ldx modal_top
        bpl md_1
        lda #0
        sta win_n
        sta win_pic
        rts
md_1    lda wn_yl,x             ; (0: a new one)
        cmp #$5a
        bne md_new
        lda wn_cur,x
        cmp md_cur
        bne md_new
        lda txt_gen
        cmp md_gen
        bne md_new
        cpx md_w
        bne md_new
        rts
md_new  stx md_w
        lda #$5a
        sta wn_yl,x
        lda wn_cur,x
        sta md_cur
        lda txt_gen
        sta md_gen
        lda #0                  ; no line yet
        sta md_y
        ldy #0
        lda #0
md_cl   sta TXT,y
        sta TXT+256,y
        sta TXT+13*40-256,y
        iny
        bne md_cl
        lda wn_sel,x
        cmp #1
        beq md_bag
        cmp #2
        beq md_sub
        cmp #3
        beq md_ask
        ; lines only
        stx md_main
        jsr win_lines
        jmp md_size
md_ask  lda wn_head,x           ; a verse and its answers
        sta md_main
        tax
        jsr win_lines
        inc md_y
        ldx md_w
        jsr win_lines
        jmp md_size
md_sub  ldy nmodal              ; what to do with the thing chosen in the backpack
        lda modal_stack-2,y
        tax
md_bag  stx md_main
        lda wn_head,x
        tax
        jsr win_lines           ; "Plecak"
        ldx md_main
        jsr win_lines
        inc md_y                ; what the thing is good for
        ldx md_main
        ldy wn_cur,x
        dey
        bmi md_ni
        jsr item_info
md_ni   inc md_y
        ldx md_w
        cpx md_main
        beq md_size
        ; the small menu stands to the right of the chosen line
        ldx md_main
        lda wn_cur,x
        sta md_y
        lda #0
        sta md_i
md_s    jsr md_at               ; dp = row md_y
        ldx md_w
        lda md_i
        clc
        adc wl_base,x
        tay
        lda wn_lo,y
        sta sp
        lda wn_hi,y
        sta sp+1
        ldx #0
        ldy md_i
        iny
        tya
        ldy md_w
        cmp wn_cur,y
        bne md_s1
        ldx #$80
md_s1   stx md_inv
        ldy #27
        lda #G_BAR
        sta (dp),y
        iny
        txa
md_s2   sta (dp),y
        iny
        cpy #38
        bne md_s2
        ldy #29
        jsr put_str
        inc md_y
        inc md_i
        lda md_i
        cmp #2
        bne md_s
        lda #11
        sta md_y
md_size ; picture?
        jsr face_pic
        lda md_y
        clc
        adc #2
        ldx win_pic
        beq md_z1
        adc #8
md_z1   cmp #22
        bcc md_z2
        lda #22
md_z2   sta md_n
        ; where: centred, but the window about a monster leaves the monster in sight
        lda #22
        sec
        sbc md_n
        ldx look_w
        beq md_z3
        ldx look_e
        ldy pl
        pha
        lda e_ty,y
        cmp e_ty,x
        pla
        bcs md_z4               ; it is above: the window goes to the bottom
        lda #0
        beq md_z4
md_z3   lsr
md_z4   and #$fe
        sta win_top
        lda md_n
        sta win_n
        rts
md_w    dta 0
md_cur  dta 0
md_gen  dta 0
md_y    dta 0
md_n    dta 0
md_i    dta 0
md_main dta 0
md_inv  dta 0
md_left dta 0
md_wid  dta 0

; dp = row md_y of TXT
md_at   lda md_y
        sta dp
        asl
        asl
        adc dp                  ; * 5 (<= 65)
        sta dp
        lda #0
        sta dp+1
        asl dp
        rol dp+1
        asl dp
        rol dp+1
        asl dp
        rol dp+1
        lda dp
        clc
        adc #<TXT
        sta dp
        lda dp+1
        adc #>TXT
        sta dp+1
        rts
; the string at sp to dp from column Y on, | md_inv
put_str tya
        clc
        adc dp
        sta dp
        bcc ps_a
        inc dp+1
ps_a    ldy #0
ps_b    lda (sp),y
        cmp #$ff
        beq ps_c
        ora md_inv
        sta (dp),y
        iny
        cpy #38
        bne ps_b
ps_c    rts

; the lines of window X from row md_y on, as one centred block
win_lines
        stx wl_w
        lda #0
        sta wl_i
        sta md_wid
wll_m   jsr wl_get              ; the longest one
        bcs wll_md
        ldy #0
wll_c   lda (sp),y
        cmp #$ff
        beq wll_c1
        iny
        cpy #38
        bne wll_c
wll_c1  cpy md_wid
        bcc wll_m
        sty md_wid
        bcs wll_m
wll_md  lda #40
        sec
        sbc md_wid
        lsr
        sta md_left
        lda #0
        sta wl_i
wll_l   jsr wl_get
        bcs wll_r
        lda md_y
        cmp #13
        bcs wll_r
        jsr md_at
        ldx wl_w
        lda #0
        sta md_inv
        lda wn_cur,x
        beq wll_p
        cmp wl_i                ; (already counted)
        bne wll_p
        lda #$80                ; the chosen line is inverse
        sta md_inv
        ldy md_left
        dey
        ldx md_wid
        inx
        inx
wll_i   sta (dp),y
        iny
        dex
        bne wll_i
wll_p   ldy md_left
        jsr put_str
        inc md_y
        jmp wll_l
wll_r   rts
; sp = line wl_i of window wl_w, then the next; C=1 when there is none
wl_get  ldx wl_w
        lda wl_i
        cmp wn_n,x
        bcs wg_r
        inc wl_i
        clc
        adc wl_base,x
        tay
        lda wn_lo,y
        sta sp
        lda wn_hi,y
        sta sp+1
        clc
wg_r    rts
wl_w    dta 0
wl_i    dta 0

; ---------------------------------------------------------- pictures in windows
; numbers of the pictures in the cartridge: 0 monsters by id, 64 things, 96 later characters,
; 102 characters, 110 events, 118 visitors
face_pic
        ldx md_main
        cpx talk_w
        bne fp_thing
        lda talk_face
        cmp #$80
        bcc fp_1
        and #$7f                ; $80..: later characters
        clc
        adc #96
        bne fp_go
fp_1    cmp #$40                ; $40..: monsters
        bcc fp_2
        and #$3f
        bne fp_go
fp_2    clc
        adc #102
        bne fp_go
fp_thing
        cpx itp_w
        bne fp_none
        ldy wn_cur,x            ; the chosen thing of the backpack
        dey
        bmi fp_none
        lda it_on,y             ; an empty place: picture 64 is black, so the window keeps its size
        beq fp_nil
        lda it_id,y
        cmp #31
        bcc fp_nil
        lda #0
fp_nil  ora #64
fp_go   jsr pic_get
        lda #1
        sta win_pic
        rts
fp_none lda #0
        sta win_pic
        rts

; ---------------------------------------------------------- the status line
hud_check
        ldx pl
        lda e_hp,x
        cmp hud_k
        bne hud_mk
        lda e_hpmax,x
        cmp hud_k+1
        bne hud_mk
        jsr get_dmg
        cmp hud_k+2
        bne hud_mk
        lda pl_lvl
        cmp hud_k+3
        bne hud_mk
        lda pl_xp
        cmp hud_k+4
        bne hud_mk
        lda pl_xp+1
        cmp hud_k+5
        bne hud_mk
        lda pl_depth
        cmp hud_k+6
        bne hud_mk
        lda hud_dirty
        bne hud_mk
        rts
hud_mk  lda #0
        sta hud_dirty
        ldx pl
        lda e_hp,x
        sta hud_k
        lda e_hpmax,x
        sta hud_k+1
        ; a third of the health or less: the line turns red
        ldy #$02
        lda hud_k
        bmi hud_red
        asl
        bcs hud_ok
        adc hud_k
        bcs hud_ok
        cmp hud_k+1
        beq hud_red
        bcs hud_ok
hud_red ldy #$22
hud_ok  cpy colours+CS_HUD*4+2
        beq hud_hp
        sty colours+CS_HUD*4+2
        lda #$ff                ; all colours again (recolor)
        sta faded
hud_hp  jsr get_dmg
        sta hud_k+2
        lda pl_lvl
        sta hud_k+3
        lda pl_xp
        sta hud_k+4
        lda pl_xp+1
        sta hud_k+5
        lda pl_depth
        sta hud_k+6
        jsr sb_clear
        lda #G_HEART
        jsr sb_glyph
        lda hud_k
        jsr sb_snum
        lda #G_SLASH
        jsr sb_glyph
        lda hud_k+1
        jsr sb_num
        lda #10
        jsr hud_tab
        lda #G_SWORD
        jsr sb_glyph
        lda hud_k+2
        jsr sb_snum
        lda #15
        jsr hud_tab
        mwa #s_awans sp         ; experience still missing for the next level
        jsr sb_str
        ldy hud_k+3
        iny
        lda xpreq_lo,y
        sec
        sbc hud_k+4
        sta m_r
        lda xpreq_hi,y
        sbc hud_k+5
        sta m_r+1
        jsr sb_num16
        lda #28
        jsr hud_tab
        mwa #s_floor sp
        jsr sb_str
        lda hud_k+6
        jsr sb_num
        jsr sb_end
        ldx #39
        lda #0
hud_c   sta LINES+80,x
        dex
        bpl hud_c
        ldx #0
hud_p   lda strbuf,x
        cmp #$ff
        beq hud_r
        sta LINES+80+1,x
        inx
        cpx #39
        bne hud_p
hud_r   rts
; spaces up to column A
hud_tab sta hud_t
hud_tl  lda sb_n
        cmp hud_t
        bcs hud_r
        lda #G_SPACE
        jsr sb_glyph
        jmp hud_tl
hud_t   dta 0
hud_k   dta $80,0,0,0,0,0,0
