; The first bank of the cartridge: it copies the program into the RAM (also under the OS) and starts it.
        icl 'gen/cart.asm'      ; PROGRAM_BANK, START
        opt h-
        org $a000
boot    sei
        cld
        ldx #0
        stx $d40e
        stx $d400
        stx $d20e
b1      lda resident_l,x
        sta $0600,x
        inx
        bne b1
        jmp $0600
resident_l
        org r:$0600
        lda #$fe                ; RAM under the OS
        sta $d301
        ldx #0
next    lda plan,x              ; bank, page, pages
        beq done
        tay
        sta $d500,y
        lda plan+1,x
        sta p1_+2
        lda #$a0
        sta p0_+2
        ldy plan+2,x
        stx keep
        ldx #0
p0_     lda $a000,x
p1_     sta $2000,x
        inx
        bne p0_
        inc p0_+2
        inc p1_+2
        dey
        bne p0_
keep = *+1
        ldx #0
        inx
        inx
        inx
        bne next
done    bit $d501
        jmp START
plan    dta PROGRAM_BANK,$20,32, PROGRAM_BANK+1,$c0,16, PROGRAM_BANK+2,$d8,32, PROGRAM_BANK+3,$f8,8, PROGRAM_BANK+4,$40,GAP_PAGES, 0
