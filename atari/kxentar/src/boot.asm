; Knights of Xentar VBXE - cartridge bank 0: copies the program into RAM
;
; The OS starts the cartridge through the vectors at $BFFA (every bank has
; the same stub, see tools/cart.py).  The stub selects bank 0 and jumps
; here.  We copy a small loader and the segment table into $0400, switch
; the OS ROM off and copy every program chunk from its bank to RAM.

        icl 'equ.asm'

LOADER  = $0400

        org $8000
boot    sei
        cld
        lda #0
        sta NMIEN
        sta IRQEN
        sta DMACTL
        ldx #$ff
        txs
        ldx #0
boot_cp lda loader_img,x
        sta LOADER,x
        lda loader_img+$100,x
        sta LOADER+$100,x
        lda loader_img+$200,x
        sta LOADER+$200,x
        lda loader_img+$300,x
        sta LOADER+$300,x
        inx
        bne boot_cp
        jmp LOADER

loader_img
        .local ld, LOADER
        lda PORTB
        and #$fe                ; OS ROM off
        ora #$02                ; BASIC off
        sta PORTB
        ldx #$7f                ; the OS's page 0 and pages 2-3 as the OS
sn_0    lda $00,x               ; left them -> $C000 (for disk saves, see
        sta $c000,x             ; src/save.asm)
        dex
        bpl sn_0
        ldx #0
sn_1    lda $0200,x
        sta $c080,x
        lda $0300,x
        sta $c180,x
        inx
        bne sn_1
        lda #<segtab
        sta p0
        lda #>segtab
        sta p0+1
next    ldy #0
        lda (p0),y              ; bank ($ff = end)
        cmp #$ff
        beq done
        sta CARTSEL
        iny
        lda (p0),y
        sta p1                  ; source in the cartridge window
        iny
        lda (p0),y
        sta p1+1
        iny
        lda (p0),y
        sta p2                  ; destination in RAM
        iny
        lda (p0),y
        sta p2+1
        iny
        lda (p0),y
        sta cnt0                ; length
        iny
        lda (p0),y
        sta cnt1
        clc
        lda p0
        adc #7
        sta p0
        bcc copy
        inc p0+1
copy    ldy #0
copy_l  lda cnt0
        ora cnt1
        beq next
        lda (p1),y
        sta (p2),y
        inc p1
        bne c1
        inc p1+1
c1      inc p2
        bne c2
        inc p2+1
c2      lda cnt0
        bne c3
        dec cnt1
c3      dec cnt0
        jmp copy_l
done    lda #0
        sta CARTSEL
        jmp RUNADR
segtab
        icl '../gen/segtab.asm'
        .endl
loader_end
        .print "loader: ", loader_end-loader_img, " bytes"
        .if loader_end-loader_img > $400
        .error "loader too long"
        .endif
