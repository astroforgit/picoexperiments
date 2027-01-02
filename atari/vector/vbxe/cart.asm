; AtariMax MaxFlash 8 Mbit cartridge (1 MB): 128 banks of 8 KB at $a000, chosen by an access to $d500+bank.
;   0 and 127  this code (the cartridge starts with one of them)
;   1          the route, which stays switched on while the game runs
;   2 ..       the video memory (pieces for src/load.asm), then the loader and the program        tools/build.py
        icl 'src/equ.asm'
        icl 'gen/equ.asm'
        icl 'gen/cart.asm'      ; LOADER_BANK, PIECES, PROGRAM_BANK, PROGRAM_PAGES, UPLOAD_NEXT, VB_OK, DETECT, START
        opt h-
        org $a000
boot    ldx #0
b1      lda resident_l,x
        sta $0600,x
        inx
        bne b1
        jmp $0600
resident_l
        org r:$0600
        lda #0
        sta SDMCTL
        sta $d400
        sta src
        sta dst
        bit $d500+LOADER_BANK
        ldx #4
        lda #$8c
        jsr pages
        jsr DETECT
        bcc no_vbxe
        lda #0                  ; (DETECT has set the window)
        sta bnum
pieces_ lda bnum
        clc
        adc #2
        tax
        sta $d500,x
        lda #<$a000
        sta p0
        lda #>$a000
        sta p0+1
        jsr UPLOAD_NEXT
        inc bnum
        lda bnum
        cmp #PIECES
        bne pieces_
        lda #PROGRAM_BANK
        sta bnum
        lda #$20
        sta dst+1
        lda #PROGRAM_PAGES
        sta left
program ldx bnum
        sta $d500,x
        inc bnum
        ldx left                ; not more than there is: the window of the video memory lies behind it
        cpx #$20
        bcc pr1
        ldx #$20
pr1     lda dst+1
        jsr pages
        sec
        lda left
        sbc #$20
        sta left
        beq pr2
        bcs program
pr2
        bit $d501               ; the route
        lda $d013               ; (the OS compares this in its VBI)
        sta $03fa
        jmp START
; X pages from $a000 to page A
pages   sta dst+1
        lda #$a0
        sta src+1
        ldy #0
p1_     lda (src),y
        sta (dst),y
        iny
        bne p1_
        inc src+1
        inc dst+1
        dex
        bne p1_
        rts
no_vbxe lda #$22
        sta SDMCTL
        ldx #0
        lda #11
        sta $342
        lda #<text
        sta $344
        lda #>text
        sta $345
        lda #text_end-text
        sta $348
        stx $349
        jsr CIOV
        jmp *
text    dta c'KOSMOTRONIK NEEDS A VBXE (FX CORE).',$9b
text_end
bnum    dta 0
left    dta 0
        .if * > $0700
        .error "loader too long"
        .endif
src     = $c0
dst     = $c2
