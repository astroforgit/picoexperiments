; Level loading: RAM copies of the collision and front maps, row tables,
; palette, and the cache.

mapa0   dta 0                   ; VRAM address of the cell map
mapa1   dta 0
mapa2   dta 0
reca0   dta 0                   ; VRAM address of the recipes
reca1   dta 0
reca2   dta 0
nfront  dta 0

; constant tables (once)
init_tables
        ldx #0
        lda #0
        sta t0
        sta t1
        ldy #0
init_tables_c
        lda t0
        sta CMODLO,x
        lda t1
        sta CMODHI,x
        iny
        cpy #11
        bne init_tables_n
        ldy #0
        lda #0
        sta t0
        sta t1
        jmp init_tables_s
init_tables_n
        clc
        lda t0
        adc #32
        sta t0
        bcc init_tables_s
        inc t1
init_tables_s
        inx
        bpl init_tables_c
        rts

; load level lvn
level_load
        ldx lvn
        lda lv_w,x
        sta lvw
        lda lv_h,x
        sta lvh
        lda lv_map0,x
        sta mapa0
        lda lv_map1,x
        sta mapa1
        lda lv_map2,x
        sta mapa2
        lda lv_rec0,x
        sta reca0
        lda lv_rec1,x
        sta reca1
        lda lv_rec2,x
        sta reca2
        lda lv_nf,x
        sta nfront
        ; rows: cy*W
        lda #0
        sta t0
        sta t1
        tay
level_load_rows
        lda t0
        sta ROWLO,y
        lda t1
        sta ROWHI,y
        clc
        lda t0
        adc lvw
        sta t0
        bcc level_load_r1
        inc t1
level_load_r1
        iny
        cpy #64
        bne level_load_rows
        ; t2/t3 = W*H
        ldy lvh
        lda ROWLO,y
        sta t2
        lda ROWHI,y
        sta t3
        ; tag map
        ldx lvn
        lda lv_tag0,x
        sta va0
        lda lv_tag1,x
        sta va1
        lda lv_tag2,x
        sta va2
        lda #<TAGMAP
        sta p1
        lda #>TAGMAP
        sta p1+1
        jsr level_copy
        ; front map
        ldx lvn
        lda lv_frm0,x
        sta va0
        lda lv_frm1,x
        sta va1
        lda lv_frm2,x
        sta va2
        lda #<FRONTMAP
        sta p1
        lda #>FRONTMAP
        sta p1+1
        jsr level_copy
        ; front image ids
        ldx lvn
        lda lv_fid0,x
        sta va0
        lda lv_fid1,x
        sta va1
        lda lv_fid2,x
        sta va2
        jsr vseek
        ldx #1
level_load_f
        cpx nfront
        beq level_load_f1
        bcs level_load_f2
level_load_f1
        jsr vget
        sta FRONT_LO,x
        jsr vget
        sta FRONT_HI,x
        inx
        bne level_load_f
level_load_f2
        ; palette
        ldx lvn
        ldy lv_pal,x
        lda pal_lo,y
        sta va0
        lda pal_mi,y
        sta va1
        lda pal_hi,y
        sta va2
        jmp load_pal

; copy t2/t3 bytes from VRAM va to RAM p1
level_copy
        jsr vseek
        lda t2
        sta t4
        lda t3
        sta t5
level_copy_l
        lda t4
        ora t5
        beq level_copy_x
        ldy #0
        jsr vget
        sta (p1),y
        inc p1
        bne level_copy_1
        inc p1+1
level_copy_1
        lda t4
        bne level_copy_2
        dec t5
level_copy_2
        dec t4
        jmp level_copy_l
level_copy_x     rts
