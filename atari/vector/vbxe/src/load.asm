; Runs while the file loads: finds the VBXE and fills its memory.  Lies high in memory, below the window.

        org $8c00
.proc upload                    ; a piece of the stream lies at LOADAT: 1 address(3) length(2) bytes / 2 address(3)
        lda vb_ok               ; size(2) count target(3): repeat a record / 0 end
        bne go
        jsr detect
        bcs go
        rts                     ; (the cartridge comes in at 'next', with the piece at p0)
go      lda #<LOADAT
        sta p0
        lda #>LOADAT
        sta p0+1
next    jsr get
        jeq done
        cmp #1
        bne rep
        ldx #0
g1      jsr get
        sta t0,x                ; t0 t1 t2 address, t3 t4 length
        inx
        cpx #5
        bne g1
        sec                     ; p0 + Y: from, p1 + Y: to
        lda p0
        sbc t0
        sta p0
        bcs g3
        dec p0+1
g3      lda #0
        sta p1
        ldx t3                  ; X, t4: how many
        beq copy
        inc t4
copy    lda t1                  ; window: bank and address
        and #$0f
        ora #>WINDOW
        sta p1+1
        lda t1
        lsr @
        lsr @
        lsr @
        lsr @
        sta sgn
        lda t2
        asl @
        asl @
        asl @
        asl @
        ora sgn
        ora #$80
        ldy #VB_BANK
        sta (VB),y
        ldy t0
c1      lda (p0),y
        sta (p1),y
        iny
        beq page
c2      dex
        bne c1
        dec t4
        bne c1
        tya
        clc
        adc p0
        sta p0
        bcc next
        inc p0+1
        jmp next
page    sty t0                  ; (Y = 0)
        inc p0+1
        inc t1
        bne c3
        inc t2
c3      dex
        bne copy
        dec t4
        bne copy
        jmp next
rep     ldx #0                  ; a list of one block, which copies the record over and over
r1      jsr get
        sta t0,x                ; t0-t2 from, t3 t4 size, sgn.. count, target
        inx
        cpx #5
        bne r1
        ldx #20
r2      lda rblock,x
        sta rb,x
        dex
        bpl r2
        lda t0
        sta rb
        lda t1
        sta rb+1
        lda t2
        sta rb+2
        lda t3
        sta rb+3
        sta rb+9
        lda t4
        sta rb+4
        sta rb+10
        lda t3
        sec
        sbc #1
        sta rb+12
        lda t4
        sbc #0
        sta rb+13
        jsr get
        sta rb+14
        jsr get
        sta rb+6
        jsr get
        sta rb+7
        jsr get
        sta rb+8
        jsr runblock
        jmp next
done    rts
get     ldy #0
        lda (p0),y
        inc p0
        bne g2
        inc p0+1
g2      tay
        rts
.endp
rblock  dta 0,0,0, 0,0,1, 0,0,0, 0,0,1, 0,0,0, $ff,0,0,0,0,0
rb      .ds 21

; the block rb, at the end of the parameter bank; waits until it is done
.proc runblock
        lda #$80|PARBANK
        ldy #VB_BANK
        sta (VB),y
        ldx #20
c       lda rb,x
        sta WINDOW+$f80,x
        dex
        bpl c
        lda #<(V_PAR+$f80)
        ldy #VB_BL0
        sta (VB),y
        iny
        lda #>(V_PAR+$f80)
        sta (VB),y
        iny
        lda #^(V_PAR+$f80)
        sta (VB),y
        iny
        lda #1
        sta (VB),y
w       lda (VB),y
        bne w
        rts
.endp

.proc detect                    ; C=1: found at $D600 or $D700
        lda #0
        sta VB
        ldx #$d6
        lda $d640
        cmp #$10
        beq yes
        inx
        lda $d740
        cmp #$10
        beq yes
        clc
        rts
yes     stx VB+1
        stx vb_ok
        lda PORTB               ; BASIC off: the route goes to $A000, where the screen of the OS is too
        ora #2
        sta PORTB
        lda #0
        sta SDMCTL
        sta $d400
        ldy #VB_MEMC
        lda #$98                ; window at $9000, 4 KB, for the processor
        sta (VB),y
        sec
        rts
.endp
vb_ok   dta 0
        .if * > WINDOW
        .error "loader too long"
        .endif
