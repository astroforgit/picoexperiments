; The first XEX segment stages the 30 pose pages in normal RAM. INITAD
; installs them before the loader reuses this space for the main program.
        org $4000
pose_data ins 'build/poses.bin',0,$800
        org $4c00
        ins 'build/poses.bin',$800
        ert *<>$6200
.proc install
        php
        sei
        ; ANTIC also sees RAM while ROM is disabled. Mirror the active
        ; XL character generator so a fetch never disturbs a text row.
        ldy #0
?font   lda $e000,y
        sta $4800,y
        lda $e100,y
        sta $4900,y
        lda $e200,y
        sta $4a00,y
        lda $e300,y
        sta $4b00,y
        iny
        bne ?font
        mva #0 $d40e
        lda $d301
        pha
        and #$fe
        sta $d301
        ldx #34
        ldy #0
read    lda pose_data,y
write   sta $d800,y
        iny
        bne read
        inc read+2
        inc write+2
        dex
        bne read
        pla
        sta $d301
        mva #$40 $d40e
        plp
        rts
.endp
        ini install
