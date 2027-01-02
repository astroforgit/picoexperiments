; ------------------------------------------------------------------
; NES PPU and mapper services called by the translated banks.
; The nametables live in RAM shadows; changed tiles are marked dirty for
; both screens and redrawn by the renderer.
; Every service preserves the registers the original code preserved.
; ------------------------------------------------------------------

; ---- $2007 writes: value in A, X or Y; A/X/Y/P preserved
ppu_w_a php
        sta pw_val
        sta pw_a
        jmp pw_core
ppu_w_x php
        sta pw_a
        stx pw_val
        jmp pw_core
ppu_w_y php
        sta pw_a
        sty pw_val
pw_core stx pw_x
        sty pw_y
        jsr ppu_store
        ldy pw_y
        lda VMADDL
        clc
        adc ppu_inc
        sta VMADDL
        bcc pw_1
        inc VMADDH
pw_1    ldx pw_x
        lda pw_a
        plp
        rts

; store pw_val at PPU address VMADDH:VMADDL (no increment). A/X/Y clobbered.
ppu_store
        lda VMADDH
        and #$3F
        cmp #$20
        bcc ps_rts              ; pattern tables are CHR ROM
        cmp #$3F
        beq ps_pal
        lsr
        lsr
        and #3
        tay                     ; Y = PPU nametable 0-3
        lda VMADDH
        and #3
        ora nt_page4,y
        sta ps_ld+2
        sta ps_st+2
        ldx VMADDL
ps_ld   lda $FF00,x
        cmp pw_val
        beq ps_rts              ; unchanged
        lda pw_val
ps_st   sta $FF00,x
        lda nt_phys4,y
        sta pw_phys
        lda VMADDH
        and #3
        cmp #3
        bne ps_tile
        cpx #$C0
        bcs ps_attr
ps_tile asl                     ; DIRTY index: phys*128 + (hi&3)*32 + lo/8
        asl
        asl
        asl
        asl
        sta pw_t
        txa
        lsr
        lsr
        lsr
        ora pw_t
        ldy pw_phys
        ora phys_row128,y
        tay
        txa
        and #7
        tax
        lda bitmask,x
        ora DIRTY0,y
        sta DIRTY0,y
        lda bitmask,x
        ora DIRTY1,y
        sta DIRTY1,y
        tya                     ; ROWDIRTY index: phys*32 + row
        and #$7F
        lsr
        lsr
        ldy pw_phys
        ora phys_row32,y
        tay
        lda #3
        sta ROWD0,y
        sta ROWD1,y
        sta any_dirty
ps_rts  rts

ps_pal  lda VMADDL
        and #$1F
        tax
        and #3
        bne ps_p1
        txa
        and #$0F
        tax
ps_p1   lda pw_val
        and #$3F
        cmp PALSH,x
        beq ps_rts
        sta PALSH,x
        lda #1
        sta pal_dirty
        rts

ps_attr lda band_dirty          ; an attribute: only the colours change
        bmi pa_x
        lda #15                 ; look at every band again, one per picture,
        sta band_dirty          ; and at these two first
        txa
        and #$38
        lsr
        lsr
        ldy pw_phys
        beq *+4
        ora #16
        tax
        lda #1
        sta band_new,x
        sta band_new+1,x
pa_x    rts

; ---- $2007 read (dummy reads only): A = value, flags N/Z; X/Y and C/V kept
ppu_r_a php
        stx pw_x
        lda VMADDH
        and #$3F
        cmp #$20
        bcc pr_zero
        cmp #$3F
        beq pr_pal
        lsr
        lsr
        and #3
        tax
        lda VMADDH
        and #3
        ora nt_page4,x
        sta pr_ld+2
        ldx VMADDL
pr_ld   lda $FF00,x
        jmp pr_out
pr_pal  lda VMADDL
        and #$1F
        tax
        lda PALSH,x
        jmp pr_out
pr_zero lda #0
pr_out  sta pw_val
        lda VMADDL
        clc
        adc ppu_inc
        sta VMADDL
        bcc pr_1
        inc VMADDH
pr_1    ldx pw_x
        plp
        lda pw_val
        rts

; ---- mirroring: PPU nametables 0-3 -> shadows (BANK_SWITCH_CTRL_REGS & 3)
set_mirroring
        and #3
        sta mirror
        asl
        asl
        tax
        ldy #0
sm_1    lda nt_map,x            ; 0/1
        sta nt_phys4,y
        asl
        asl
        ora #>NT_A
        sta nt_page4,y
        inx
        iny
        cpy #4
        bne sm_1
        jmp mark_all_dirty
nt_map  dta 0,0,0,0, 1,1,1,1, 0,1,0,1, 0,0,1,1
phys_row32 dta 0,32
phys_row128 dta 0,128
bitmask dta 1,2,4,8,16,32,64,128

mark_all_dirty
        ldx #0
        lda #$FF
