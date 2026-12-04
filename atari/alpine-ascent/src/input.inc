; Adapted from ../celeste/celeste.asm.
IN_U    = 1
IN_D    = 2
IN_L    = 4
IN_R    = 8
IN_J    = $10
IN_X    = $20
NOCLIK  = $02db

read_input:
        lda #0
        sta in_mask
        ; joystick 0 directions
        lda STICK0
        eor #15
        and #15
        ldx #0
        jsr in_src
        ; fire
        lda STRIG0
        jsr in_low_j
        ldx #1
        jsr in_src
        ; keyboard: every real key press arrives through the keyboard IRQ.
        ; Jump persists while its key is held; reserve keys pulse. W/A/S/D stay until
        ; the keyboard is idle or the opposite direction is pressed.
ri_kev:  ldy kb_tail
        cpy kb_head
        beq ri_kend
        lda kb_ring,y
        iny
        tya
        and #7
        sta kb_tail
        lda #0
        sta held_jump
        lda kb_ring-1,y
        and #$3f
        cmp #$25            ; M, one keyboard IRQ per physical press
        bne find_action
        lda music_enabled
        eor #1
        sta music_enabled
        jmp ri_kev
find_action:
        ldy #key_bits-key_codes-1
ri_kfind:
        cmp key_codes,y
        beq ri_kfound
        dey
        bpl ri_kfind
        bmi ri_kev
ri_kfound:
        lda key_bits,y
        cmp #IN_J
        bcs ri_kact
        lda kdir
        and key_clear,y
        ora key_bits,y
        sta kdir
        jmp ri_kev
ri_kact: cmp #IN_J
        bne ri_pulse
        sta held_jump
ri_pulse: ora kpulse
        sta kpulse
        jmp ri_kev
ri_kend: lda SKSTAT
        and #4
        beq ri_kheld
        lda #0
        sta kdir
        sta held_jump
ri_kheld:
        lda kdir
        ora held_jump
        ora kpulse
        ldx #0
        stx kpulse
        ldx #2
        jsr in_src
        ; SHIFT
        lda SKSTAT
        and #8
        jsr in_low_x
        ldx #3
        jsr in_src
        ; joystick 2 fire
        lda $0285
        jsr in_low_x
        ldx #4
        jsr in_src
        ; buttons 2/3 of a 2-button joystick (POT 0 / POT 1).  Wiring
        ; differs (Altirra reads high when pressed, Joy2B+ low), so a press
        ; is any change from the level the line had at startup.
        ldx #0
        jsr pot_button
        ldx #5
        jsr in_src
        ldx #1
        jsr pot_button
        ldx #6
        jsr in_src
        ; unpack
        ldy #5
ri_unp:  ldx #0
        lda in_mask
        and in_bit,y
        beq ri_u0
        inx
ri_u0:   txa
        sta btn_l,y
        dey
        bpl ri_unp
        rts
; A=0 when pressed -> A=IN_J / IN_X, else 0
; A = IN_X when POT line X differs from its resting level
pot_button:
        lda PADDL0,x
        cmp #128
        lda #0
        rol                 ; 1 = high
        ldy pot_rest,x
        bpl pb_known
        sta pot_rest,x      ; first read: this is the resting level
        lda #0
        rts
pb_known:
        cmp pot_rest,x
        beq in_none
        lda #IN_X
        rts
pot_rest: .byte $ff,$ff
in_low_j:
        bne in_none
        lda #IN_J
        rts
in_low_x:
        bne in_none
        lda #IN_X
        rts
in_none: lda #0
        rts
; merge source X's bits (A) unless it has not been released yet
in_src:  cmp #0
        bne in_s1
        lda #1
        sta in_armed,x
        rts
in_s1:   ldy in_armed,x
        beq in_s2
        ora in_mask
        sta in_mask
in_s2:   rts
held_jump: .byte 0
in_mask:  .byte 0
kdir:     .byte 0
kpulse:   .byte 0
in_armed: .byte 0,0,1,0,0,1,1
; keyboard IRQ: queue every real key press, then continue in the OS
VKEYBD  = $0208
kb_irq:  txa
        pha
        ldx kb_head
        lda KBCODE
        sta kb_ring,x
        inx
        txa
        and #7
        cmp kb_tail
        beq kb_full
        sta kb_head
kb_full: pla
        tax
        jmp (kb_os)
kb_os:    .word 0
kb_head:  .byte 0
kb_tail:  .byte 0
kb_ring: .res 8,0
install_kb:
        sei
        lda VKEYBD
        sta kb_os
        lda VKEYBD+1
        sta kb_os+1
        lda #<kb_irq
        sta VKEYBD
        lda #>kb_irq
        sta VKEYBD+1
        cli
        rts
; btn_l, btn_r, btn_u, btn_d, btn_j, btn_x are consecutive
in_bit:   .byte IN_L,IN_R,IN_U,IN_D,IN_J,IN_X
key_codes: .byte $2e,$3e,$3f,$3a,$08,$16,$0a,$21,$12
key_bits:  .byte IN_U,IN_D,IN_L,IN_R,IN_J,IN_J,IN_X,IN_X,IN_X
key_clear: .byte $ff^IN_D,$ff^IN_U,$ff^IN_R,$ff^IN_L

