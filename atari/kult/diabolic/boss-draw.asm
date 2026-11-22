; Unrolled four-row decoder; X is the destination low byte, Y the source index.
; Width clipping changes odd stores to LDA; all compressed bytes are consumed.
; $84 is free after its destination offset has been copied into X.
 opt h-
 org $FDB1
 asl $84
 lda #0
 bcc Store0
 lda ($82),y
 iny
Store0
 sta $8000,x
 asl $84
 lda #0
 bcc Store1
 lda ($82),y
 iny
Store1
 sta $8001,x
 asl $84
 lda #0
 bcc Store2
 lda ($82),y
 iny
Store2
 sta $8040,x
 asl $84
 lda #0
 bcc Store3
 lda ($82),y
 iny
Store3
 sta $8041,x
 asl $84
 lda #0
 bcc Store4
 lda ($82),y
 iny
Store4
 sta $8080,x
 asl $84
 lda #0
 bcc Store5
 lda ($82),y
 iny
Store5
 sta $8081,x
 asl $84
 lda #0
 bcc Store6
 lda ($82),y
 iny
Store6
 sta $80C0,x
 asl $84
 lda #0
 bcc Store7
 lda ($82),y
 iny
Store7
 sta $80C1,x
 jmp $F4B0
 ert Store0 <> $FDB1+9+0
 ert Store1 <> $FDB1+9+12
 ert Store2 <> $FDB1+9+24
 ert Store3 <> $FDB1+9+36
 ert Store4 <> $FDB1+9+48
 ert Store5 <> $FDB1+9+60
 ert Store6 <> $FDB1+9+72
 ert Store7 <> $FDB1+9+84
 ert * > $FE27
