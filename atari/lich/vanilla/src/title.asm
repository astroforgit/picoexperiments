; ------------------------------------------------------------------
; Bank V: letters, the title, the pictures between the floors, the endings.
; ------------------------------------------------------------------
video_init
        ; the letters of the machine are in SETF already (cart.asm); ours follow
        mwa #glyph_dat ip
vi_g    ldy #0
        lda (ip),y
        bmi vi_gd
        jsr vi_adr              ; dp = the new letter
        iny
        lda (ip),y
        bmi vi_gw               ; no model: all eight bytes are here
        pha
        lda dp
        sta op
        lda dp+1
        sta op+1
        pla
        jsr vi_adr
        ldx #8
vi_g1   ldy #0
        lda (dp),y
        ldy #2
        ora (ip),y
        ldy #0
        sta (op),y
        jsr vi_inc
        dex
        bne vi_g1
        beq vi_gn
vi_gw   ldx #8
vi_g2   ldy #2
        lda (ip),y
        ldy #0
        sta (dp),y
        jsr vi_inc
        dex
        bne vi_g2
vi_gn   lda ip
        clc
        adc #2
        sta ip
        bcc vi_g
        inc ip+1
        bcs vi_g
vi_gd   ; the players
        ldx #0
        txa
vin_p    sta PMG+$300,x
        sta PM0,x
        sta PM1,x
        sta PM2,x
        sta PM3,x
        inx
        bne vin_p
        lda #>PMG
        sta PMBASE
        lda #$21
        sta PRIOR
        lda #2
        sta CHACTL
        ldx #3
        lda #0
vi_s    sta SIZEP0,x
        dex
        bpl vi_s
        ldx #NCS*4-1
vin_c    lda colours0,x
        sta colours,x
        dex
        bpl vin_c
        lda #6
        sta fade_k
        jsr shade_all
        ; the ornaments: characters 64.. of the picture's set
        ldx #ORN_N*8-1
vi_o    lda orn_dat,x
        sta SETP+64*8,x
        dex
        bpl vi_o
        ldx #39
vi_o1   txa
        and #3
        ora #64
        sta ORNSCR,x
        dex
        bpl vi_o1
        ldx #0                  ; the sides of a picture
vi_o2   txa
        and #1
        ora #68
        sta PICSCR,x
        sta PICSCR+8*40-256,x
        inx
        bne vi_o2
        rts
vi_inc  inc ip
        bne vi_i1
        inc ip+1
vi_i1   inc dp
        inc op
        rts
; dp = letter A
vi_adr  sta dp
        lda #0
        asl dp
        asl dp
        rol
        asl dp
        rol
        ora #>SETF
        sta dp+1
        rts
;             PF0 PF1 PF2 PF3
colours0 dta $92,$0c,$96,$36    ; the lair (lair_colours)
        dta $00,$0e,$00,$00     ; messages
        dta $00,$0a,$02,$00     ; the status line
        dta $00,$0c,$10,$00     ; a window
        dta $00,$00,$00,$00     ; its picture
        dta $24,$1a,$54,$28     ; its ornaments

lair_colours
        lda pl_depth
        asl
        asl
        tax
        ldy #0
lc_1    lda lair_pal-4,x
        sta colours,y
        inx
        iny
        cpy #4
        bne lc_1
        rts

; ---------------------------------------------------------- black, with a line of text
entry_dark
        lda #$ff
        sta pic_now
        ldx #0
        txa
ed_1    sta PTXT,x
        inx
        bne ed_1
        jsr sb_clear
        mwa #s_floor sp
        jsr sb_str
        lda pl_depth
        jsr sb_num
        jsr sb_end
        lda #40
        sec
        sbc sb_n
        lsr
        tay
        ldx #0
ed_2    lda strbuf,x
        cmp #$ff
        beq ed_3
        sta PTXT,y
        iny
        inx
        bne ed_2
