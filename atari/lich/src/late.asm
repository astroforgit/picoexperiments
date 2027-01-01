; Game code loaded last, over the loading routines of src/stage.asm.
        icl 'lair.asm'
; ---------------------------------------------------------- entry pictures
; Only the cartridge has them: cartridge/make_cart.py sets cart_on.  While the
; screen is black the picture of the floor goes to the map's VRAM and into the
; back buffer, with its colours in place of the title's.  The floor is made
; while it is shown.  $a000-$bfff is the cartridge then: nothing may use entities.
; The two pictures after the last floor are the endings: death and victory.
ENTRY_BANK = 98                 ; two banks per picture, then the palettes
EP_BANK = 33                    ; victory: four large pictures of eight banks,
EP_TEXT = EP_BANK+32            ; five text pages of two
EP_PALS = EP_TEXT+10            ; and all their colours
EP_FIRST = 15
EP_COUNT = 9
MUS_BANK = 76                   ; the music, played by the vertical blank (cartridge/music.asm)
ep_page dta 0
cart_on dta 0
entry_show                      ; A = picture
        ldx cart_on
        jeq en_r
        pha
        asl
        cmp #EP_FIRST*2
        bcc en_normal
        sbc #EP_FIRST*2
        clc
        adc #EP_TEXT
        jmp en_store
en_normal
        adc #ENTRY_BANK-2
en_store
        sta en_b
        lda #^VR_MAP*16+4
        jsr en_copy
        pla
        jsr entry_pal
        jsr clip_reset
        lda #^VR_MAP
        ldx #0
        stx state               ; the title's colours
        jsr pic_bg
        jsr bcb_flush
        jsr present
en_in   jsr flip
        lda fade_p
        sec
        sbc #20
        bcs en_f
        lda #0
en_f    sta fade_p
        jsr update_fade
        lda fade_p
        bne en_in
en_r    rts
; the cartridge from bank en_b on goes to the map's VRAM, up to the 4K bank A
en_copy sta en_e
        lda #0
        sta ptr
        sta ptr2
        lda #$a0
        sta ptr+1
        lda #^VR_MAP*16
        sta en_v
en_4k   lda en_v
        jsr set_bank
        lda #>MEMW
        sta ptr2+1
        ldx en_b
        stx hwb
        sta $d500,x
        ldy #0
en_c    lda (ptr),y
        sta (ptr2),y
        iny
        bne en_c
        inc ptr+1
        inc ptr2+1
        lda ptr2+1
        cmp #$a0
        bne en_c
        inc en_v
        lda ptr+1
        cmp #$c0
        bne en_4k
        lda #$a0
        sta ptr+1
        inc en_b
        lda en_v
        cmp en_e
        bne en_4k
        rts
; the floor is ready: show the picture a moment longer, or until a button
entry_end
        ldx #25
en_wait lda cart_on
        beq en_r
        stx en_v
        jsr bcb_flush
        lda #$ff
        sta next_btn
en_w    jsr flip
        jsr read_buttons
        lda next_btn
        bmi en_n
        cmp #4
        bcs en_x
        lda #$ff
        sta next_btn
en_n    dec en_v
        bne en_w
en_x    lda #$ff
        sta next_btn
        jsr fadeout
        inc state
        rts
; the ending: A = 13 death, 14 victory.  The victory has nine pages: ep_kind has the
; number of a text page, or 128 + the number of a large picture.
ending  cmp #14
        jne en_old
        ldx cart_on
        jeq en_r
        lda #0
ep_next sta ep_page
        tax
        lda ep_kind,x
        bpl ep_txt
        jsr hi_show
        jmp ep_btn
ep_txt  clc
        adc #EP_FIRST
        jsr entry_show
ep_btn  lda #$ff
        sta next_btn
        sta in_armed            ; require release before another page
ep_wait jsr flip
        jsr read_buttons
        lda next_btn
        bmi ep_wait
        cmp #4
        bcs ep_go
        lda #$ff
        sta next_btn
        jmp ep_wait
ep_go   ldx ep_page
        lda ep_kind,x
        bpl ep_dark
        jsr hi_hide
        jmp ep_on
ep_dark jsr en_x                ; fade to black before changing the palette
ep_on   lda ep_page
        clc
        adc #1
        cmp #EP_COUNT
        bcc ep_next
        rts
