; Nawalony to do domu! for the Atari XL/XE with VBXE, on a 1 MB AtariMax cartridge.
; cart.asm copies this program to $2000.  Build with ./build.sh.

        opt h-
        icl 'src/equ.asm'
        icl 'gen/layout.asm'

        org $2000
start   lda #0
        sta VB
        ldx $80a                ; page of the VBXE, found by cart.asm
        stx VB+1
        sta SDMCTL
        sta COLOR4
        sta level
        sta introd
        sta jold
        sta fold
        sta cold
        sta district
        sta menu
        sta back
        sta tick
        sta tick+1
        lda #1
        sta speed
        lda #90
        sta hict
        lda #$ff
        sta muson
        sta CH
        lda FRAMES
start_w cmp FRAMES
        beq start_w
        lda #$98                ; window $9000, 4K, for the processor
        vset VB_MEMC
        jsr screen_off
        jsr display_init
        lda #G_TITLE            ; title picture, palette behind it
        jsr load_group
        lda #V_TPAL/$1000
        ldx #>[MEMW+[V_TPAL&$fff]]
        jsr load_pal
        jsr screen_on
        jsr sound_init
        jsr input
start_t jsr wait_frame
        jsr input
        lda jfire
        beq start_t
        jsr screen_off
        lda #G_SHARED
        jsr load_group
        lda #V_PAL/$1000
        ldx #>[MEMW+[V_PAL&$fff]]
        jsr load_pal
        jsr screen_on
        jmp to_menu

        icl 'src/vbxe.asm'
        icl 'src/draw.asm'
        icl 'src/game.asm'
        icl 'src/sound.asm'
        icl 'gen/tables.asm'
        icl 'gen/music.asm'
code_end
        .if code_end > $9000
        .error "code too long"
        .endif
