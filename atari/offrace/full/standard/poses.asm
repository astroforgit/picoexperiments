; Install the two pairs of trucks in XE banks 1 and 2. Staging RAM
; is overwritten by the normal executable after these INIT segments.
        org $2000
poseinit lda #$e7
        bne poseinstall
poseinit2 lda #$eb
poseinstall ldx $d301
        stx posesaved+1
        sta $d301
        lda #$80
        sta poseread+2
        lda #$40
        sta posewrite+2
        ldx #63
        ldy #0
poseread lda $8000,y
posewrite sta $4000,y
        iny
        bne poseread
        inc poseread+2
        inc posewrite+2
        dex
        bne poseread
posesaved lda #$ff
        sta $d301
        rts
        org $8000
        ins 'build/poses0'
        ini poseinit
        org $8000
        ins 'build/poses1'
        ini poseinit2
