; One-shot XEX initialization. The following race segments overwrite
; this entire display and routine before RUNAD. No extra resident RAM.
        org $5000
        ins 'build/opening',0,4000
        org $6000
        ins 'build/opening',4000,4000
        org $7000
introdl dta $70,$70,$4e,a($5000)
        :86 dta $0e
        :13 dta $0f
        dta $4f,a($6000)
        :99 dta $0f
        dta $30,$42,a(introkey),$41,a(introdl)
introkey dta d'          PRESS FIRE TO START           '
intro   lda #0
        sta $22f
        sta $d400
        sta $26f
        sta $d01b
        lda #<introdl
        sta $230
        sta $d402
        lda #>introdl
        sta $231
        sta $d403
        ldx #4
intropal lda introcolors,x
        sta $2c4,x
        sta $d016,x
        dex
        bpl intropal
        lda #$22
        sta $22f
        sta $d400
; Count scanlines independently of OS clock updates during disk loading.
; FIRE skips immediately. The garage already waits for trigger release.
        ldy #$ff
        ldx #0
introhold sta $d40a
        lda TRIG0
        beq introend
        dex
        bne introhold
        dey
        bne introhold
introend lda #0
        sta $22f
        sta $d400
        rts
introcolors dta $28,$0e,0,0,$84
        ini intro
