; ------------------------------------------------------------ code overlays
; Host routines that do not fit in RAM run from cartridge banks OVL_BANK,
; OVL_BANK - 1, ... at $8000 (tools/build.py: every 'org $8000' segment of
; main.asm is the next overlay).  RAM side, per routine:
;       h_80    jsr far
;               dta OVL0, a(o_80)
; Inside an overlay, RAM routines that may switch the cartridge bank (text
; from the cartridge, pictures, scripts...) are called through rcall:
;       jsr rcall
;       dta a(h_ce)
; which selects the overlay's bank again before returning.  Routines that
; only use the blitter or RAM (h_42, h_44, h_29, pf_run, bcopy...) can be
; called directly.  When the outermost overlay returns, the VM's script
; bank (sbank) is selected again.
OVL0    = OVL_BANK
OVL1    = OVL_BANK-1

far     pla                     ; return address -> the 3 bytes after jsr
        sta fa_a+1
        pla
        sta fa_a+2
        ldx #3
fa_a    lda $ffff,x
        sta fa_t-1,x
        dex
        bne fa_a
        lda ocur
        pha
        lda fa_t
        sta ocur
        sta cbank
        sta CARTSEL
        lda fa_t+1
        sta fa_j+1
        lda fa_t+2
        sta fa_j+2
fa_j    jsr $ffff
        pla
        sta ocur
        bne fa_b
        lda sbank
