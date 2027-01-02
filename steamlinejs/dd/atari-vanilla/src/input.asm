; ------------------------------------------------------------------
; controls -> NES pad bits (A B Select Start Up Down Left Right)
; Player 1: joystick 0; fire = B (punch). A (kick): SHIFT, any key, the
; second/third button of a 2-button joystick (Joy2B+, POT 0/1) and, in
; one-player games, joystick 1's fire. Both = jump.
; Player 2 (two-player games, $30 = 2): joystick 1, fire = B, POT 2/3 = A.
; START = Start (Select on the intro), SELECT = Select.
; A source counts once it has been seen released (Altirra holds a console
; key while booting; an unused POT line may read as pressed). A POT button
; is a change from the level the line had once the first scans finished.
; ------------------------------------------------------------------
read_input
        ldx #3
ri_p    lda POT0,x
        sta pot_val,x
        dex
        bpl ri_p
        sta POTGO
        lda PORTA
        and #$0F
        tax
        lda stick_tab,x
        sta ri_b
        lda PORTA
        lsr
        lsr
        lsr
        lsr
        tax
        lda stick_tab,x
        sta ri_b2
        ; player 1 fire = B
        lda TRIG0
        cmp #1                  ; C = 0 when pressed
        ldx #0
        jsr src_chk
        bcc ri_1
        lda ri_b
        ora #$40
        sta ri_b
ri_1    ; player 1 A
        lda SKSTAT
        and #8                  ; SHIFT
        cmp #1
        ldx #1
        jsr src_chk
        bcs ri_a1
        ldx #0
        jsr pot_btn
        ldx #3
        jsr src_chk
        bcs ri_a1
        ldx #1
        jsr pot_btn
        ldx #4
        jsr src_chk
        bcs ri_a1
        lda $30
        cmp #2
        beq ri_2                ; two players: joystick 1 belongs to player 2
        lda TRIG1
        cmp #1
        ldx #5
        jsr src_chk
        bcc ri_2
ri_a1   lda ri_b
        ora #$80
        sta ri_b
ri_2    ; player 2
        lda $30
        cmp #2
        beq ri_p2
        lda #0
        sta ri_b2
        beq ri_con
ri_p2   lda TRIG1
        cmp #1
        ldx #5
        jsr src_chk
        bcc ri_3
        lda ri_b2
        ora #$40
        sta ri_b2
ri_3    ldx #2
        jsr pot_btn
        ldx #6
        jsr src_chk
        bcs ri_a2
        ldx #3
        jsr pot_btn
        ldx #7
        jsr src_chk
        bcc ri_con
ri_a2   lda ri_b2
        ora #$80
        sta ri_b2
ri_con  jsr kb_read             ; W/A/S/D, punch/kick keys, RETURN
        ora ri_b
        sta ri_b
        lda CONSOL
        lsr
        bcs ri_c3
        tax
        ldy #$10                ; START = Start ...
        lda $0100
        cmp #$80
        bne ri_s
        ldy #$20                ; ... but Select on the intro, which only takes Select
ri_s    tya
        ora ri_b
        sta ri_b
        txa
ri_c3   lsr
        bcs ri_c4
        lda ri_b
        ora #$20
        sta ri_b
ri_c4   jsr title_input
        lda ri_b
        sta nes_buttons
        lda ri_b2
        sta nes_buttons2
        rts

; On the title screen and the mode menu (background CHR bank 27) the
; joystick works too: fire opens the menu (Select, which the intro wants)
; and starts the game on the menu (Start); up/down move the menu heart
; (Select). Short pulses, so that one press does one thing.
title_input
        lda PORTA
        and #$0F
        tax
        lda TRIG0
        bne ti_rel
        lda ti_fire
        bne ti_dir              ; still held
        lda #1
        sta ti_fire
        lda #3
        sta ti_pulse_f
        bne ti_dir
ti_rel  lda #0
        sta ti_fire
ti_dir  lda stick_tab,x
        and #$0C                ; up/down
        beq ti_drel
        ldx ti_ud
        bne ti_out
        sta ti_ud
        lda #3
        sta ti_pulse_s
        bne ti_out