ep_kind dta 128,0,129,1,2,130,3,131,4
; ---- the large pictures: 320x204 at $40000 with their display list at $4ff00 and
; overlay palette 2.  Palette 1 stays black meanwhile.
hi_show and #127
        sta hi_n
        asl
        asl
        asl
        adc #EP_BANK
        sta en_b
hi_w    lda pal_k_shown         ; the last step of the fade and the last frame are out
        cmp fade_k
        bne hi_w
        lda present_req
        bne hi_w
        lda #^VR_MAP*16+16
        jsr en_copy
        ldx #6
        jsr hi_pal
        jsr flip
        lda #$ff
        ldx #^VR_MAP
        jsr hi_xdl
        ldx #5
hi_in   jsr hi_pal
        jsr flip
        ldx hi_k
        dex
        bpl hi_in
        rts
hi_hide ldx #1
hi_out  jsr hi_pal
        jsr flip
        ldx hi_k
        inx
        cpx #7
        bne hi_out
        jsr flip
        ldx prev_bank
        lda xdl_mid,x
        ldx #0
hi_xdl  pha                     ; display list at X, A, 0
        ldy #VB_XDL0
        lda #0
        sta (vb),y
        iny
        pla
        sta (vb),y
        iny
        txa
        sta (vb),y
        rts
hi_pal  stx hi_k                ; palette 2, darker by step X
        lda title_dark,x
        sta hi_d
        lda #EP_PALS
        sta hwb
        sta $d500+EP_PALS
        lda hi_n
        asl
        adc hi_n
        adc #$aa
        sta ptr+1
        lda #0
        sta ptr
        ldy #VB_CSEL
        sta (vb),y
        iny
        lda #2
        sta (vb),y
        ldx #0
hi_c    lda #VB_CR
        sta hi_r
hi_b    ldy #0
        lda (ptr),y
        sec
        sbc hi_d
        bcs hi_1
        tya
hi_1    ldy hi_r
        sta (vb),y
        inc ptr
        bne hi_2
        inc ptr+1
hi_2    inc hi_r
        cpy #VB_CR+2
        bne hi_b
        inx
        bne hi_c
        lda #$80
        sta hwb
        sta $d580
        jmp fl_bank
hi_n    dta 0
hi_k    dta 0
hi_d    dta 0
hi_r    dta 0
en_old  jsr entry_show
        ldx #250
        jmp en_wait
; palette A (0 title, 1..12 floors, 13 death, 14 victory) -> title_pal
entry_pal
        ldx cart_on
        jeq en_r
        cmp #EP_FIRST
        bcc ep_normal
        sbc #EP_FIRST
        ldx #EP_PALS
        jmp ep_rom
ep_normal
        ldx #ENTRY_BANK+28
ep_rom stx hwb
        sta $d500,x
        asl
        adc #$a0
        sta ptr+1
        lda #0
        sta ptr
        tay
ep_1    lda (ptr),y
        sta title_pal,y
        iny
        bne ep_1
        inc ptr+1
ep_2    lda (ptr),y
        sta title_pal+256,y
        iny
        cpy #32
        bne ep_2
        lda #$80
        sta hwb
        sta $d580
        jmp fl_bank
en_b    dta 0
en_v    dta 0
en_e    dta 0
; ---------------------------------------------------------- things and monsters
; The cartridge also has a picture of every monster (p = its id) and every thing
; (p = 64 + id) and of the later characters (p = 96 to 101), 32x32 in palette entries 208..239 (tools/make_entries.py).  The
; one shown is copied to VRAM $0cc00.
PIC_BANK = ENTRY_BANK-20        ; sixteen banks of eight, then four with their colours
LAIR_ROM = PIC_BANK-1           ; the lairs of the floors 8 to 11
ITEM_PICS = 30
itp_w   = $1e80                 ; zeroed by clear_ram: window with the picture of a thing
itp_id  = itp_w+1               ; the thing just found
itp_vr  = itp_id+1              ; the picture in VRAM
; window X: the backpack shows the chosen thing below it, an alert the found one
item_box
        lda cart_on
        beq ib_r
        lda wn_yh,x
        sec
        adc wn_hh,x
        sta a2
        lda wn_haslife,x
        bne ib_new
        lda wn_x,x
        sta a0
        ldy wn_cur,x
        dey
        bmi ib_r
        lda it_on,y
        beq ib_r
        lda it_id,y
        bne ib_load
ib_r    rts
ib_new  lda wn_life,x
        bmi ib_r
        lda #4
        sta a0
        lda itp_id
