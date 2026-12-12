 ; MegaCart. Identical tail on every bank lets the CPU switch banks in place.
 opt h-
 icl 'layout.inc'
 org $bf00
Start
 cld
 lda #0
 sta $d500
 lda $d01f
 and #2
 beq Story
 ; Bank zero has two 4K players. The delta reader consumes ROM directly.
 lda #$80
 jsr Install
 lda #FirstFilm
 sta $06f0
Film
 lda $06f0
 sta $d500
 jsr $7003
 lda $0284
 beq Finish
 inc $06f0
 lda $06f0
 cmp #EndFilm
 bcc Film
 bcs Finish
Story
 lda #$90
 jsr Install
 lda #FirstStory
 sta $06f0
Slide
 lda $06f0
 sta $d500
 lda #$80
 ldx #$30
 ldy #26
 jsr Copy
 jsr $7003
 lda #$a0
 ldx #$50
 ldy #26
 jsr Copy
 jsr $7003
 inc $06f0
 lda $06f0
 cmp #FirstStory+4
 bcc Slide
Finish
 jsr $7006
 sei
 lda #0
 sta $d40e
 sta $d400
 sta $d20e
 lda #$fe
 sta $d301
 ; Raw pages from the preverified game image. Skip hardware registers.
 lda #1
 sta $d500
 lda #$80
 ldx #$03
 ldy #$3d
 jsr Copy
 lda #2
 sta $d500
 lda #$80
 ldx #$40
 ldy #$3f
 jsr Copy
 lda #3
 sta $d500
 lda #$80
 ldx #$7f
 ldy #1
 jsr Copy
 lda #$81
 ldx #$c0
 ldy #16
 jsr Copy
 lda #$91
 ldx #$d8
 ldy #40
 jsr Copy
 ldx #7
Relocate
 lda Release,x
 sta $f0,x
 dex
 bpl Relocate
 jmp $f0
Release
 lda #$80
 sta $d500
 jmp $7fee
Install
 ldx #$70
 ldy #16
 jsr Copy
 jmp $7000
Copy
 sta $f5
 stx $f7
 tya
 tax
 ldy #0
 sty $f4
 sty $f6
ByteLoop
 lda ($f4),y
 sta ($f6),y
 iny
 bne ByteLoop
 inc $f5
 inc $f7
 dex
 bne ByteLoop
 rts
Init
 rts
 ert * > $bffa
 :$bffa-* dta $ff
 dta a(Start),0,4,a(Init)