ed_3    ldx #dark_n-1
ed_4    lda dark_dl,x
        sta PDL,x
        dex
        bpl ed_4
        lda #$22
        jsr pic_on_air
        lda #0
        sta COLPF2
        lda #$0a
        sta COLPF1
        lda #>SETF
        sta CHBASE
        rts
dark_dl :14 dta $70
        dta $42,a(PTXT),$41,a(PDL)
dark_n  = *-dark_dl
; PDL is the display list from the next frame on, DMACTL = A
pic_on_air
        sta vdma
        mwa #PDL vdl
        lda #1
        sta vmode
        lda #0                  ; (a drawing that waited is not shown any more)
        sta commit_req
        lda rtclok
poa_1   cmp rtclok
        beq poa_1
        rts

; picture A (0 title, 1.. floors, then death, victory and the epilogue): its display list of
; X lines, and its colours, black
pic_open
        sta po_n
        stx pk_n
        clc
        adc #BANK_FULL
        sta pk_bank
        lda #0                  ; (the screen is off while the list is made)
        sta vdma
        lda #1
        sta vmode
        lda #0                  ; (a drawing that waited is not shown any more)
        sta commit_req
        lda rtclok
po_0    cmp rtclok
        beq po_0
        lda #6
        sta fade_k
        sta faded
        ldx #0
        stx pk_t
        txa
po_b    sta PT0,x
        sta PT1,x
        sta PT2,x
        inx
        bne po_b
        lda #$70
po_1    sta PDL,x
        inx
        cpx #3
        bne po_1
        lda #$4e
        sta PDL,x
        lda #0
        sta PDL+1,x
        lda #$a0
        sta PDL+2,x
        ldy #101
        jsr po_lines
        lda pk_n
        sec
        sbc #103
        tay
        lda #$4e
        sta PDL,x
        lda #0
        sta PDL+1,x
        lda #$b0
        sta PDL+2,x
        ; fall into po_lines: Y more lines
po_lines
        inx
        inx
        inx
po_2    lda #$0e
        sta PDL,x
        inx
        dey
        bne po_2
        rts
po_n    dta 0
po_end  lda #$41
        sta PDL,x
        lda #<PDL
        sta PDL+1,x
        lda #>PDL
        sta PDL+2,x
        lda #$22
        jmp pic_on_air

; ---------------------------------------------------------- a picture, until a button or the time is up
; picture of floor A (13 death, 14 victory; the epilogue has more)
entry_show
        ldx #75                 ; ticks of 1/30 s
es_time stx es_t
        ldx #192
        jsr pic_open
        jsr po_end
        lda #0
        sta ticks
        lda #$ff
        sta next_btn
        sta in_armed
        lda #6                  ; from black
        sta es_k
es_in   lda es_k
        sta fade_k
        lda po_n
        jsr es_shade
        dec es_k
        bpl es_in
        lda #$ff
        sta next_btn
es_2    jsr pic_wait
        lda next_btn
        cmp #4
        bcc es_3
        cmp #7
        bcc es_out
es_3    lda #$ff
        sta next_btn
        lda es_t                ; 0: only a button
        beq es_2
        dec es_t
        bne es_2
es_out  lda #$ff
        sta next_btn
es_o1   inc es_k                ; (it is -1)
        lda es_k
        sta fade_k
        lda po_n
        jsr es_shade
        lda es_k
        cmp #6
        bne es_o1
        jsr pic_bank_off
        lda #200
        sta fade_p
es_r    rts
es_shade
        jsr pic_shade
        jsr pic_frame
        jsr pic_frame
        jmp pic_wait
es_t    dta 0
es_k    dta 0
; frames of the picture until the next tick
pic_wait
        jsr pic_frame
        lda ticks
        beq pic_wait
        lda #0
        sta ticks
        jmp read_buttons

; the ending: A = P_LAST_FLOOR + 1 death, + 2 victory
ending  cmp #P_LAST_FLOOR+2
        beq en_win
        ldx #0
        jsr es_time
        jmp en_end
