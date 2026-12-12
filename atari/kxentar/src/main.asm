; Knights of Xentar - Atari XL/XE + VBXE, MegaCart 4MB
;
; Copied to RAM by src/boot.asm.  The OS ROM is off: we own the NMI and
; IRQ vectors.  $7000-$7FFF is the MEMAC window into VBXE memory and
; $8000-$BFFF the cartridge window.

        icl 'equ.asm'

        org $0800
start   sei
        cld
        ldx #$ff
        txs
        lda #0
        sta NMIEN
        sta IRQEN
        sta DMACTL
        sta COLBK
        sta frames
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #<start
        sta $fffc
        lda #>start
        sta $fffd
        lda #3                  ; POKEY: keyboard scan on
        sta SKCTL
        lda #$40                ; VBI only
        sta NMIEN
        jsr detect
        bcs have_vbxe
        jmp no_vbxe
have_vbxe
        jsr setup_xdl
        jsr h_svin              ; the OS's pages from the loader (disk saves)
        ldx #<pal_def
        lda #>pal_def
        jsr set_pal16
        lda #<V_FONT
        sta va0
        lda #>V_FONT
        sta va1
        lda #^V_FONT
        sta va2
        ldx #<A_FONT
        lda #>A_FONT
        jsr vload
        lda #<V_PFONT
        sta va0
        lda #>V_PFONT
        sta va1
        lda #^V_PFONT
        sta va2
        ldx #<A_PFONT
        lda #>A_PFONT
        jsr vload
        lda #0
        sta gpage
        jsr h_74                ; clear the screen
        lda #0
        sta blp
        sta blp+1
        sta map_ok
        sta map_seq
        lda #$a5
        sta rseed
        sta rseed+1
        cli                     ; (only the sound effects' timer IRQ)
        jmp vm_init

wait_frame
        lda frames
wait_frame_w
        cmp frames
        beq wait_frame_w
        rts

nmi     bit NMIST
        bvc nmi_x               ; not the vertical blank
        sta NMIRES
        inc frames
        pha                     ; the PC's fast timer tick (scripts
        lda G_BASE+$1442        ; count 8 ticks per gold / HP step):
        clc                     ; 8 a frame
        adc #8
        sta G_BASE+$1442
        bcc *+5
        inc G_BASE+$1443
        pla
nmi_x   rti

; No VBXE: show a red screen (the OS is off, so no text).
no_vbxe lda #$34
        sta COLBK
        jmp *

        icl 'vbxe.asm'
        icl 'vm.asm'
        icl 'gfx.asm'
        icl 'text.asm'
        icl 'hosts.asm'
        icl 'input.asm'
        icl 'page.asm'
        icl 'dialog.asm'
        icl 'namein.asm'
        icl 'map.asm'
        icl 'view.asm'
        icl 'far.asm'
        icl 'mem.asm'
        icl 'sfx.asm'
        icl '../gen/vmops.asm'
        icl '../gen/hosts.asm'
        icl '../gen/assets.asm'
        .print "program end: ", *
        .if * > SEQBUF
        .error "program overlaps SEQBUF"
        .endif

; ------------------------------------------------------------ KZ decoder
        org $fc00               ; (RAM under the OS, above the call frames)
        icl 'kz.asm'
        .print "kz decoder end: ", *
        .if * > $fffa
        .error "kz decoder too big"
        .endif

; ------------------------------------------------------------ overlay 0
        org $8000
        icl 'panel.asm'
        icl 'hosts2.asm'
        icl 'popup.asm'
        icl 'battle.asm'
        icl 'items.asm'
        icl 'shop.asm'
        icl 'ptext.asm'
        icl 'save.asm'
        .if * > $BF00
        .error "overlay 0 too big"
        .endif

        org $8000               ; overlay 1: battles
        icl 'bfield.asm'
        icl 'bengine.asm'
        icl 'scroll.asm'
        .if * > $BF00
        .error "overlay 1 too big"
        .endif


        run start
