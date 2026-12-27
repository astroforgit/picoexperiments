; ------------------------------------------------------------------
; The floor left last is remembered: its map, fog, entities and mission are
; swapped with VRAM $25000-$28fff, so the stairs lead back to it as it was.
; ------------------------------------------------------------------
; go to floor X; the one left stays in memory
change_floor
        stx cf_new
        jsr floor_swap
        ldx mem_depth
        lda pl_depth
        sta mem_depth
        lda cf_new
        sta pl_depth
        lda #0
        sta go_up
        cpx cf_new
        beq mnl_back
        sta q_carry
        jsr make_new_level
        ldy diff                ; some rest on every new floor
        lda df_rest,y
        beq cf_nr
        tay
        ldx pl
        lda e_hpmax,x
cf_half lsr
        dey
        bne cf_half
        clc
        adc e_hp,x
        cmp e_hpmax,x
        bcc cf_hp
        lda e_hpmax,x
cf_hp   sta e_hp,x
        lda #1
        sta hud_dirty
cf_nr
        lda q_moth              ; the moth came along
        beq cf_r
        ldx #OV_KISS
        jmp ovl
cf_r    rts

; the remembered floor is in RAM again: draw it as far as it is known
mnl_back
        jsr level_of
        jsr load_lair
        jsr mnl_clean
        ldy #0
mb_h    sty cf_i
        ldx ent_list,y
        jsr addhash
        ldy cf_i
        iny
        cpy ent_n
        bne mb_h
        jsr index_overhangs
        jsr clear_map
        lda #31
        sta a1
mb_y    lda #127
        sta a0
mb_x    ldy a0
        ldx a1
        jsr fog_get
        cmp #2
        beq mb_n
        jsr bake_tile
mb_n    dec a0
        bpl mb_x
        dec a1
        bpl mb_y
        lda q_carry             ; the key from below
        beq mb_r
        lda v_n
        cmp #2
        bne mb_r
        sta q_key2
        lda #0
        sta q_carry
mb_r    jmp mnl_here

; swap the floor in RAM with the one in VRAM; the hero keeps everything but
; the place, which is where they stood when they left that floor
floor_swap
        jsr memo_flush
        jsr fs_hero
fs_h1   lda (ptr),y
        sta hero_buf,x
        jsr fs_next
        bne fs_h1
        ldx #3
fs_b    stx cf_i
        lda fs_bank,x
        jsr set_bank
        ldx cf_i
        lda fs_ram,x
        sta ptr+1
        lda #>MEMW
        sta ptr2+1
        lda fs_n,x
        tax
        ldy #0
        sty ptr
        sty ptr2
fs_p    jsr fs_page
        dex
        bne fs_p
        ldx cf_i
        dex
        bpl fs_b
        lda #$c0                ; bank $28 again: the last piece of the entities,
        sta fs_e+1
        lda #$28
        jsr set_bank
        lda #$bd
        sta ptr+1
        lda #>MEMW+$d
        sta ptr2+1
        ldy #0
        jsr fs_page
        mwa #FV ptr             ; and what belongs to the floor
        lda #FV_END-FV
        sta fs_e+1
        ldy #0
        jsr fs_page
        lda #0
        sta fs_e+1
        jsr fl_bank
        jsr fs_hero
fs_h2   cpx #1                  ; e_tx, e_ty and e_next stay
        beq fs_h3
        cpx #2
        beq fs_h3
        cpx #29
        beq fs_h3
        lda hero_buf,x
        sta (ptr),y
fs_h3   jsr fs_next
        bne fs_h2
        rts
fs_bank dta $25,$26,$27,$28
fs_ram  dta >TMAP,>FOG,>e_id,>e_id+$10
fs_n    dta 16,16,16,13
; swap bytes Y.. of the pages at ptr and ptr2; next pages
fs_page lda (ptr),y
        sta cf_t
        lda (ptr2),y
        sta (ptr),y
        lda cf_t
        sta (ptr2),y
        iny
fs_e    cpy #0
        bne fs_page
        inc ptr+1
        inc ptr2+1
        rts
; walk through the 33 values of the hero: ptr + pl, X = number
fs_hero mwa #e_id ptr
        ldx #0
        ldy pl
        rts
fs_next lda ptr
        clc
        adc #MAXENT
        sta ptr
        bcc fs_n1
        inc ptr+1
fs_n1   inx
        cpx #33
        rts
        .if ent_list-e_id != 33*MAXENT || e_next-e_id != 29*MAXENT
        .error "floor_swap: the entity arrays have changed"
        .endif
