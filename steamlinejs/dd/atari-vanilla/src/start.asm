; ------------------------------------------------------------------
; Entered from the loader with interrupts and the screen off, the RAM under
; the OS switched on and everything but the variables in its place.
; ------------------------------------------------------------------
        opt h-
        icl '../gen/ram-labels.asm'
        org $A000
start   sei
        cld
        ldx #$FF
        txs
        lda #0
        tax
st_1    sta $0000,x
        sta $0100,x
        sta $0200,x
        sta $0300,x
        sta $0400,x
        sta $0500,x
        sta $0600,x
        sta $0700,x
        sta $0800,x
        sta $0900,x
        sta $0A00,x
        sta $0B00,x
        sta $0C00,x
        sta $0D00,x
        sta $0E00,x
        sta $0F00,x
        sta NT_A,x
        sta NT_A+$100,x
        sta NT_A+$200,x
        sta NT_A+$300,x
        sta NT_B,x
        sta NT_B+$100,x
        sta NT_B+$200,x
        sta NT_B+$300,x
        sta CPM,x
        sta CPF,x
        inx
        bne st_1
        lda #$20                ; $2000-$2FFF and the screens
        ldy #$10
        jsr fill
        lda #$40
        ldy #$40
        jsr fill
        ldx #63                 ; GTIA
        lda #0
st_2    sta $D000,x
        dex
        bpl st_2
        sta AUDCTL
        ldx #7
st_3    sta AUDF1,x
        dex
        bpl st_3
        lda #3
        sta SKCTL
        ; the left 8 NES pixels are hidden: missile 0, black as PF3
        lda #64
        sta $D004
        lda #1
        sta SIZEM
        lda #3
        sta GRAFM
        lda #$14                ; playfield before players, missiles as PF3
        sta PRIOR
        lda #>CHARS
        sta CHBASE
        ldx #$FF
        lda $D014
        and #$0E
        beq st_pal
        stx ntsc
        lda #64
        sta col_set
st_pal  stx obj_bank
        stx bg_bank
        stx chars_bank
        stx mirror
        stx hud_age
        stx band_dirty
        stx slips
        inc slips
        ldy #3
st_4    lda #$FF
        sta pot_rest,y
        sta pmlo,y
        sta pmlo+4,y
        dey
        bpl st_4
        lda #$80
        sta RDNMI
        lda #1
        sta ppu_inc
        sta stale
        lda #$FE                ; the music player starts itself
        sta mus_cmd
        lda #BANK_MUS
        sta mus_bk
        lda #$1F
        sta BANK_SWITCH_CTRL_REGS
        lda #3
        jsr set_mirroring
        ldx #$FC
        stx olow
        lda #<nmi
        sta $FFFA
        lda #>nmi
        sta $FFFB
        lda #<irq
        sta $FFFE
        lda #>irq
        sta $FFFF
        lda #$40
        sta IRQEN
        lda #$C0
        sta NMIEN
        lda #6
        sta ACTIVE_NES_BANK
        lda #>(NES_RESET-1)
        pha
        lda #<(NES_RESET-1)
        pha
        lda #6
        jmp prg_bank

; clear Y pages from page A on
fill    sta $01
        lda #0
        sta $00
fi_1    ldx #0
fi_2    sta ($00,x)
        inc $00
        bne fi_2
        inc $01
        dey
        bne fi_2
        rts
        .print 'start end ', *
