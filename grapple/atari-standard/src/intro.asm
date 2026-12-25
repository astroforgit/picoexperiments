;==============================================================================
; Intro: the dance animation of ../design/volleyball-dance
;
; Loaded and shown before the game, which later takes the same memory. Fire,
; START or any key ends it. One pose stays on screen while the game loads and
; opens its title screen.
; Six 128x192 ANTIC E pictures of 6144 bytes from $2000 on.
;==============================================================================
        icl 'hardware.asm'
FRAMES = $2000
HOLD   = $0600                  ; display list that survives the loading

        org $2000               ; before the pictures arrive: dark, no BASIC
        lda #0
        sta SDMCTL
        sta DMACTL
        lda PORTB
        ora #2
        sta PORTB
        lda RTCLOK
?w      cmp RTCLOK
        beq ?w
        rts
        ini $2000

        org FRAMES
        ins 'title-frames.bin'
        ert * <> $B000

        org $B000
        jmp intro
intro_go dta 0                  ; set by tools/check.py instead of a key

intro   sei
        lda #0
        sta NMIEN
        sta DMACTL
        sta GRACTL
        sta PRIOR
        lda PAL
        and #$0E
        beq ?pal
        lda #HAIR_NTSC
        sta colours+1
        lda #HAIR_NTSC-HAIR_DARK
        sta colours
?pal    ldx #3
?col    lda colours,x
        sta COLOR0,x
        sta COLPF0,x
        dex
        bpl ?col
        lda #$90
        sta COLOR4
        sta COLBK
        ldx #0                  ; key code still held from starting the file?
        stx armed
?next   jsr vblank
        ldy order,x
        lda dl_lo,y
        sta DLISTL
        lda dl_hi,y
        sta DLISTH
        lda #%00100001
        sta DMACTL
        lda times,y             ; ticks of this pose, one more on NTSC
        tay
        lda PAL
        and #$0E
        beq ?wait
        iny
?wait   jsr pressed
        bcs ?done
        dey
        beq ?step
        jsr vblank
        jmp ?wait
?step   inx
        cpx #10
        bne ?next
        ldx #0
        beq ?next

?done   ldx #0                  ; pose 4 is not overwritten by the game's file
?copy   lda dl4,x
        sta HOLD,x
        inx
        cpx #DL_SIZE
        bne ?copy
        lda #>HOLD
        sta HOLD+DL_SIZE-1
        sta SDLSTH
        lda #<HOLD
        sta HOLD+DL_SIZE-2
        sta SDLSTL
        jsr vblank
        sta WSYNC
        lda SDLSTL
        sta DLISTL
        lda SDLSTH
        sta DLISTH
        lda #%00100001
        sta SDMCTL
        lda #$40
        sta NMIEN
        cli
        rts

.proc vblank
?low    lda VCOUNT
        cmp #120
        bcs ?low
?high   lda VCOUNT
        cmp #120
        bcc ?high
        rts
.endp

.proc pressed                   ; carry set on a new press
        lda intro_go
        bne ?yes
        lda TRIG0
        beq ?down
        lda CONSOL
        and #1
        beq ?down
        lda SKCTL
        and #4
        beq ?down
        lda #1                  ; everything released: the next one counts
        sta armed
?no     clc
        rts
?down   lda armed
        beq ?no
?yes    sec
        rts
.endp

armed   dta 0
colours dta HAIR_PAL-HAIR_DARK,HAIR_PAL,$1E,0
order   dta 0,1,2,3,4,5,4,3,2,1
times   dta 7,5,5,5,5,7         ; as in dance.asm
dl_lo   dta <dl0,<dl1,<dl2,<dl3,<dl4,<dl5
dl_hi   dta >dl0,>dl1,>dl2,>dl3,>dl4,>dl5

        ; A picture crosses one 4K line, after 128 or after 64 lines.
        .macro picture
        dta $70,$70,$70,$4E,a(FRAMES+:1*6144)
        :[:2-1] dta $0E
        dta $4E,a(FRAMES+:1*6144+:2*32)
        :[191-:2] dta $0E
        .endm
        .align $400
dl0     picture 0,128
        dta $41,a(dl0)
dl1     picture 1,64
        dta $41,a(dl1)
dl2     picture 2,128
        dta $41,a(dl2)
        .align $400
dl3     picture 3,64
        dta $41,a(dl3)
dl4     picture 4,128
        dta $41,a(dl4)
DL_SIZE = *-dl4
dl5     picture 5,64
        dta $41,a(dl5)
        ert DL_SIZE > 255
        ini intro