en_win  ldx #0
en_1    stx en_p
        lda en_kind,x
        bpl en_txt
        and #$7f
        clc
        adc #P_LAST_FLOOR+2
        ldx #0
        jsr es_time
        jmp en_n
en_txt  jsr en_page
en_n    ldx en_p
        inx
        cpx #en_cnt
        bne en_1
en_end  rts
en_kind dta 128,0,129,1,2,130,3,131,4
en_cnt  = *-en_kind
en_p    dta 0
en_k    dta 0

; text page A of the epilogue: 12 rows of 40
en_page tax
        lda en_lo,x
        sta ip
        lda en_hi,x
        sta ip+1
        mwa #PTXT dp
        ldx #2
        ldy #0
en_2    lda (ip),y
        sta (dp),y
        iny
        bne en_2
        inc ip+1
        inc dp+1
        dex
        bne en_2
        ldx #en_dl_n-1
en_3    lda en_dl,x
        sta PDL,x
        dex
        bpl en_3
        lda #0
        sta ticks
        sta COLPF1
        sta COLPF2
        lda #>SETF
        sta CHBASE
        lda #$22
        jsr pic_on_air
        ldx #0
en_4    stx COLPF1              ; from black
        jsr en_wait
        inx
        cpx #$0f
        bne en_4
        lda #$ff
        sta in_armed
en_5    lda #$ff
        sta next_btn
        jsr en_wait
        jsr read_buttons
        lda next_btn
        bmi en_5
        cmp #4
        bcc en_5
        ldx #$0e
en_6    stx COLPF1
        jsr en_wait
        dex
        bpl en_6
        lda #$ff
        sta next_btn
        rts
en_wait lda ticks
        beq en_wait
        dec ticks
        rts
en_dl   :5 dta $70
        dta $42,a(PTXT)
        :11 dta $20,2
        dta $41,a(PDL)
en_dl_n = *-en_dl

; ---------------------------------------------------------- the title
T_LINES = 136                   ; lines of the picture
T_STORY = 3+3+101+3+T_LINES-103+2       ; the story's address in the display list
        .if 80+[STORY_LINES+8]*40 > 1024
        .error "the story is too long"
        .endif
title_init
        lda #0
        sta story_s
        sta story_d
        lda #200
        sta fade_p
        lda #PG_STORY           ; it stays in the backpack's text memory
        ldx #$36
        jsr page_load
        lda #0
        ldx #T_LINES
        jsr pic_open
        ldy #0
ti_1    lda title_dl,y
        sta PDL,x
        inx
        iny
        cpy #title_dn
        bne ti_1
        ldx #0
        txa
ti_2    sta PTXT,x
        sta PTXT+256,x
        sta PTXT+512,x
        sta PTXT+768,x
        inx
        bne ti_2
        jsr story_make
        ldx #39
ti_3    lda s_author40,x
        sta PTXT+40,x
        dex
        bpl ti_3
        jsr ti_diff
        lda #>SETF
        sta CHBASE
        lda #$22
        jmp pic_on_air
title_dl dta $30
        dta $62,a(PTXT+80),$22,$22,$02  ; the story, 25 lines
        dta $20
        dta $42,a(PTXT)             ; the difficulty
        dta $30
        dta $42,a(PTXT+40)             ; the author
        dta $41,a(PDL)
title_dn = *-title_dl

ti_diff ldx diff                ; its row, centred
        lda df_text_lo,x
        sta sp
        lda df_text_hi,x
        sta sp+1
        ldx #39
        lda #0
td_1    sta PTXT,x
        dex
        bpl td_1
        ldy #$ff
td_2    iny
        lda (sp),y
        cmp #$ff
        bne td_2
        sty zt
        lda #40
        sec
        sbc zt
        lsr
        tax
        ldy #0
td_3    lda (sp),y
        cmp #$ff
        beq td_4
        sta PTXT,x
        inx
        iny
        bne td_3
td_4    rts

