; Loading routines.  They sit at the end of the main segment and are needed only
; while the program loads: src/late.asm then takes their place.
; ---------------------------------------------------------- staging
basic_off
        lda PORTB
        ora #2
        sta PORTB
        lda #0
        sta SDMCTL
        rts

; Expand the 4-bit sprite sheet at $a000 into four 8-bit copies, one per
; palette (raw, lit, dark, flash) at VRAM $10000, $14000, $18000, $1c000.
stage_gfx
        jsr basic_off
        jsr detect_vbxe
        bcc stg_done
        jsr memac_on
        lda #0
        sta stg_v
stg_var mwa #$a000 ptr
        lda stg_v
        asl
        asl
        adc #$10
        sta up_bank
        lda stg_v
        asl
        asl
        asl
        asl
        sta stg_map
        jsr unpack4
        inc stg_v
        lda stg_v
        cmp #4
        bne stg_var
        jsr memac_off
stg_done rts
stg_v   dta 0
stg_map dta 0
up_bank dta 0
up_end  dta $c0

; second sprite page (4K at $a000): raw, dark and flash copies at VRAM
; $38000, $3a000, $3c000 (the lit palette only matters for map tiles)
stage_gfx2
        jsr detect_vbxe
        bcc sg2_d
        jsr memac_on
        lda #$b0
        sta up_end
        ldx #0
sg2_l   stx stg_v
        mwa #$a000 ptr
        lda sg2_bank,x
        sta up_bank
        lda sg2_map,x
        sta stg_map
        jsr unpack4
        ldx stg_v
        inx
        cpx #3
        bne sg2_l
        lda #$c0
        sta up_end
        jsr memac_off
sg2_d   rts
sg2_bank dta $38,$3a,$3c
sg2_map  dta $00,$20,$30

; sound effects to the RAM under the OS ROM ($c900, $fd00): the ROM is
; switched off for the copy
stage_sfx
        sei
        lda NMIEN
        pha
        lda #0
        sta NMIEN
        lda PORTB
        pha
        and #$fe
        sta PORTB
        ldx #0
ss_1    lda $a000,x
        sta $c900,x
        lda $a100,x
        sta $ca00,x
        lda $a200,x
        sta $cb00,x
        lda $a300,x
        sta $cc00,x
        lda $a400,x
        sta $cd00,x
        lda $a500,x
        sta $ce00,x
        lda $a600,x
        sta $cf00,x
        lda $a000+SFX_LEN1,x
        sta $fd00,x
        lda $a100+SFX_LEN1,x
        sta $fe00,x
        inx
        bne ss_1
        ldx #$f7            ; $ff00..$fff7 (below the vectors)
ss_2    lda $a200+SFX_LEN1,x
        sta $ff00,x
        dex
        cpx #$ff
        bne ss_2
        pla
        sta PORTB
        pla
        sta NMIEN
        cli
        rts

; hand-made floors (8K) to VRAM $3e000
stage_floors
        jsr detect_vbxe
        bcc sf_d
        jsr memac_on
        mwa #$a000 ptr
        lda #$3e
        ldx #32
        jsr upload_pages
        jsr memac_off
sf_d    rts

; unpack 8K packed bytes from (ptr) to VRAM bank up_bank:$000 through
; the colour map sheet_maps+stg_map
unpack4
        lda up_bank
        jsr set_bank
        mwa #MEMW ptr2
        ldx #0              ; 8K = 32 pages
up_loop ldy #0
        lda (ptr),y
        pha
        and #15
        ora stg_map
        tay
        lda sheet_maps,y
        ldy #0
        sta (ptr2),y
        pla
        lsr
        lsr
        lsr
        lsr
        ora stg_map
        tay
        lda sheet_maps,y
        ldy #1
        sta (ptr2),y
        inw ptr
        lda ptr2
        clc
        adc #2
        sta ptr2
        bcc up_l1
        inc ptr2+1
        lda ptr2+1
        cmp #$a0
        bne up_l1
        lda #$90
        sta ptr2+1
        inc up_bank
        lda up_bank
        jsr set_bank
up_l1   lda ptr+1
        cmp up_end
        bne up_loop
        rts

; copy font masks, XDLs and lair colours (8K) to VRAM $0c000
stage_misc
        jsr detect_vbxe
        bcc sx_done
        jsr memac_on
        mwa #$a000 ptr
        lda #$0c
        ldx #32
        jsr upload_pages
        jsr memac_off
sx_done rts

; copy X pages from (ptr) to VRAM bank A, offset 0
upload_pages
        sta up_bank
        jsr set_bank
        mwa #MEMW ptr2
upg_pg  ldy #0
upg_b   lda (ptr),y
        sta (ptr2),y
        iny
        bne upg_b
        inc ptr+1
        inc ptr2+1
        lda ptr2+1
        cmp #$a0
        bne upg_nx
        lda #$90
        sta ptr2+1
        inc up_bank
        lda up_bank
        jsr set_bank
upg_nx  dex
        bne upg_pg
        rts

stage_intro
        jsr detect_vbxe
        bcc si_done
        jsr memac_on
        mwa #$a000 ptr
        lda #$34
        ldx #32
        jsr upload_pages
        jsr memac_off
si_done rts
stage_pages
        jsr detect_vbxe
        bcc si_done
        jsr memac_on
        mwa #$a000 ptr
        lda #$36
        ldx #24
        jsr upload_pages
        jmp memac_off
; decorations and props of five lairs: 1K each to $10c00 and $1cc00
stage_lair2
        jsr detect_vbxe
        bcc si_done
        jsr memac_on
        mwa #$a000 ptr
        lda #$10
        jsr sl2_1k
        lda #$1c
        jsr sl2_1k
        jmp memac_off
sl2_1k  jsr set_bank
        mwa #MEMW+$c00 ptr2
        ldx #4
        ldy #0
sl2_l   lda (ptr),y
        sta (ptr2),y
        iny
        bne sl2_l
        inc ptr+1
        inc ptr2+1
        dex
        bne sl2_l
        rts
stage_title1
        lda #$08
        bne stage_title
stage_title2
        lda #$0a
stage_title
        sta up_bank
        jsr detect_vbxe
        bcc si_done
        jsr memac_on
        mwa #$a000 ptr
        lda up_bank
        ldx #32
        jsr upload_pages
        jmp memac_off
stage_events
        lda #$2c
        bne stage_title
stage_people                    ; code of the characters, then the first verses
        jsr detect_vbxe
        jcc si_done
        jsr memac_on
        mwa #$a000 ptr
        lda #$29
        ldx #16
        jsr upload_pages
        lda #$24                ; (its first half is the text cache)
        ldx #16
        jsr upload_pages
        jmp memac_off
stage_visitors                  ; verses, then the visitors
        lda #$2a
        bne stage_title
stage_faces
        lda #$2e
        bne stage_title
        icl '../gen/sheetmaps.asm'
