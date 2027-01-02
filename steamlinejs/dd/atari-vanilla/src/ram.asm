; ------------------------------------------------------------------
; The resident part: interrupts, bank switching, the game's clock and the
; services its code calls. Everything else runs in the cartridge window.
;
; The NES game's NMI handler is not an interrupt here. The main program calls
; it where the original waited for the next frame (idle_spin, wait_vblank,
; delay), so game ticks and drawing never run into each other. The vertical
; blank only counts the time, plays sound, reads the controls and shows a
; finished picture.
; ------------------------------------------------------------------
        opt h+
        icl 'defs.asm'
        icl '../../atari-full/gen/vector-table.asm'

; ---- select bank A; the vertical blank returns to hwb
setb    sta hwb
        sta sb_1+1
sb_1    sta CART
        rts

; the game's PRG bank A: its upper half comes into the window
prg_bank
        and #7
        asl
        adc #PRG_HIGH
        bne setb

; ---- interrupts
nmi     pha                     ; (on the stack: one can interrupt another)
        bit NMIST
        bpl vbi
        txa
        pha
        ldx dlik                ; 32 cycles up to WSYNC: a full line leaves about 45,
        lda CPF,x               ; and a slow instruction may still have to end. Later
        sta WSYNC               ; than that, the colours come one line too low
        sta COLPF0
        lda CPF+64,x
        sta COLPF0+1
        lda CPF+128,x
        sta COLPF0+2
        lda CPM,x
        sta COLPM0
        lda CPM+64,x
        sta COLPM0+1
        lda CPM+128,x
        sta COLPM0+2
        lda CPM+192,x
        sta COLPM0+3
        inc dlik
        pla
        tax
        pla
        rti

vbi     txa
        pha
        tya
        pha
        cld
        sta NMIST
        inc vframe
        bne vb_1
        inc vframe+1
vb_1    ldx back                ; the screen on show is the other one
        lda pending
        beq vb_2
        txa
        eor #1
        sta back
        lda #0
        sta pending
        sta stale
        lda vb_pm,x
        sta PMBASE
        sta DLISTH
        lda #0
        sta DLISTL
        lda hscr,x
        sta HSCROL
        txa
        asl
        asl
        tay
        ldx #0
vb_h    lda hpos,y
        sta HPOSP0,x
        iny
        inx
        cpx #4
        bne vb_h
vb_2    lda back
        eor #1
        lsr
        ror
        ror
        ror
        sta dlik
        tay
        lda CPF,y
        sta COLPF0
        lda CPF+64,y
        sta COLPF0+1
        lda CPF+128,y
        sta COLPF0+2
        lda CPM,y
        sta COLPM0
        lda CPM+64,y
        sta COLPM0+1
        lda CPM+128,y
        sta COLPM0+2
        lda CPM+192,y
        sta COLPM0+3
        inc dlik
        lda PPU_MASK_STATE      ; the picture is off while a level loads
        and #8
        bne vb_on
        lda #1
        sta stale
vb_on   ldx #0
        lda stale
        bne vb_dm
        ldx #$39                ; narrow, display list, players, single lines
vb_dm   stx DMACTL
        cpx #0
        bne vb_gr
        stx GRAFP0
        stx GRAFP0+1
        stx GRAFP0+2
        stx GRAFP0+3
        beq vb_g2
vb_gr   ldx #2
vb_g2   stx GRACTL
        ; the clock: 60 ticks a second
        ldx #1
        lda ntsc
        bne vb_t
        dec tick_ph
        bpl vb_t
        lda #4
        sta tick_ph
        inx
vb_t    txa
        clc
        adc owed
        cmp #9
        bcc vb_t1
        inc slips
        lda #8
vb_t1   sta owed
        jsr SYS_VBLANK_CALL
        jsr sound_vbi
        lda hwb
        sta vb_b+1
vb_b    sta CART
        pla
        tay
        pla
        tax
        pla
        rti
vb_pm   dta >PM0,>PM0+8

