; Called from stock manager and menu paths. Do not select RETIRE automatically.
pitfocus
        lda page
        cmp #4
        bne focusdone
        lda free
        bne focusfuel
        lda fuel
        beq focusfuel
        lda critical
        beq focusdone
        jmp focusdamage
focusfuel ldx #6
        bne focusrow
focusdamage
        ldx #5
findbroken lda damage,x
        cmp #9
        bcs focusrow
        dex
        bpl findbroken
        ldx #9
focusrow stx choice
focusdone rts

; The normal 27-character message slot shows the next checkpoint.
; Event messages are transient. The status line always retains fuel and speed.
ordinary clc
        rts
navigator
        lda state
        cmp #1
        bne ordinary
        lda hurt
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
route   lda splash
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
        bcc ordinary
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
        beq ordinary
        lda dist+1
        cmp #240
        bcc ordinary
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
hitsigns  dta d'  HIT - ENGINE       0/9   '
          dta d'  HIT - TIRES        0/9   '
          dta d'  HIT - RADIATOR     0/9   '
          dta d'  HIT - ELECTRICS    0/9   '
          dta d'  HIT - OIL SYSTEM   0/9   '
          dta d'  HIT - GEARBOX      0/9   '
