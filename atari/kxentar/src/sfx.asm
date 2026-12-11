; ------------------------------------------------------------ sound effects
; Host ea(n): clip n of KXEFF0 (tools/sfx.py), one 4-bit sample per POKEY
; timer-1 IRQ (64 kHz / (SFX_AUDF + 1) = 5.8 kHz) to AUDC1 (volume only).
; The clips sit in cartridge banks: the IRQ selects the clip's bank, reads
; a byte and selects cbank again, so every bank switch in the program
; writes cbank before CARTSEL.


irq     pha
        lda #0                  ; (acknowledge timer 1)
        sta IRQEN
        lda #1
        sta IRQEN
sf_bk   lda #0
        sta CARTSEL
sf_ad   lda $8000
        sta AUDC1
        lda cbank
        sta CARTSEL
        inc sf_ad+1
        bne *+5
        inc sf_ad+2
        lda sf_n
        bne *+5
        dec sf_n+1
        dec sf_n
        lda sf_n
        ora sf_n+1
        bne sfi_x
        sta IRQEN               ; the end
        sta AUDC1
sfi_x    pla
        rti
sf_n    dta a(0)

; eb(): stop the effect
h_eb    lda #0
        sta IRQEN
        sta AUDC1
        rts