SYS_VBLANK_CALL
        sta CART+BANK_SYS
        jmp SYS_VBLANK

; the song's player lives in the same bank as its data
sound_vbi
        sta CART+BANK_SFX
        jsr SFX_VBLANK
        ldx mus_bk
        sta CART,x
        jmp MUS_VBLANK

irq     pha
        lda IRQST
        and #$40
        bne irq_x               ; not the keyboard
        sta IRQEN
        lda #$40
        sta IRQEN
        txa
        pha
        ldx kb_head
        lda KBCODE
        sta kb_ring,x
        inx
        txa
        and #7
        cmp kb_tail
        beq irq_f
        sta kb_head
irq_f   pla
        tax
irq_x   pla
        rti

; ---- the game's NMI handler, called like an interrupt
run_nmi bit nmi_on
        bpl rn_x
        lda $0100
        and #$C0
        beq rn_x                ; its wait loop only
        lda #>rn_x
        pha
        lda #<rn_x
        pha
        php
        jmp NES_NMI
rn_x    rts

; CPX $E3 / BEQ *: the ring of tiles for the video memory is full. Its reader
; is the NMI handler. All registers are kept
ring_wait
        cpx $E3
        beq rw_1
        rts
rw_1    pha
        stx rw_x
        sty rw_y
rw_2    jsr run_nmi
        ldx rw_x
        cpx $E3
        beq rw_2
        ldy rw_y
        pla
        cpx $E3
        rts
rw_x    dta 0
rw_y    dta 0

; wait until the television owes us a tick, and take it
pace    cli                     ; the keyboard
pa_1    lda owed
        beq pa_1
        dec owed
        inc since
        inc hud_age             ; (the game clears it where it splits the screen)
        bne pa_2
        dec hud_age
pa_2    rts

; ---- FC80: wait for the next NMI (nothing happens in it)
wait_vblank
        pha
        stx wv_x
        sty wv_y
        lda #1
        sta draw_ok
        lda $0100               ; 0 meanwhile, as in the original: the
        pha                     ; controls look at it
        lda #0
        sta $0100
        jsr pace
        pla
        sta $0100
        jsr picture
        ldx wv_x
        ldy wv_y
        pla
        rts

; ---- LDA $0107 / BNE: until the NMI handler has done its work. X, Y kept
idle_spin
        stx wv_x
        sty wv_y
is_1    jsr pace
        jsr run_nmi
        lda $0107
        bne is_1
        jsr picture
        ; the next pass of the game's main loop builds the sprites when
        ; $0502 has become even: shall they be drawn?
        lda $0502
        lsr
        bcc is_2
        ldx #0
        lda pending
        bne is_no
        lda owed
        cmp #2
        bcc is_yes
        lda since
        cmp #6
        bcc is_no
is_yes  inx
is_no   stx draw_ok
is_2    ldx wv_x
        ldy wv_y
        lda $0107
        rts

; ---- FE1F: the original counted Y * 1791 cycles; A kept, X = Y = 0
delay   cpy #16
        bcc de_x                ; waiting for the status line's split
        pha
        lda #1
        sta draw_ok
de_1    lda dl_acc
        clc
        adc #15                 ; of 249 per tick
        sta dl_acc
        bcc de_2
        tya
        pha
        jsr pace
        jsr run_nmi
        jsr picture
        pla
        tay
de_2    dey
        bne de_1
        pla
de_x    ldx #0
        ldy #0
        rts

; ---- START pauses the game, and a still picture looks like a crash: PAUSE
; instead of TIME and its number (the original shows nothing)
pause_sign
        sta pause_on
        lda VMADDL
        pha
        lda VMADDH
        pha
        lda pw_val
        pha
        ldy hud_nt
        lda nt_page4,y
        ora #3
        sta pz_ld+2
        tya
        asl
        asl
        ora #$23
        sta VMADDH
        ldx #7
        lda pause_on
        beq pz_1
pz_ld   lda $FF6D,x
        sta pz_old,x
        dex
        bpl pz_ld
