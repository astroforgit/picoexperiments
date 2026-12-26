; Dusiolek on an AtariMax MaxFlash 8 Mbit cartridge (128 banks of 8K at
; $a000, selected by an access to $d500+bank, switched off by $d580).
; Banks 0 and 127 hold this code, so either power-up bank works.
;
; The resident loader at $0500 copies the slideshow into VBXE memory and
; starts it; the slideshow jumps to $0503, which loads the game the same
; way.  Neither program is changed by the cartridge at run time.
vb      = $80
run_p   = $82               ; run tables
cnt     = $84
src_b   = $85
dst_b   = $86
half    = $87
page_s  = $88
page_d  = $8a

        opt h-
        org $a000
cart_init rts                ; $a000: init vector, $a001: run vector
boot    ldx #0              ; the OS has opened E: and started the cartridge
bt_1    lda resident_l,x
        sta $0500,x
        lda resident_l+$100,x
        sta $0600,x
        lda resident_l+$200,x
        sta $0700,x
        inx
        bne bt_1
        jmp $0500

resident_l
        org r:$0500
        jmp load_intro
        jmp load_game

load_intro
        lda #0
        sta vb
        lda #$d6
        sta vb+1
        ldy #$40
        lda (vb),y
        cmp #$10
        beq li_ok
        inc vb+1
        lda (vb),y
        cmp #$10
        beq li_ok
        ldx #0              ; no VBXE: say so with the OS still running
        lda #9
        sta $0342,x
        mwa #nv_text $0344,x
        mwa #nv_len $0348,x
        jsr $e456
        jmp *
li_ok   jsr quiet
        ldx #intro_runs-runs
        jsr vram_runs
        ldx #intro_pages-runs
        jsr page_runs
        jmp go

load_game
        jsr quiet
        ldx #game_runs-runs
        jsr vram_runs
        ldx #game_pages-runs
        jsr page_runs
        sta $d580
        ldx #0              ; the pages that belong under the cartridge
lg_1    lda $0800,x
        sta $bd00,x
        lda $0900,x
        sta $be00,x
        lda $0a00,x
        sta $bf00,x
        inx
        bne lg_1
go      sta $d580
        lda $d013           ; (the OS compares this in its VBI)
        sta $03fa
        jmp $2000

; interrupts and displays off, RAM under the OS ROM on, VBXE window at $9000
quiet   sei
        cld
        pla
        tax
        pla
        tay
        txa
        ldx #$ff
        txs
        tax
        tya
        pha
        txa
        pha
        lda #0
        sta $d40e
        sta $d20e
        sta $d400
        sta $022f
        ldx #7              ; POKEY silent
qu_1    sta $d200,x
        dex
        bpl qu_1
        ldy #$40
        sta (vb),y
        ldy #$5e
        lda #$98
        sta (vb),y
        lda $d301
        and #$fe
        ora #$82
        sta $d301
        rts

; runs of 4K blocks: first cartridge half-bank, first VRAM bank | $80, count
vram_runs
vr_l    lda runs,x
        sta src_b
        lda runs+1,x
        sta dst_b
        lda runs+2,x
        jeq vr_r
        sta cnt
        inx
        inx
        inx
        stx run_p
vr_4k   lda src_b
        lsr
        tax
        sta $d500,x
        lda #$a0
        bcc vr_lo
        lda #$b0
vr_lo   sta page_s
        lda dst_b
        ldy #$5f
        sta (vb),y
        lda page_s
        ldx #0
vr_pt   sta vr_c+2,x        ; 16 unrolled page copies: patch the sources
        clc
        adc #1
        inx
        inx
        inx
        inx
        inx
        inx
        cpx #96
        bne vr_pt
        ldx #0
vr_c
        .rept 16
        lda $a000+#*256,x
        sta $9000+#*256,x
        .endr
        inx
        bne vr_c
        inc src_b
        inc dst_b
        dec cnt
        jne vr_4k
        ldx run_p
        jmp vr_l
vr_r    lda #0              ; close the window: $9000 is RAM again
        ldy #$5f
        sta (vb),y
        rts

; runs of pages: cartridge bank, source page, RAM page, count
page_runs
        lda #0
        sta page_s
        sta page_d
pr_l    lda runs+3,x
        beq pr_r
        sta cnt
        ldy runs,x
        sta $d500,y
        lda runs+1,x
        sta page_s+1
        lda runs+2,x
        sta page_d+1
        ldy #0
pr_1    lda (page_s),y
        sta (page_d),y
        iny
        bne pr_1
        inc page_s+1
        inc page_d+1
        dec cnt
        bne pr_1
        inx
        inx
        inx
        inx
        jmp pr_l
pr_r    rts

nv_text dta c'DUSIOLEK requires Atari XL/XE + VBXE',$9b
nv_len  = *-nv_text
runs
        icl 'gen/layout.asm'
        .if * > $0800
        .error "resident loader too long"
        .endif