mad_1   sta DIRTY0,x
        sta DIRTY1,x
        inx
        bne mad_1
        ldx #$7F
        lda #3
mad_3   sta ROWD0,x
        dex
        bpl mad_3
        sta any_dirty
        lda #$FF                ; all bands at once
        sta band_dirty
        rts

; ---- the services named after the SNES port's JSL targets
store_vmaddh_to_proper_range
        sta VMADDH
        rts

set_vram_increment_based_on_a_and_store
        lda $15
        and #4
        jsr set_inc
        lda PPU_CONTROL_STATE
        and #$FB
        ora inc_bit
        sta PPU_CONTROL_STATE
        rts
set_vram_increment_to_1_and_store
        lda #0
        jsr set_inc
        lda PPU_CONTROL_STATE
        and #$FB
        sta PPU_CONTROL_STATE
        rts
set_vram_increment_to_32_no_store
        lda #4
        jsr set_inc
        lda PPU_CONTROL_STATE
        ora #4
        rts
change_write_increment_based_on_carry_flag
        lda #0
        bcc cw_1
        lda #4
cw_1    jsr set_inc
        lda PPU_CONTROL_STATE
        and #$FB
        ora inc_bit
        sta PPU_CONTROL_STATE
        rts
; A = 0 or 4
set_inc sta inc_bit
        cmp #4
        lda #1
        bcc si_1
        lda #32
si_1    sta ppu_inc
        rts

restore_ppu_control_from_a
change_ppu_vblank_status
        php
        sta PPU_CONTROL_STATE
        sta nmi_on
        plp
        rts
enable_nmi_and_store
        lda PPU_CONTROL_STATE
        ora #$80
        sta PPU_CONTROL_STATE
        sta nmi_on
        rts
disable_nmi_and_store
        lda PPU_CONTROL_STATE
        and #$7F
        sta PPU_CONTROL_STATE
        sta nmi_on
        rts

disable_sprites_and_bg_and_store
        lda PPU_MASK_STATE
        and #$E7
        jmp mask_st
enable_bg_and_sprites_and_store
        lda PPU_MASK_STATE
        ora #$18
        jmp mask_st
disable_sprites_and_store
        lda PPU_MASK_STATE
        and #$EF
        jmp mask_st
enable_sprites_and_store
        lda PPU_MASK_STATE
        ora #$10
        jmp mask_st
disable_bg_and_store
        lda PPU_MASK_STATE
        and #$F7
        jmp mask_st
enable_bg_and_store
        lda PPU_MASK_STATE
        ora #$08
mask_st sta PPU_MASK_STATE
        rts

augment_input
        lda nes_buttons
        sta $F5
        lda nes_buttons2
        sta $F6
        lda #0
        sta $00
        sta $01
        tax
        rts

handle_mmc1_control_register
        pha
        txa
        pha
        tya
        pha
        lda BANK_SWITCH_CTRL_REGS
        and #3
        cmp mirror
        beq hm_1
        jsr set_mirroring
hm_1    pla
        tay
        pla
        tax
        pla
        rts


; A = CHR bank (4K) for sprites
bankswitch_obj_chr_data
        and #31
        sta obj_bank
        rts

; A = CHR bank (4K) for the background
check_for_bg_chr_bankswap
        and #31
        cmp bg_bank
        beq bb_rts
        sta bg_bank
        txa
        pha
        jsr mark_all_dirty
        pla
        tax
bb_rts  rts

; no sound chip and no sprite DMA to serve: streams and sync calls instead
convert_audio
reset_2a03_audio
effect_apu_write
music_command
oam_dma
stack_reset
check_for_initial_obj_loads
convert_nes_attributes_and_immediately_dma_them
do_critical_snes_nmi_chores
write_tile_and_attribute_rewrite
        rts

dd_update_row_attributes
        lda #0
        sta $1C
        rts

; JSL'ed in the SNES port: pull the two bytes the caller pushed
dd_one_off_update
        pla
        sta oo_ret
        pla
        sta oo_ret+1
        pla
        sta $1F
        pla
        sta $1E
        tax
        lda oo_ret+1
        pha
        lda oo_ret
        pha
        txa
        rts
oo_ret  dta a(0)

dd_update_column_attributes
        cpx #$1E
        bmi dc_1
        ldx #0
        inc $1F
dc_1    stx $1E
        dec $08
        rts

; PPU writes done by the original loops these services replaced
clear_bg_vm_jsl
        pha
        txa
        pha
        lda #0
        tax
cl_1    sta NT_A,x
        sta NT_A+$100,x
        sta NT_A+$200,x
        sta NT_A+$300,x
        sta NT_B,x
        sta NT_B+$100,x
        sta NT_B+$200,x
        sta NT_B+$300,x
        inx
        bne cl_1
        jsr mark_all_dirty
        pla
        tax
        pla
        rts