pz_1    lda pz_old
        cmp #$E3                ; no T of TIME: no status lines here
        bne pz_x
        ldx #7
pz_2    stx pz_i
        txa
        clc
        adc #$6D
        sta VMADDL
        lda pz_old,x
        ldy pause_on
        beq *+5
        lda pz_text,x
        sta pw_val
        jsr ppu_store
        ldx pz_i
        dex
        bpl pz_2
        lda pause_on
        bne pz_x
        sta pz_old
pz_x    pla
        sta pw_val
        pla
        sta VMADDH
        pla
        sta VMADDL
        rts
pause_on dta 0
pz_i    dta 0
pz_old  dta 0,0,0,0,0,0,0,0
pz_text dta 0,$DF,$D0,$E4,$E2,$D4,0,0

; ---- draw a picture if there is something new
picture lda paused
        cmp pause_on
        beq *+5
        jsr pause_sign
        lda pending
        bne pi_x
        lda PPU_MASK_STATE
        and #8
        beq pi_x
        lda built
        bne pi_go
        lda since               ; only the background: when there is time
        cmp #3
        bcc pi_x
        cmp #8
        bcs pi_1
        lda owed
        cmp #2
        bcs pi_x
pi_1    lda any_dirty
        ora pal_dirty
        ora stale
        bne pi_go
        lda lat_x
        cmp pi_sx
        bne pi_go
        lda lat_y
        cmp pi_sy
        beq pi_x
pi_go   lda #0
        sta built
        sta since
        lda lat_x
        sta pi_sx
        lda lat_y
        sta pi_sy
        lda hwb
        pha
        lda #BANK_SYS
        jsr setb
        jsr SYS_RENDER
        pla
        jmp setb
pi_x    rts
pi_sx   dta 0
pi_sy   dta 0

; from the renderer: call XY in bank A, then back to BANK_SYS
callb   stx cb_1+1
        sty cb_1+2
        jsr setb
cb_1    jsr $A000
        lda #BANK_SYS
        jmp setb

; ---- F8B3: the sprites of object $49
; A blow lasts 1 to 7 ticks, a picture takes 6 to 8. So that none gets lost,
; the first pose that came after the last picture is the one drawn, even if
; the figure has left it
metasprite
        ldx $49
        lda $A2,x
        ldy draw_ok
        beq ms_miss
        sta ms_pose
        lda miss_g,x
        clc
        sbc $9A,x               ; of the same figure? (number + 1)
        bne ms_1
        lda miss_p,x
        sta ms_pose
ms_1    lda ms_pose
        sta shown_p,x
        ldy $9A,x
        lda meta_bank,y
        jsr setb
        jsr META_BUILD
        ldx $49
        lda #0
        sta miss_g,x
ms_x    lda #6
        sta ACTIVE_NES_BANK
        jmp prg_bank
ms_miss ldy miss_g,x
        bne ms_x
        cmp shown_p,x
        beq ms_x
        sta miss_p,x
        ldy $9A,x
        iny
        tya
        sta miss_g,x
        bne ms_x
meta_bank
        icl '../gen/meta-banks.asm'

; ---- E8ED: hide the sprites left from the last build
hide_rest
        lda draw_ok
        beq hr_x
        lda #$F0
        ldx $0503
        bne hr_2
hr_1    sta $0200,x
        dex
        dex
        dex
        dex
hr_2    cpx olow
        beq hr_3
        bcs hr_1
hr_3    lda $0503
        sta olow
        lda #1
        sta built
hr_x    rts

; ---- E903: hide all
hide_all
        ldx #0
        ldy #4                  ; no object
ha_1    lda #$F0
        sta $0200,x
        tya
        sta SPOBJ,x
        inx
        inx
        inx
        inx
        bne ha_1
        lda #$FC
        sta olow
        rts

