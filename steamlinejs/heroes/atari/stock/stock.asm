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
list_a  dta $70,$70,$70,$4d,a($a200)
        :63 dta $0d
        :8 dta 2
        dta $41,a(list_a)
        org $afa0
list_b  dta $70,$70,$70,$4d,a($b000)
        :63 dta $0d
        :8 dta 2
        dta $41,a(list_b)
        ert list_b+92>$b000
        run start
