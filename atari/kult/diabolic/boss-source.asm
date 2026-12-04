; Replace the old tile-index multiplication with shared resource pointers.
 opt h-
 org $FD84
 tax
 lda $08FF,x
 sta $82
 lda $09C4,x
 sta $83
 jmp $FDA5
 ert * > $FDA5