fa_b    sta cbank
        sta CARTSEL
        rts                     ; (to the stub's caller)
fa_t    dta 0,0,0

rcall   pla                     ; return address -> target word after jsr
        sta rc_a+1
        pla
        sta rc_a+2
        ldx #2
rc_a    lda $ffff,x
        sta rc_j,x
        dex
        bne rc_a
        clc                     ; come back after the word
        lda rc_a+1
        adc #2
        tax
        lda rc_a+2
        adc #0
        pha
        txa
        pha
rc_j    jsr $ffff
        php
        pha
        lda ocur
        sta cbank
        sta CARTSEL
        pla
        plp
        rts
ocur    dta 0                   ; overlay bank now running (0: none)
ovar    :144 dta 0               ; overlay variables (overlays are ROM)

; RAM stubs of the overlay hosts
h_e1    jsr far
        dta OVL1, a(o_e1)
h_da    jsr far
        dta OVL1, a(o_da)
h_e2    jsr far
        dta OVL1, a(o_e2)
h_9f    jsr far
        dta OVL1, a(o_9f)
h_bgs   jsr far                 ; (src/scroll.asm)
        dta OVL1, a(o_bgs)
h_7d    jsr far
        dta OVL1, a(o_7d)
h_9d    jsr far
        dta OVL1, a(o_9d)
h_85    jsr far
        dta OVL0, a(o_85)
h_84    jsr far
        dta OVL0, a(o_84)                ; (one member's panel: all of them)
h_e5    jsr far
        dta OVL1, a(o_e5)
h_9e    jsr far
        dta OVL1, a(o_9e)
h_a0    jsr far
        dta OVL1, a(o_a0)
h_e3    jsr far
        dta OVL1, a(o_e3)
h_e4    jsr far
        dta OVL1, a(o_e4)
h_pncmd jsr far
        dta OVL0, a(pn_cmd)
h_a3    jsr far
        dta OVL0, a(o_a3)
h_a5    jsr far
        dta OVL0, a(o_a5)
h_a4    jsr far
        dta OVL0, a(o_a4)
h_a6    jsr far
        dta OVL0, a(o_a6)
h_fmem  jsr far
        dta OVL0, a(o_fmem)
h_99    jsr far
        dta OVL0, a(o_99)
h_95    jsr far
        dta OVL0, a(o_95)
h_b4    jsr far
        dta OVL0, a(o_b4)
h_98    jsr far
        dta OVL0, a(o_98)
h_8d    jsr far
        dta OVL0, a(o_8d)
h_8e    jsr far
        dta OVL0, a(o_8e)
h_8f    jsr far
        dta OVL0, a(o_8f)
h_bf    jsr far
        dta OVL0, a(o_bf)
h_a2    jsr far
        dta OVL0, a(o_a2)
h_de    jsr far
        dta OVL0, a(o_de)
h_dd    jsr far
        dta OVL0, a(o_dd)
h_d5    jsr far
        dta OVL0, a(o_d5)
h_8a    jsr far
        dta OVL0, a(o_8a)
h_3a    jsr far
        dta OVL0, a(o_3a)
h_3c    jsr far
        dta OVL0, a(o_3c)
h_46    jsr far
        dta OVL0, a(o_46)
h_b5    jsr far
        dta OVL0, a(o_b5)
h_b8    jsr far
        dta OVL0, a(o_b8)
h_86    jsr far
        dta OVL0, a(o_86)
h_9c    jsr far
        dta OVL0, a(o_9c)
h_d4    jsr far
        dta OVL0, a(o_d4)
h_d6    jsr far
        dta OVL0, a(o_d6)
h_fa    jsr far
        dta OVL0, a(o_fa)
h_fc    jsr far
        dta OVL0, a(o_fc)
h_fd    jsr far
        dta OVL0, a(o_fd)
h_101    jsr far
        dta OVL0, a(o_101)
h_ea    jsr far
        dta OVL0, a(o_ea)
h_36    jsr far
        dta OVL0, a(o_36)
h_2d    jsr far
        dta OVL0, a(o_2d)
h_6c    jsr far
        dta OVL0, a(o_6c)
h_f0    jsr far
        dta OVL0, a(o_f0)
h_e6    jsr far
        dta OVL0, a(o_e6)
h_dc    jsr far
        dta OVL0, a(o_dc)
h_1c    jsr far
        dta OVL0, a(o_1c)
h_75    jsr far
        dta OVL0, a(o_75)
h_ed    jsr far
        dta OVL0, a(o_ed)
h_ee    jsr far
        dta OVL0, a(o_ee)
h_ef    jsr far
        dta OVL0, a(o_ef)
h_ptx   jsr far
        dta OVL0, a(o_ptx)
h_72    jsr far
        dta OVL0, a(o_72)
h_f5    jsr far
        dta OVL0, a(o_f5)
h_f9    jsr far
        dta OVL0, a(o_f9)
h_5b    jsr far
        dta OVL0, a(o_5b)
h_5d    jsr far
        dta OVL0, a(o_5d)
h_5e    jsr far
        dta OVL0, a(o_5e)
h_60    jsr far
        dta OVL0, a(o_60)
h_61    jsr far
        dta OVL0, a(o_61)
h_62    jsr far
        dta OVL0, a(o_62)
h_63    jsr far
        dta OVL0, a(o_63)
h_e9    jsr far
        dta OVL0, a(o_e9)
h_ff    jsr far
        dta OVL0, a(o_ff)
h_svin    jsr far
        dta OVL0, a(o_svin)
h_c7    jsr far
        dta OVL0, a(o_c7)
h_a1    jsr far
        dta OVL0, a(o_a1)
h_d7    jsr far
        dta OVL0, a(o_d7)
h_d8    jsr far
        dta OVL0, a(o_d8)
h_d9    jsr far
        dta OVL0, a(o_d9)
h_92    jsr far
        dta OVL0, a(o_92)
h_91    jsr far
        dta OVL0, a(o_91)
h_9a    jsr far
        dta OVL0, a(o_9a)
h_9b    jsr far
        dta OVL0, a(o_9b)
h_be    jsr far
        dta OVL0, a(o_be)
h_c0    jsr far
        dta OVL0, a(o_c0)
h_80    jsr far
        dta OVL0, a(o_80)
h_cf  jsr far
        dta OVL0, a(o_cf)
h_d0  jsr far
        dta OVL0, a(o_d0)
h_d1  jsr far
        dta OVL0, a(o_d1)
h_7f  jsr far
        dta OVL0, a(o_7f)
h_db  jsr far
        dta OVL0, a(o_db)
h_57  jsr far
        dta OVL0, a(o_57)
h_14  jsr far
        dta OVL0, a(o_14)
h_d3  jsr far
        dta OVL0, a(o_d3)
h_d2  jsr far
        dta OVL0, a(o_d2)
h_94  jsr far
        dta OVL0, a(o_94)
h_fb  jsr far
        dta OVL0, a(o_fb)
