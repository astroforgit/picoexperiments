; The start of the cartridge (banks 0 and 127, so either power-up bank works): takes the
; letters out of the OS, copies the program and the sounds into RAM and starts it.
        icl 'gen/boot.asm'
SETF    = $9400
src     = $80
dst     = $82
cnt     = $84
bnk     = $85
        opt h-
        org $a000
cart_init rts                   ; $a000: init vector, $a001: run vector
boot    sei
        cld
        ldx #$ff
        txs
        lda #0
        sta $d40e
        sta $d20e
        sta $d400
        ldx #7                  ; POKEY silent
bt_q    sta $d200,x
        dex
        bpl bt_q
        ldx #0                  ; letters 0..63 and 96..127 of the machine
bt_l    lda $e000,x
        sta SETF,x
        lda $e100,x
        sta SETF+$100,x
        lda $e300,x
        sta SETF+$200,x
        lda #0
        sta SETF+$300,x
        lda resident,x
        sta $0500,x
        inx
        bne bt_l
        jmp $0500

resident
        org r:$0500
        lda $d301               ; RAM under the OS, BASIC off
        and #$fe
        ora #$82
        sta $d301
        lda #<$2000
        sta dst
        sta src
        lda #>$2000
        sta dst+1
        lda #CODE_PAGES
        sta cnt
        ldx #BANK_RAM
re_b    stx bnk
        sta $d500,x
        lda #$a0
        sta src+1
re_p    ldy #0
re_c    lda (src),y
        sta (dst),y
        iny
        bne re_c
        inc dst+1
        dec cnt
        beq re_s
        inc src+1
        lda src+1
        cmp #$c0
        bne re_p
        ldx bnk
        inx
        bne re_b
re_s    sta $d500+BANK_RAM+3    ; the sounds
        ldx #0
re_1    .rept 7
        lda $a000+#*256,x
        sta $c900+#*256,x
        .endr
        inx
        bne re_1
re_2    lda $b000,x
        sta $fd00,x
        lda $b100,x
        sta $fe00,x
        inx
        bne re_2
re_3    lda $b200,x
        sta $ff00,x
        inx
        cpx #$f8
        bne re_3
        sta $d580
        jmp RUN
        .if * > $0600
        .error "the loader is too long"
        .endif
