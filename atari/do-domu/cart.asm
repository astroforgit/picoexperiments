; AtariMax MaxFlash 8 Mbit cartridge: 128 banks of 8K at $a000, chosen by an
; access to $d500+bank, switched off by $d580.  This code is in banks 0 and
; 127, so either power-up bank works.  It finds the VBXE, copies the program
; from banks 1 to 4 to $2000 and starts it.
vb      = $80
src     = $82
dst     = $84

        opt h-
        org $a000
cart_init rts                   ; $a000: init vector, $a001: run vector
boot    ldx #0
boot_1  lda resident_l,x
        sta $0600,x
        inx
        bne boot_1
        jmp $0600
resident_l
        org r:$0600
        stx vb
        lda #$d6
        sta vb+1
        ldy #$40
        lda (vb),y
        cmp #$10
        beq found
        inc vb+1
        lda (vb),y
        cmp #$10
        beq found
        ldx #0                  ; no VBXE: say so
        lda #9
        sta $0342
        mwa #nv_text $0344
        mwa #nv_len $0348
        jsr $e456
        jmp *
found   lda vb+1
        sta $080a
        lda #0
        sta src
        sta dst
        lda #$20
        sta dst+1
        ldx #1                  ; bank
copy_b  sta $d500,x
        lda #$a0
        sta src+1
        ldy #0
copy_1  lda (src),y
        sta (dst),y
        iny
        bne copy_1
        inc dst+1
        lda dst+1
        cmp #$90
        beq go
        inc src+1
        lda src+1
        cmp #$c0
        bne copy_1
        inx
        bne copy_b
go      sta $d580
        lda $d013               ; (the OS compares this in its VBI)
        sta $03fa
        jmp $2000
nv_text dta c'NAWALONY TO DO DOMU! wymaga VBXE',$9b
nv_len  = *-nv_text
        .if * > $0700
        .error "loader too long"
        .endif
