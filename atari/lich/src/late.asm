; Game code loaded last, over the loading routines of src/stage.asm.
        icl 'lair.asm'
; ---------------------------------------------------------- title
STORY_Y0 = 86                   ; the story scrolls between these rows
STORY_Y1 = 108
title_init
        lda #0
        sta story_s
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