ib_load cmp #ITEM_PICS+1
        bcs ib_r                ; (a thing made in the editor)
        ora #64
        jsr pic_load
        lda #24
        jmp pic_box
; picture A -> VRAM $0cc00
pic_load
        cmp itp_vr
        jeq pl_have
        sta itp_vr
        and #31
        ora #$a0
        sta ib_p3+2             ; its page of colours
        lda itp_vr
        lsr
        lsr
        lsr
        clc
        adc #PIC_BANK
        sta en_b
        lda #$0c
        jsr set_bank
        lda itp_vr
        and #7
        asl
        asl
        adc #$a0
        sta ptr+1
        lda #>(MEMW+$c00)
        sta ptr2+1
        ldy #0
        sty ptr
        sty ptr2
        ldx en_b
        stx hwb
        sta $d500,x
        ldx #4
ib_c    lda (ptr),y
        sta (ptr2),y
        iny
        bne ib_c
        inc ptr+1
        inc ptr2+1
        dex
        bne ib_c
        lda itp_vr
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc #PIC_BANK+16
        tax
        stx hwb
        sta $d500,x
        ldy #VB_PSEL
        lda #1
        sta (vb),y
        ldy #VB_CSEL
        lda #208
        sta (vb),y
        ldx #0
ib_p    ldy #VB_CR
ib_p3   lda $a000,x
        sta (vb),y
        inx
        iny
        cpy #VB_CR+3
        bne ib_p3
        cpx #96
        bne ib_p
        lda #$80
        sta hwb
        sta $d580
        jsr fl_bank
pl_have rts
; ---------------------------------------------------------- title
STORY_Y0 = 86                   ; the story scrolls between these rows
STORY_Y1 = 108
title_init
        lda #0
        sta story_s
        jsr entry_pal           ; (a floor's picture may have used its colours)
        lda #PG_STORY           ; it stays in the inventory text RAM
        ldx #$36
        jmp page_load

title_update
        inc title_t
        dec story_d
        bpl tu_1
        lda #6
        sta story_d
        inc story_s
        lda story_s
        cmp #STORY_Y1-STORY_Y0+7*STORY_LINES
        bcc tu_1
        lda #0
        sta story_s
tu_1
        lda next_btn
        bmi tu_r
        cmp #4
        bcs tu_go
        cmp #2                  ; left and right choose the difficulty
        bcs tu_r
        tax
        lda diff
        adc tu_step,x
        cmp #3
        bcs tu_r
        sta diff
        lda #36
        jsr sfx
        jmp tu_r
tu_go   lda #53
        jsr sfx
        jsr fadeout
        jsr swap_level
tu_r    lda #$ff
        sta next_btn
        rts

; The picture already holds the logo; the moving story, the glowing prompt and
; the author are drawn over it.
title_draw
        jsr title_bg
        lda #STORY_Y0
        sta cy0
        lda #STORY_Y1
        sta cy1
        sec
        sbc story_s
        sta story_y
        lda #0
        sta story_k
        sta txt_c2
td_l    lda story_y
        cmp #STORY_Y1
        bcs td_d
        cmp #STORY_Y0-6
        bcc td_n
        sta by
        ldx #7                  ; lines at the edges are dimmer
        cmp #STORY_Y0+1
        bcc td_c
        cmp #STORY_Y1-7
        bcc td_c1
td_c    ldx #13
td_c1   stx txt_c1
        lda story_k
        jsr page_line
        lda #16
        sta bx
        lda #0
        sta bx+1
        sta by+1
        jsr text_draw
td_n    lda story_y
        clc
        adc #7
        sta story_y
        inc story_k
        lda story_k
        cmp #STORY_LINES
        bcc td_l
td_d    jsr clip_reset
        lda title_t
        lsr
        lsr
        lsr
        lsr
        and #3
        tax
        lda prompt_c,x
        sta txt_c1
        lda #1
        sta txt_c2
        ldx diff
        lda df_text_lo,x
        sta sp
        lda df_text_hi,x
        sta sp+1
        lda df_text_x,x
        ldx #112
        jsr pr_at
        lda #9
        sta txt_c1
        mwa #s_credit1 sp
        lda #CREDIT_X
        ldx #121
        jmp pr_at
prompt_c dta 7,10,9,10
tu_step dta $ff,1               ; (C=0)
diff    dta 1                   ; 0 easy, 1 medium, 2 hard: kept until the power goes off
story_s dta 0                   ; rows scrolled
story_d dta 0                   ; ticks to the next row
story_y dta 0
story_k dta 0