ti_drel sta ti_ud
ti_out  lda bg_bank
        cmp #TITLE_BANK
        bne ti_clear
        lda ri_b
        and #$B0                ; no punch or walking on these screens
        sta ri_b
        lda $0100
        cmp #$80
        bne ti_fp
        lda ri_b                ; the intro only takes Select: Start -> Select
        and #$10
        beq ti_fp
        lda ri_b
        eor #$30
        sta ri_b
ti_fp
        lda ti_pulse_f
        beq ti_s
        dec ti_pulse_f
        ldx #$10                ; menu: Start
        lda $0100
        cmp #$80
        bne ti_f
        ldx #$20                ; intro: Select
ti_f    txa
        ora ri_b
        sta ri_b
ti_s    lda ti_pulse_s
        beq ti_rts
        dec ti_pulse_s
        lda $0100
        cmp #$80
        beq ti_rts              ; on the intro only fire/START open the menu
        lda ri_b
        ora #$20
        sta ri_b
ti_rts  rts
ti_clear
        lda #0
        sta ti_pulse_f
        sta ti_pulse_s
        rts

; ------------------------------------------------------------------
; keyboard, as in the Celeste port: the keyboard IRQ queues every press.
; W/A/S/D stay held until the keyboard is idle or the opposite direction
; is pressed; punch (O Z C N), kick (P X V SPACE) and Start (RETURN)
; give a short press. SHIFT, held, is kick (read above).
; ------------------------------------------------------------------
; A = NES bits from the keyboard
kb_read
kr_ev   ldy kb_tail
        cpy kb_head
        beq kr_end
        lda kb_ring,y
        iny
        tya
        and #7
        sta kb_tail
        lda kb_ring-1,y
        and #$3F
        cmp #$25                ; M: music off and on
        bne kr_k
        lda music_off
        eor #1
        sta music_off
        jmp kr_ev
kr_k    ldx #key_bits-key_codes-1
kr_f    cmp key_codes,x
        beq kr_found
        dex
        bpl kr_f
        bmi kr_ev
kr_found
        cpx #4
        bcs kr_act
        lda kdir                ; a direction: held
        and key_clear,x
        ora key_bits,x
        sta kdir
        jmp kr_ev
kr_act  lda key_bits,x          ; an action: a short press
        ora kpulse
        sta kpulse
        lda #4
        sta kpulse_t
        jmp kr_ev
kr_end  lda SKSTAT
        and #4
        beq kr_held
        lda #0                  ; keyboard idle: directions released
        sta kdir
kr_held lda kpulse_t
        beq kr_np
        dec kpulse_t
        lda kdir
        ora kpulse
        rts
kr_np   sta kpulse
        lda kdir
        rts
; W S A D, then punch O Z C N, kick P X V SPACE, Start RETURN
key_codes dta $2E,$3E,$3F,$3A, $08,$17,$12,$23, $0A,$16,$10,$21, $0C
key_bits  dta $08,$04,$02,$01, $40,$40,$40,$40, $80,$80,$80,$80, $10
key_clear dta $FF^$04,$FF^$08,$FF^$01,$FF^$02

; C = 0: source X pressed (raw). Returns C = 1 when pressed and the source
; has been seen released before.
src_chk bcc sc_down
        lda bitmask,x           ; released: arm it
        ora src_armed
        sta src_armed
        clc
        rts
sc_down lda bitmask,x
        and src_armed
        cmp #1                  ; C = armed
        rts

; C = 0 when POT line X differs from its resting level
pot_btn lda vframe+1
        bne pt_go
        lda vframe
        cmp #30
        bcc pt_no
pt_go   lda pot_val,x
        cmp #128
        lda #0
        rol                     ; 1 = high
        ldy pot_rest,x
        bpl pt_k
        sta pot_rest,x          ; first read: the resting level
pt_no   sec
        rts
pt_k    cmp pot_rest,x
        beq pt_no
        clc
        rts

; PORTA nibble (0 = pressed: up, down, left, right) -> NES U=8 D=4 L=2 R=1
stick_tab
        dta $0f,$07,$0b,$03,$0d,$05,$09,$01,$0e,$06,$0a,$02,$0c,$04,$08,$00
