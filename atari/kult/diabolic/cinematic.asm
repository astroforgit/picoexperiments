 ; Into the Dark | cinematic XEX INIT player, OS enabled, PAL
 opt h-
 org $7000
 jmp Setup
 jmp Play
 jmp Finish
Src=$f0
Dst=$f2
Setup
 lda #0
 sta $022f
 sta Skip
 sta Bank
 sta $02c6
 sta $02c8
 lda #14
 sta $02c5
 lda $14
 sta Tick
 ; Clear both 8 KB screen pages before the first sparse updates.
 ldy #$30
 ldx #0
 lda #0
ClearPage
 sty Clear+2
Clear
 sta $3000,x
 inx
 bne Clear
 iny
 cpy #$70
 bne ClearPage
 rts
Play
 lda Skip
 beq Begin
 rts
Begin
 ldx #3
Save
 lda Src,x
 sta Saved,x
 dex
 bpl Save
 lda #0
 sta Src
 lda #$74
 sta Src+1
Frame
 lda #0
 sta $4d
Run
 ldy #0
 lda (Src),y
 beq Show
 sta Length
 iny
 lda (Src),y
 sta Dst
 iny
 lda (Src),y
 sta Dst+1
 clc
 lda Src
 adc #3
 sta Src
 bcc Copy
 inc Src+1
Copy
 ldy Length
Loop
 dey
 lda (Src),y
 sta (Dst),y
 tya
 bne Loop
 clc
 lda Src
 adc Length
 sta Src
 bcc Run
 inc Src+1
 jmp Run
Show
 lda $02fc
 cmp #$1c
 beq SkipAll
 lda $0284
 beq SkipAll
 lda $14
 sec
 sbc Tick
 cmp #4
 bcc Show
 ; Keep the display list low byte fixed. VBI applies the page switch.
 lda $14
 sta Tick
 lda #0
 sta $0230
 lda Bank
 clc
 adc #$72
 sta $0231
 lda #$22
 sta $022f
 lda Bank
 eor #1
 sta Bank
 inc Src
 bne Next
 inc Src+1
Next
 ldy #0
 lda (Src),y
 beq Done
 jmp Frame
SkipAll
 lda #1
 sta Skip
 lda #$ff
 sta $02fc
Done
 ldx #3
Restore
 lda Saved,x
 sta Src,x
 dex
 bpl Restore
 rts
Finish
 lda #0
 sta $022f
 lda $14
Sync
 cmp $14
 beq Sync
 rts
Saved dta 0,0,0,0
Length dta 0
Tick dta 0
Skip dta 0
Bank dta 0
 ert * > $7200
