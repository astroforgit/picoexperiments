
; The normal 27-character message slot shows the next checkpoint.
; Event messages are transient. The status line always retains fuel and speed.
ordinary clc
        rts
navigator
        lda state
        cmp #1
        bne ordinary
        lda hurt
        .ifdef xe
        ora wearflash
        .endif
        beq route
        ldy lastpart
        cpy #6
        bcs ordinary
        lda damage,y
        ora #16
        pha
        lda partstart,y
        tax
        jsr copyhit
        pla
        sta title+34
        sec
        rts
route   lda pitwindow
        beq watercheck
        ldx #189
        jmp copynote
watercheck lda splash
        beq normalroute
        ldx #162
        jmp copynote
normalroute lda canflash
        bne ordinary
        lda level
        beq novice
        lda checkpoint
        sec
        sbc segment
        cmp #3
        bcc nearstop
        lda fuel
        cmp #13
        jcc ordinary
        lda rough
        bne ordinary
        lda checkpoint
        cmp #64
        bcs lastleg
        lsr
        lsr
        lsr
        lsr
        tay
        lda partstart-1,y
        tax
        jmp copynote
nearstop lda checkpoint
        cmp #64
        beq finishsoon
        ldx #81
        bne copynote
novice  lda dist+2
        .ifdef xe
        jeq ordinary
        .else
        beq ordinary
        .endif
        lda dist+1
        cmp #240
        jcc ordinary
finishsoon ldx #135
        bne copynote
lastleg ldx #108
        bne copynote
copyhit ldy #13
hitloop lda hitsigns,x
        sta title,y
        inx
        iny
        cpy #40
        bne hitloop
        rts
copynote ldy #13
noteloop lda signs,x
        sta title,y
        inx
        iny
        cpy #40
        bne noteloop
        sec
        rts
partstart dta 0,27,54,81,108,135
signs     dta d'    NEXT CHECKPOINT 25%    '
          dta d'    NEXT CHECKPOINT 50%    '
          dta d'    NEXT CHECKPOINT 75%    '
          dta d'      CHECKPOINT AHEAD     '
          dta d'       FINAL STRETCH       '
          dta d'        FINISH AHEAD       '
          dta d'          SPLASH!          '
          dta d'FUEL FULL  DOWN/SPACE: PIT '
hitsigns  dta d'  HIT - ENGINE       0/9   '
          dta d'  HIT - TIRES        0/9   '
          dta d'  HIT - RADIATOR     0/9   '
          dta d'  HIT - ELECTRICS    0/9   '
          dta d'  HIT - OIL SYSTEM   0/9   '
          dta d'  HIT - GEARBOX      0/9   '
