; Game code loaded last, over the loading routines of src/stage.asm.
        icl 'lair.asm'
; ---------------------------------------------------------- entry pictures
; Only the cartridge has them: cartridge/make_cart.py sets cart_on.  While the
; screen is black the picture of the floor goes to the map's VRAM and into the
; back buffer, with its colours in place of the title's.  The floor is made
; while it is shown.  $a000-$bfff is the cartridge then: nothing may use entities.
; Pictures 9 and 10 are the endings: death and victory.
ENTRY_BANK = 100                ; two banks per picture, then the palettes
cart_on dta 0
entry_show                      ; A = picture
        ldx cart_on
        jeq en_r
        pha
        asl
        adc #ENTRY_BANK-2
        sta en_b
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
        cmp #^VR_MAP*16+4
        bne en_4k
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
; the ending: A = 9 death, 10 victory
ending  jsr entry_show
        ldx #250
        bne en_wait
; palette A (0 title, 1..8 floors, 9 death, 10 victory) -> title_pal
entry_pal
        ldx cart_on
        beq en_r
        asl
        adc #$a0
        sta ptr+1
        lda #0
        sta ptr
        tay
        sta $d500+ENTRY_BANK+20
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
        sta $d580
        jmp fl_bank
en_b    dta 0
en_v    dta 0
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
        bcc tu_r
        lda #53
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
        mwa #s_embark sp
        lda #EMBARK_X
        ldx #112
        jsr pr_at
        lda #9
        sta txt_c1
        mwa #s_credit1 sp
        lda #CREDIT_X
        ldx #121
        jmp pr_at
prompt_c dta 7,10,9,10
story_s dta 0                   ; rows scrolled
story_d dta 0                   ; ticks to the next row
story_y dta 0
story_k dta 0