; ---- EC93: a sound command in A; X and Y are kept
sound_command
        cmp #$EE
        beq sc_x
        pha
        sta $0500
        stx rw_x
        sty rw_y
        lda hwb
        sta sc_b+1
        lda #BANK_SFX
        jsr setb
        lda $0500
        jsr SFX_COMMAND
sc_b    lda #0
        jsr setb
        ldx rw_x
        ldy rw_y
        pla
sc_x    rts

; ---- reading the lower half of the game's bank: it is not in the window
; A = (zp),y; X, Y and the carry are kept, N and Z set
        .macro far_z
        lda $:1+1
        and #$E0
        eor #$80
        bne fd_:1
        lda hwb
        eor #PRG_HIGH+12        ; bank 6 is in RAM
        beq fd_:1
        stx fa_x
        ldx hwb
        dex
        stx hwb
        sta CART,x
        lda $:1+1
        ora #$20
        sta $:1+1
        lda ($:1),y
        pha
        lda $:1+1
        and #$DF
        sta $:1+1
        inx
        stx hwb
        sta CART,x
        ldx fa_x
        pla
        rts
fd_:1   lda ($:1),y
        rts
        .endm
; A = :1,x or :1,y for :1 = $8000-$8003
        .macro far_a
        stx fa_x
        lda hwb
        eor #PRG_HIGH+12
        beq fb_:1_:2
        ldx hwb
        dex
        stx hwb
        sta CART,x
        ldx fa_x
        lda $:1+$2000,:2
        pha
        inc hwb
        ldx hwb
        sta CART,x
        ldx fa_x
        pla
        rts
fb_:1_:2 lda $:1,:2
        rts
        .endm
fa_x    dta 0
fa_t    dta 0
far_06z far_z 06
far_21z far_z 21
far_23z far_z 23
        icl 'services.asm'
        .print 'code 1 end ', *
        ert * > $1800

        org RELOC_END+1
        icl 'ppu.asm'
        .print 'code 2 end ', *
        ert * > CHARS

        org CHARS
        .ds $200
; ---- in the place of 36 unrolled writes: Y + 1 bytes from $0528,x into the
; video memory. Most of them (the status lines) do not change anything
        org $CC0C
        iny
        sty fl_n
        lda inc_bit
        bne fl_slow
        tya
        clc
        adc VMADDL
        bcs fl_slow
        cmp #$C1
        bcc fl_tile
        lda VMADDH
        and #3
        cmp #3
        beq fl_slow             ; attributes
fl_tile
        lda VMADDH
        and #$30
        cmp #$20
        bne fl_slow
        lda VMADDH
        lsr
        lsr
        and #3
        tay
        lda VMADDH
        and #3
        ora nt_page4,y
        sta fl_2+2
        ldy VMADDL
fl_1    lda $0528,x
fl_2    cmp $FF00,y
        bne fl_new
fl_3    inx
        iny
        dec fl_n
        bne fl_1
        sty VMADDL
        stx $E3
        jmp $CBA4
fl_new  sta pw_val
        stx fa_x
        sty VMADDL
        jsr ppu_store
        ldx fa_x
        ldy VMADDL
        jmp fl_3
fl_slow lda $0528,x
        jsr ppu_w_a
        inx
        dec fl_n
        bne fl_slow
        stx $E3
        jmp $CBA4
fl_n    dta 0
        ert * > $CD16
; ---- FEEE: the game's bank switch
        org $FEEE
        cmp ACTIVE_NES_BANK
        beq fe_x
        sta ACTIVE_NES_BANK
        and #7
        asl
        adc #PRG_HIGH
        sta hwb
        sta fe_1+1
fe_1    sta CART
fe_x    lda PPU_CONTROL_STATE
        rts
        ert * > $FF16
; ---- in the place of the original metasprite routine
        org $F8B6
        icl '../gen/far-sites.asm'
far_8000x far_a 8000 x
far_8001x far_a 8001 x
far_8002x far_a 8002 x
far_8003x far_a 8003 x
far_8000y far_a 8000 y
far_8001y far_a 8001 y
        .print 'code 3 end ', *
        ert * > $FA84