title_update
        inc title_t
        dec story_d
        bpl tu_1
        lda #4
        sta story_d
        inc story_s
        lda story_s
        cmp #[STORY_LINES+4]*8
        bcc tu_1
        lda #0
        sta story_s
tu_1    lda next_btn
        bmi tup_r
        cmp #4
        bcs tup_go
        cmp #2                  ; left and right choose the difficulty
        bcs tup_r
        tax
        lda diff
        clc
        adc tu_step,x
        cmp #3
        bcs tup_r
        sta diff
        jsr ti_diff
        lda #36
        jsr sfx
        jmp tup_r
tup_go   lda #53
        jsr sfx
tu_out  lda fade_p              ; to black
        clc
        adc #20
        cmp #200
        bcc tu_o1
        lda #200
tu_o1   sta fade_p
        jsr update_fade
        jsr title_draw
        lda ticks
        beq *+5
        dec ticks
        lda fade_k
        cmp #6
        bne tu_out
        jsr pic_bank_off
        jsr swap_level
tup_r    lda #$ff
        sta next_btn
        rts
tu_step dta $ff,1

; one frame: the picture by the processor, then the colours of the text below it
title_draw
        lda change_state
        jne td_r
        jsr update_fade
        lda fade_k
        cmp faded
        beq td_d1
        lda #0
        jsr pic_shade
td_d1   lda story_s             ; the row at the top
        and #$f8
        sta zt
        lda #0
        sta zt+1
        lda zt                  ; * 5
        asl
        rol zt+1
        asl
        rol zt+1
        adc zt
        bcc td_d3
        inc zt+1
        clc
td_d3   adc #<(PTXT+80)
        sta PDL+T_STORY
        lda zt+1
        adc #>(PTXT+80)
        sta PDL+T_STORY+1
td_d2   lda story_s
        and #7
        sta VSCROL
        lda fade_k
        asl
        sta zt
        lda title_t
        lsr
        lsr
        lsr
        and #7
        tax
        lda prompt_c,x
        jsr darker
        sta tc_prompt
        lda #$0a
        jsr darker
        sta tc_story
        lda #$26
        jsr darker
        sta tc_auth
td_go   jsr pic_frame
        lda #0                  ; (black above the text)
        sta WSYNC
        sta COLPF2
        sta COLPF1
        ldy #4
        jsr td_line
        lda tc_story
        sta COLPF1
        ldy #26
        jsr td_line
        lda tc_prompt
        sta COLPF1
        ldy #11
        jsr td_line
        lda tc_auth
        sta COLPF1
        lda ticks               ; the picture needs the processor in every frame
        beq td_go
td_r    rts
td_line sta WSYNC
        dey
        bne td_line
        rts
prompt_c dta $1e,$1e,$1c,$1a,$18,$1a,$1c,$1e
tc_prompt dta 0
tc_story dta 0
tc_auth dta 0
story_c dta 0
story_s dta 0                   ; lines scrolled
story_d dta 0                   ; ticks to the next line
diff    dta 1                   ; 0 easy, 1 medium, 2 hard: kept until the power goes off
; the whole story, centred, with four empty rows before and after
story_make
        lda #0
        sta story_c
        mwa #PTXT+80+160 dp
sr_l    lda story_c
        jsr page_line
        ldy #$ff
sr_w    iny
        lda (sp),y
        cmp #$ff
        bne sr_w
        sty zt
        lda #40
        sec
        sbc zt
        lsr
        clc
        adc dp
        sta op
        lda dp+1
        adc #0
        sta op+1
        ldy #0
sr_p    lda (sp),y
        cmp #$ff
        beq sr_n
        sta (op),y
        iny
        bne sr_p
sr_n    lda dp
        clc
        adc #40
        sta dp
        bcc sr_1
        inc dp+1
sr_1    inc story_c
        lda story_c
        cmp #STORY_LINES
        bne sr_l
        rts
        icl 'gen/titledata.asm'
