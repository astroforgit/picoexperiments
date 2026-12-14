        org $2000
        icl 'build/rules.inc'
        icl 'build/images.inc'
        icl 'display.inc'
        icl 'ui.inc'
        icl 'strings.inc'
program_end
        ert program_end>$a400
        org $a400
        ins 'build/title.bin'
        org $af50
list_a  dta $70,$70,$70,$4d,a($a400)
        :63 dta $0d
        :8 dta 2
        dta $41,a(list_a)
list_b  dta $70,$70,$70,$4d,a($b000)
        :63 dta $0d
        :8 dta 2
        dta $41,a(list_b)
        ert *>$b000
        run start
