; Dusiolek for the stock Atari XL/XE (64 KB, no VBXE) on a 1 MB AtariMax cartridge.  MADS 2.x.
; README.md describes the design.  The rules come from ../src through tools/port.py.
        icl 'src/hw.asm'
        icl 'src/mem.asm'
        icl 'src/equ.asm'
        icl '../gen/params.asm'
        icl 'gen/layout.asm'            ; bank numbers, from tools/build.py
        opt h+
        org $2000
code_begin
        icl 'gen/ram.asm'
        icl '../gen/intro.asm'
        icl 'gen/tables.asm'
        icl 'gen/strings.asm'
        icl 'gen/vars.asm'
        icl 'gen/stubs.asm'
code_end
        .if code_end > ENTS
        .error "the code in RAM overlaps the entities"
        .endif
        .print "RAM code ends at ", code_end, " of ", ENTS
        org $0100
        dta BANK_I
        org $a000
        icl 'gen/bankI.asm'
        .if * > $c000
        .error "bank I overflows"
        .endif
        .print "bank I ends at ", *
        org $0100
        dta BANK_Q
        org $a000
        icl 'gen/bankQ.asm'
        .if * > $c000
        .error "bank Q overflows"
        .endif
        .print "bank Q ends at ", *
        org $0100
        dta BANK_P
        org $a000
        icl 'gen/bankP.asm'
        .if * > $c000
        .error "bank P overflows"
        .endif
        .print "bank P ends at ", *
        org $0100
        dta BANK_V
        org $a000
        icl 'gen/bankV.asm'
        .if * > $c000
        .error "bank V overflows"
        .endif
        .print "bank V ends at ", *
        org $0100
        dta BANK_E
        org $a000
        icl 'gen/bankE.asm'
        .if * > $c000
        .error "bank E overflows"
        .endif
        .print "bank E ends at ", *
        org $0100
        dta BANK_MUS
        org MUSBANK
        jmp score.begin
        icl 'src/music.asm'
        .if * > $c000
        .error "bank MUS overflows"
        .endif
        .print "bank MUS ends at ", *
        run main
