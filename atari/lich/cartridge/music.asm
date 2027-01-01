; The bank with the music ("Wyprawa") of the VBXE cartridge: the same player, song and choice of
; sections as the stock version in ../vanilla.  Assembled there by make_cart.py.
VBXE    = 1
        icl 'gen/vbxe-labels.asm'
        opt h-
        org $a000
        jmp score.begin
        icl 'src/music.asm'
        .if * > $c000
        .error "the music overflows its bank"
        .endif
