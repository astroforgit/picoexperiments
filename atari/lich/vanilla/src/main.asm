; ------------------------------------------------------------------
; Start, main loop, interrupts and calls into the cartridge.
; ------------------------------------------------------------------
main    sei
        cld
        ldx #$ff
        txs
        lda #0
        sta NMIEN
        sta IRQEN
        sta DMACTL
        lda PORTB               ; RAM under the OS and BASIC
        and #$fe
        ora #$82
        sta PORTB
        lda #CARTOFF
        sta bank
        sta hwb
        sta CART+CARTOFF
        jsr clear_ram
        mwa #nmi $fffa
        mwa #irq $fffe
        lda #$ff
        sta next_btn
        sta modal_top
        sta pl_wpn
        sta mus_req
        sta pot_rest
        sta pot_rest+1
        lda #$7f
        sta in_armed            ; inputs count after a release
        ldx #3
mn_r    lda RANDOM
        sta rng,x
        dex
        bpl mn_r
        ora #1
        sta rng+3
        lda PAL
        and #$0e
        bne ma_ntsc
        lda #50
        ldx #<617
        bne ma_hz
ma_ntsc lda #BANK_PALN
        sta pals
        lda #$10
        sta hue
        lda #60
        ldx #<514
ma_hz   sta hz
        stx snd_add
        jsr sound_init
        jsr make_squares
        jsr video_init
        lda #$40
        sta NMIEN
        cli
        lda #200
        sta fade_p
        lda #0
        sta state
        jsr swap_title

main_loop
        lda ticks
        beq main_loop
        dec ticks
        jsr map_check
        jsr game_update
        jsr game_draw
        jmp main_loop

; wait for the next 30 Hz tick without drawing
flip    lda ticks
        beq flip
        dec ticks
        jmp recolor

clear_ram
        lda #0
        tay
        tax
cr_zp   sta $00,x
        inx
        cpx #bank
        bne cr_zp
        ldx #$02
cr_lo   stx cr_p+2
cr_p    sta $0200,y
        iny
        bne cr_p
        inx
        cpx #$20
        bne cr_lo
        ldx #>ENTS
        ldy #<ENTS
cr_hi   stx cr_h+2
cr_h    sta $a000,y
        iny
        bne cr_h
        inx
        cpx #>SETU
        bne cr_nf
        ldx #>SCR1              ; (the letters stay)
cr_nf   cpx #$a0
        bne cr_hi
        ldx #$c0
cr_g    stx cr_q+2
cr_q    sta $c000,y
        iny
        bne cr_q
        inx
        cpx #$c9                ; $c900-$cfff, $fd00-: sounds
        bne cr_g2
        ldx #$d8
cr_g2   cpx #$fd
        bne cr_g
        ldx #NENT               ; map code -> entity id, the first match wins
an_l    ldy m_code,x
        txa
        sta anim_id,y
        dex
        bne an_l
        rts

; ---------------------------------------------------------- calls into the cartridge
; jsr far, dta a(routine), bank - in the stubs of gen/stubs.asm.  Registers and flags go
; through both ways.  The interrupt plays the music out of a bank of its own; hwb tells
; it which one to bring back, so every switch writes hwb first.
far     sta fa
        stx fxr
        sty fyr
        pla
        sta fpt
        pla
        sta fpt+1
        lda bank
        pha
        ldy #1
        lda (fpt),y
        sta fj
        iny
        lda (fpt),y
        sta fj+1
        iny
        lda (fpt),y
        tax
        stx bank
        stx hwb
        sta CART,x
        lda fa
        ldx fxr
        ldy fyr
        jsr fj_go
        php
        sta fa
        pla
        sta fps
        pla
        stx fxr
        tax
        stx bank
        stx hwb
        sta CART,x
        ldx fxr
        lda fps
        pha
        lda fa
        plp
        rts
fj_go   jmp (fj)

; the cartridge bank of the running code is back (keeps A)
bank_back
        ldx bank
        stx hwb
        sta CART,x
        rts

; routine X (OV_...) of the missions: see the jump tables of quest.asm and people.asm
OV_ROOMS = 0
OV_CAST = 3
OV_JUNK = 6
OV_TILE = 9
OV_FIX = 12
OV_BUMP = $80
OV_GATE = $83
OV_PICK = $86
OV_MAGE = $89
OV_TURN = $8c
OV_DOWN = $8f
OV_KISS = $92
OV_STAIRS = $95
ovl     txa
        and #$7f
        cpx #$80
        bcc ovl_q
        sta ov_p+3
