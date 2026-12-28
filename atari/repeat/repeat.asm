; Repeat (Coal Studio, 2021) for the Atari XL/XE with VBXE
; Build with ./build.sh; see README.md.

        opt h+
        icl 'src/equ.asm'

        org $2000
start   lda vb_ok
        bne start_ok
        ldx #0                  ; no VBXE: say so
        lda #11
        sta $342
        lda #<msg
        sta $344
        lda #>msg
        sta $345
        lda #<msg_len
        sta $348
        stx $349
        jsr CIOV
        jmp *
start_ok
        lda #0
        sta SDMCTL
        sta COLOR4
        sta level
        sta introd
        sta jold
        sta fold
        sta cold
        lda #1
        sta speed
        lda #$ff
        sta muson
        sta CH
        lda FRAMES              ; let the OS take over the shadow registers
start_w cmp FRAMES
        beq start_w
        jsr load_pal
        jsr display_on
        jsr sound_init
        jsr input
        jmp title
msg     dta 'THIS GAME NEEDS A VBXE (FX CORE).',$9b
msg_len = *-msg

        icl 'src/vbxe.asm'
        icl 'src/game.asm'
        icl 'src/sound.asm'
        icl 'gen/tables.asm'
        icl 'gen/music.asm'
code_end
        .if code_end > STAGE
        .error "code too long"
        .endif
