; Decode four rows directly into the framebuffer, without a scratch tile.
 opt h-
 org $F4AD
 jmp Group
 jmp NextGroup
Group
 lda ($82),y
 iny
 sta $84
 jmp $FDB1
NextGroup
 dec $C270
 beq Done
 inc $FDB1+11
 lda $FDB1+11
 sta $FDB1+11+12
 sta $FDB1+11+24
 sta $FDB1+11+36
 sta $FDB1+11+48
 sta $FDB1+11+60
 sta $FDB1+11+72
 sta $FDB1+11+84
 jmp Group
Done
 rts
 ert * > $F51A
