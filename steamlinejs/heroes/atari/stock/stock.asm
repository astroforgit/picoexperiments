        org $2000
        icl 'build/rules.inc'
        icl 'ranges.inc'
        icl 'build/images.inc'
        icl 'display.inc'
        icl 'ui.inc'
        icl 'strings.inc'
program_end
        ert program_end>$a200
        org $a200
        ins 'build/title.bin'
        org $af40
; Two text lines above the field and the remaining panel below.
.macro screen
        dta $70,$70,$70,$42,a(:1+2560),2,$4d,a(:1)
        .rept 63
        dta $0d
        .endr
        dta $42,a(:1+2640),2
        dta 2,2,2,2
        dta $41,a(:2)
.endm
list_a  screen $a200 list_a
        org $afa0
list_b  screen $b000 list_b
        ert list_b+96>$b000
        run start
