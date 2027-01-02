; ------------------------------------------------------------------
; Bank I: what is known about the chosen thing of the backpack, one line.
; It tells no more than the name does: a thing not yet known stays a riddle.
; ------------------------------------------------------------------
; Y = place in the backpack -> row md_y of the window
item_info
        sty ii_s
        lda it_on,y
        beq ii_r
        jsr sb_clear
        ldy ii_s
        lda it_type,y
        cmp #2
        bne ii_1
        ldx #<s_ii_junk
        lda #>s_ii_junk
        ldy ii_s
        pha
        lda it_id,y
        cmp #ITEM_FETCH
        pla
        bcc ii_put
        ldx #<s_ii_fetch
        lda #>s_ii_fetch
        bne ii_put
ii_1    tax
        lda it_idf,y
        bne ii_2
        txa                     ; not known
        beq ii_u
        ldx #<s_ii_wpn
        lda #>s_ii_wpn
        bne ii_put
ii_u    ldx #<s_ii_food
        lda #>s_ii_food
        bne ii_put
ii_2    txa
        bne ii_w
        ; food and reading
        lda it_trait,y
        cmp #2
        bne ii_3
        ldx #<s_ii_bad
        lda #>s_ii_bad
ii_put  stx sp
        sta sp+1
        jsr sb_str
ii_out  jsr sb_end
        lda #40
        sec
        sbc sb_n
        bcs ii_o1
        lda #0
ii_o1   lsr
        pha
        lda #0
        sta md_inv
        jsr md_at
        pla
        tay
        jmp put_str
ii_r    rts
ii_3    lda it_heal,y
        beq ii_4
        pha
        mwa #s_ii_heal sp
        jmp ii_num
ii_4    lda it_hpmax,y
        pha
        mwa #s_ii_max sp
ii_num  jsr sb_str
        pla
        jsr sb_num
        jmp ii_out
        ; weapons
ii_w    mwa #s_ii_hit sp
        jsr sb_str
        ldy ii_s
        lda it_atk,y
        jsr sb_num
        ldy ii_s
        ldx it_stat,y
        lda ii_st_lo,x
        sta sp
        lda ii_st_hi,x
        sta sp+1
        jsr sb_str
        ldy ii_s
        lda it_trait,y
        cmp #2
        bne ii_w1
        ldx #<s_ii_stuck
        lda #>s_ii_stuck
        jmp ii_put
ii_w1   cpy pl_wpn
        jeq ii_out
        ldx pl_wpn              ; and the one in his paw
        jmi ii_out
        lda it_atk,x
        pha
        mwa #s_ii_now sp
        jsr sb_str
        pla
        jsr sb_num
        lda #<s_ii_end
        sta sp
        lda #>s_ii_end
        sta sp+1
        jsr sb_str
        jmp ii_out
ii_s    dta 0
        icl 'gen/iteminfotext.asm'
