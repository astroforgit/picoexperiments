; Paged intro: 8 VRAM pages of 512 bytes, 10 lines each (see src/fluff.asm).
; Inventory text RAM is unused while the intro modal is open.
intro_start
        lda intro_show
        beq intro_none
        lda #0
        sta intro_page
        lda #1
        sta intro_active
        lda #10
        ldx #10
        jsr win_new
        jsr intro_load
        lda #108
        jsr win_finish
        lda #0
        jmp add_modal
intro_none
        rts
intro_advance
        inc intro_page
        lda intro_page
        cmp #INTRO_PAGES
        bcs intro_done
        ldx modal_top
        stx w_i
        jsr intro_load
        sec
        rts
intro_done
        lda #0
        sta intro_active
        clc
        rts
intro_load
        lda intro_page
        ldx #$34
        jsr page_load
        ldx w_i
        lda #0
        sta wn_n,x
        jmp page_lines
intro_page dta 0
intro_show dta 1                ; the cartridge sets 0: its slideshow has told the poem
intro_active dta 0
