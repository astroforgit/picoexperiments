full_attribute_copy_from_0628
        php
        pha
        txa
        pha
        tya
        pha
        jsr save_vmadd
        lda #$23
        sta VMADDH
        lda #$C0
        sta VMADDL
        ldy #0
fa_1    lda $0628,y
        jsr store_inc1
        iny
        cpy #$40
        bne fa_1
        lda #$2B
        sta VMADDH
        lda #$C0
        sta VMADDL
fa_2    lda $0628,y
        jsr store_inc1
        iny
        cpy #$80
        bne fa_2
        jmp svc_restore

set_bottom_3_rows_of_attributes_to_55
        php
        pha
        txa
        pha
        tya
        pha
        jsr save_vmadd
        lda #$2B
        sta VMADDH
        lda #$E8
        sta VMADDL
        ldy #24
s5_1    lda #$55
        jsr store_inc1
        dey
        bne s5_1
svc_restore
        lda vm_save
        sta VMADDL
        lda vm_save+1
        sta VMADDH
        pla
        tay
        pla
        tax
        pla
        plp
        rts

save_vmadd
        lda VMADDL
        sta vm_save
        lda VMADDH
        sta vm_save+1
        rts
vm_save dta a(0)

; A = value; store at VMADD and step by one. Y kept.
store_inc1
        sta pw_val
        sty si_y
        jsr ppu_store
        ldy si_y
        inc VMADDL
        bne si1_1
        inc VMADDH
si1_1   rts
si_y    dta 0

; palette: PALETTE_ENTRY_CNT bytes from ($02) to $3F00+PALETTE_OFFSET; C=1
write_palette_data
        txa
        pha
        tya
        pha
        lda PALETTE_OFFSET
        sta wp_dst
        ldy #0
wp_1    cpy PALETTE_ENTRY_CNT
        beq wp_2
        lda ($02),y
        jsr pal_store
        inc wp_dst
        iny
        bne wp_1
wp_2    pla
        tay
        pla
        tax
        sec
        rts
wp_dst  dta 0

write_8_palette_entries_from_f1b6
        pha
        txa
        pha
        tya
        pha
        lda #$10
        sta wp_dst
        ldy #0
w8_1    lda $F1B6,y
        jsr pal_store
        inc wp_dst
        iny
        cpy #8
        bne w8_1
        pla
        tay
        pla
        tax
        pla
        rts

; A = colour, wp_dst = palette index. Y kept.
pal_store
        and #$3F
        pha
        lda wp_dst
        and #$1F
        tax
        and #3
        bne pst_1
        txa
        and #$0F
        tax
pst_1   pla
        cmp PALSH,x
        beq pst_2
        sta PALSH,x
        lda #1
        sta pal_dirty
pst_2   rts

; FCBF: the frame's scroll and PPUCTRL (originally written to $2005/$2000)
latch_scroll
        php
        pha
        lda $FD
        sta lat_x
        lda $FC
        sta lat_y
        lda PPU_CONTROL_STATE
        sta lat_ctrl
        pla
        plp
        rts

; EC79: after the sprite-0 hit the original set the HUD's nametable and scroll
hud_scroll
        lda $3B
        and #1
        beq hs_2
        lda #0
        sta hud_nt
        lda PPU_CONTROL_STATE
        and #$FC
        jmp hs_3
hs_2    lda #2
        sta hud_nt
        lda PPU_CONTROL_STATE
        and #$FC
        ora #$02
hs_3    sta PPU_CONTROL_STATE
        pha
        lda #0
        sta hud_age
        pla
        rts
