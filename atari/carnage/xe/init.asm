; XEX staging area is below the bank window, independent of how the
; host loader handles PORTB. Return with the original memory map.
 org $8000
loadbank
 lda $d301
 pha
 lda select
 sta $d301
 lda #$20
 sta readbyte+2
 lda target
 sta writebyte+2
 ldx #0
readbyte lda $2000,x
writebyte sta $4000,x
 inx
 bne readbyte
 inc readbyte+2
 inc writebyte+2
 dec pages
 bne readbyte
 pla
 sta $d301
 rts
 org $8040
select dta 0
target dta 0
pages dta 0
 org $8050
start
 cld
 lda #0
 sta $22f
 sta $d400
 lda #$ff
 sta $d301
 ldx #0
lowcopy
 .rept 16
 lda $8100+#*$100,x
 sta $1000+#*$100,x
 .endr
 inx
 bne lowcopy
 jmp $1ff0
 .if *>$8100
 .error "staging collision"
 .endif