ov_p    jsr far
        dta a($a000),BANK_P     ; (ov2_tab and ov_tab: tools/build.py checks)
ovl_q   sta ov_r+3
ov_r    jsr far
        dta a($a000),BANK_Q

; ---------------------------------------------------------- interrupts
; The next line gets its letters, and its colours when they are others (bit 0 of dl_ch, which
; CHBASE does not mind).  ANTIC 4 leaves the processor about 50 cycles of a line, so all that
; must be in time lies ready in page zero, and who called is asked afterwards.
nmi     pha
        lda dl_ch
        sta WSYNC
        sta CHBASE
        lsr
        bcc nmi_1
        lda dl_c2
        sta COLPF2
        lda dl_c1
        sta COLPF1
        lda dl_c0
        sta COLPF0
        lda dl_c3
        sta COLPF3
nmi_1   bit NMIST
        bpl nmi_vbi
        txa
        pha
        jsr dli_next
        pla
        tax
        pla
irq     rti
; make the next entry ready; the scrolled part ends with two blank lines, which leave time for it
dli_next
        ldx dl_i
        inc dl_i
        lda dt_ch,x
        sta dl_ch
        lsr
        bcc dn_r
        lda dt_c0,x
        sta dl_c0
        lda dt_c1,x
        sta dl_c1
        lda dt_c2,x
        sta dl_c2
        lda dt_c3,x
        sta dl_c3
dn_r    rts
nmi_vbi txa
        pha
        tya
        pha
        cld
        sta NMIRES
        inc rtclok
        jsr video_vbi
        ; 30 Hz game ticks
        lda tick_acc
        clc
        adc #30
        cmp hz
        bcc vbi_nt
        sbc hz
        ldx ticks               ; at most two ticks of backlog
        cpx #2
        bcs vbi_nt
        inc ticks
vbi_nt  sta tick_acc
        jsr joy_vbi
        jsr sound_tick
        lda #BANK_MUS           ; the music: src/music.asm
        sta CART+BANK_MUS
        jsr MUSBANK
        ldx hwb
        sta CART,x
        pla
        tay
        pla
        tax
        pla
        rti
; A picture may take longer than a short push of the joystick, so every vertical blank looks at it
; and keeps a push that begins; read_buttons gets it even when the stick is at rest again.
joy_vbi lda PORTA
        eor #15
        and #15
        beq jv_1
        ldy j_cur
        bne jv_1
        sta j_edge
jv_1    sta j_cur
        lda TRIG0
        eor #1
        beq jv_2
        ldy j_fcur
        bne jv_2
        sta j_fedge
jv_2    sta j_fcur
        lda CONSOL              ; SELECT or TAB: the map (src/map.asm)
        and #2
        beq jv_3
        lda SKSTAT
        and #4
        bne jv_4
        lda KBCODE
        and #$3f
        eor #$2c
        bne jv_4
jv_3    ldy map_h               ; (once for every push)
        bne jv_r
        lda #1
        sta map_req
        bne jv_5
jv_4    lda #0
jv_5    sta map_h
jv_r    rts
map_h   dta 0
map_req dta 0
; -> tmp: the buttons held or pushed since the last call.  First what is held, then what is new:
; the other way round an interrupt in between would make two pushes of one.
joy_get lda j_fcur
        sta j_f
        lda j_cur
        ldy #0
        ldx j_edge
        sty j_edge
        cpx #0
        beq jg_2
        sty in_cnt              ; (a new push, even if the release before it was not seen)
        sty in_cnt+1
        sty in_cnt+2
        sty in_cnt+3
        cmp #0
        bne jg_2
        txa
jg_2    tax
        lda stick_bits,x
        sta tmp
        lda j_fedge
        sty j_fedge
        beq jg_4
        sty in_cnt+5
jg_4    ora j_f
        beq jg_5
        lda #$20
        ora tmp
        sta tmp
jg_5    rts
j_f     dta 0
j_cur   dta 0
j_edge  dta 0
j_fcur  dta 0
j_fedge dta 0
