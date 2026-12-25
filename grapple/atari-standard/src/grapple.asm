;==============================================================================
; GRAPPLE THE ABYSS - stock Atari XL/XE, 64K, no VBXE
;
; Written from the browser sources in ../../src. One logical pixel of the web
; game is one hi-res pixel here, so the whole 160x240 view fits, pixel for
; pixel, in the middle of a narrow ANTIC F screen.
;
; Memory
;   $0200-$07FF  variables and tables      $4000-$5FFF  screen ring 0
;   $0800-$09FF  two display lists         $6000-$7FFF  screen ring 1
;   $0A00-$0FFF  variables, players        $8000-$9FFF  clean background ring
;   $1000-$3FFF  code                      $A000-$AFFF  boss, music, texts, tables
;                                          $B000-$C7FF  world rows of 20 cells
;   $C800-$CFFF  cell shapes, one page per pixel row
;   $D800-$E7FF  shift tables              $E800-$FFEF  sprites, font, collision
;
; World Y is biased by 128 (tools/world.py). A screen line of the ring is just
; the low byte of its world Y, so scrolling draws only the lines that appear.
;==============================================================================
        icl 'hardware.asm'
        icl 'memory.asm'

; This file follows src/intro.asm in grapple.xex.
; Loader helpers, overwritten later by the screen rings.
        org $7C00
.proc ini_quiet                 ; dark screen, no BASIC, before loading $A000
        lda SDLSTH
        cmp #6                  ; the intro's last pose may stay
        beq ?basic
        lda #0
        sta SDMCTL
        sta DMACTL
?basic  lda PORTB
        ora #2
        sta PORTB
        lda RTCLOK
?w      cmp RTCLOK
        beq ?w
        rts
.endp

.proc ini_high                  ; $4000 -> $C000-$CFFF, $5000 -> $E800-$FFFF
        sei
        lda #0
        sta NMIEN
        lda PORTB
        pha
        lda #$FE
        sta PORTB
        ldx #0
        ldy #$10+$18
?page
?from   lda $4000,x
?to     sta $C000,x
        inx
        bne ?page
        inc ?from+2
        inc ?to+2
        lda ?to+2
        cmp #$D0
        bne ?same
        lda #$E8
        sta ?to+2
?same   dey
        bne ?page
        pla
        sta PORTB
        lda #$40
        sta NMIEN
        cli
        rts
.endp
        ini ini_quiet

        org $1000
code_begin
        icl 'main.asm'
        icl 'video.asm'
        icl 'interrupt.asm'
        icl 'page.asm'
        icl 'game.asm'
        icl 'player.asm'
        icl 'things.asm'
        icl 'title.asm'
        icl 'texts.inc'
code_end
        ert code_end > $4000

        org $A000
        icl 'boss.asm'
        icl 'picture.asm'
        icl 'music.asm'
        icl 'data.inc'
data_end
        ert data_end > rows
