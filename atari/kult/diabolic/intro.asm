; Into the Dark: illustrated intro for a standard Atari (OS ROM on, 64 KB).
; Runs while the XEX loads, like the CETAS slideshow: each picture segment is
; loaded into the hidden buffer, then an INIT call waits on the picture being
; shown (7 s, or Fire / Space / Return) and switches to the new one. Esc skips
; the remaining waits. The game then loads over all of this memory.
; Data (pictures, captions, display lists) is laid out by intro_assets.py.
 opt h-
SDMCTL=$022F
SDLSTL=$0230
RTCLOK=$12 ; $13-$14: frames, low byte in $14
ATRACT=$4D
STRIG0=$0284
CH=$02FC
DlA=$7740 ; each display list stays inside one 1 KB block
TextLms=167+1   ; operand of the text line's LMS in each display list
DlBDelta=192    ; display list B at $7800
Captions=$7200  ; 8 x 160 screen-code bytes
Delay=350       ; 7 s of PAL frames
 org $7000
 jmp Setup
 jmp Show
 jmp Finish
Setup
 lda #0
 sta SDMCTL
 sta Shown
 sta Skip
 sta FireUp ; a fire button held at boot must be released first
 lda #$0C
 sta $02C5 ; hi-res pixels and text: light grey
 lda #0
 sta $02C6 ; background
 sta $02C8 ; border
 rts
Show
 jsr Wait
 lda Shown
 and #1
 tay
 ldx DlOffset,y
 lda Shown
 asl
 tay
 lda CaptionTable,y
 sta DlA+TextLms,x
 lda CaptionTable+1,y
 sta DlA+TextLms+1,x
 lda Shown
 and #1
 tay
 lda DlLow,y
 sta SDLSTL
 lda DlHigh,y
 sta SDLSTL+1
 lda #$22 ; normal-width playfield, display-list DMA
 sta SDMCTL
 lda RTCLOK+2
 sta StartLow
 lda RTCLOK+1
 sta StartHigh
 inc Shown
 rts
Finish
 jsr Wait
 lda #0
 sta SDMCTL ; the game loads over the pictures and display lists
 rts
Wait
 lda Shown
 beq Ready ; nothing shown yet
WaitFrame
 lda Skip
 bne Ready
 lda #0
 sta ATRACT
 jsr Input
 bcs Ready
 lda RTCLOK+2
 sec
 sbc StartLow
 tax
 lda RTCLOK+1
 sbc StartHigh
 cmp #>Delay
 bcc WaitFrame
 bne Ready
 cpx #<Delay
 bcc WaitFrame
Ready
 rts
Input
 ; C=1 to show the next picture. Fire counts once per press.
 lda STRIG0
 bne Released
 lda FireUp
 beq Keys
 lda #0
 sta FireUp
 sec
 rts
Released
 lda #1
 sta FireUp
Keys
 lda CH
 cmp #$FF
 beq None
 ldx #$FF
 stx CH
 and #$3F
 cmp #$1C ; Esc: skip the rest
 bne NotEsc
 sta Skip
 sec
 rts
NotEsc
 cmp #$0C ; Return
 beq Next
 cmp #$21 ; Space
 beq Next
None
 clc
 rts
Next
 sec
 rts
DlOffset dta 0,DlBDelta
DlLow dta <DlA,<(DlA+DlBDelta)
DlHigh dta >DlA,>(DlA+DlBDelta)
CaptionTable
 :8 dta a(Captions+#*160)
Shown dta 0
Skip dta 0
FireUp dta 0
StartLow dta 0
StartHigh dta 0
 ert * > Captions
