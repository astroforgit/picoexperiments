; ------------------------------------------------------------------
; The cartridge's first bank: copies the resident program into the RAM, also
; under the OS, and starts it.
; ------------------------------------------------------------------
        icl '../gen/banks.asm'
        opt h-
        org $A000
boot    sei
        cld
        ldx #0
        stx $D40E
        stx $D400
        stx $D20E
b_1     lda code,x
        sta $0600,x
        inx
        bne b_1
        jmp $0600
code
        org r:$0600
        lda #$FE
        sta $D301
        ldx #0
next    lda plan,x              ; bank, page, pages
        beq done
        tay
        sta $D500,y
        lda plan+1,x
        sta to+2
        lda #$A0
        sta from+2
        ldy plan+2,x
        stx keep
        ldx #0
from    lda $A000,x
to      sta $1000,x
        inx
        bne from
        inc from+2
        inc to+2
        dey
        bne from
keep = *+1
        ldx #0
        inx
        inx
        inx
        bne next
done    sta $D500+BANK_START
        jmp $A000
plan    dta BANK_RAM,$10,32, BANK_RAM+1,$30,16, PRG_LOW+12,$80,32, BANK_RAM+2,$C0,16, BANK_RAM+3,$D8,32, BANK_RAM+4,$F8,8, 0
