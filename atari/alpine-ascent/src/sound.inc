; Piraci RMT arrangement from atari-sound and cartridge SFX on POKEY.
SKCTL   = $d20f

snd_addl: .byte 0
snd_addh: .byte 2


sound_init:
        lda snd_add
        sta snd_addl
        lda #0
        sta AUDCTL
        ldx #7
si_clr:  sta AUDF1,x
        dex
        bpl si_clr
        lda #3
        sta SKCTL
        ldx #3
        lda #0
si_ch:   sta ch_on,x
        sta ch_pitch,x
        dex
        bpl si_ch
        sta music_on
        rts

 ; Advance the library's PMS register stream at 50 Hz on either system.
; A gameplay effect overrides voice four only while that effect is audible.
sound_tick:
        lda mus_req
        cmp #$ff
        beq music_pace
        tax
        lda #$ff
        sta mus_req
        jsr select_entry
        lda #1
        sta music_on
        lda hz
        sec
        sbc #50
        sta music_clock
music_pace:
        lda music_on
        beq mix_music
        lda music_clock
        clc
        adc #50
        cmp hz
        bcc save_clock
        sbc hz
        sta music_clock
        jsr music_tick
        jmp mix_music
save_clock:
        sta music_clock
mix_music:
        lda music_enabled
        beq mute_music
        ldx #5
write_music:
        lda music_regs,x
        sta AUDF1,x
        dex
        bpl write_music
        lda music_regs+8
        sta AUDCTL
        jmp sound_effect
mute_music:
        lda #0
        sta AUDC1
        sta AUDC1+2
        sta AUDC1+4
        sta AUDCTL
sound_effect:
        lda sfx_req
        cmp #$ff
        beq advance_effect
        ldx #$ff
        stx sfx_req
        ldx #3
        jsr chan_start
advance_effect:
        ldx #3
        lda ch_on,x
        beq restore_voice
        jsr chan_advance
        lda ch_on,x
        beq restore_voice
        lda ch_vol,x
        beq restore_voice
        jsr chan_output
        jmp sound_done
restore_voice:
        lda music_enabled
        bne restore_music_voice
        lda #0
        sta AUDC1+6
        beq sound_done
restore_music_voice:
        lda music_regs+6
        sta AUDF1+6
        lda music_regs+7
        sta AUDC1+6
sound_done:
        inc snd_frame
        rts

select_entry:
        stx music_entry
        lda music_lo,x
        sta music_ptr
        lda music_hi,x
        sta music_ptr+1
        lda #0
        sta music_delay
        rts
music_byte:
        ldy #0
        lda (music_ptr),y
        inc music_ptr
        bne :+
        inc music_ptr+1
:       ora #0
        rts
music_tick:
        lda music_delay
        beq music_record
        dec music_delay
        rts
music_record:
        jsr music_byte
        bne music_event
        ldx music_entry
        lda music_next,x       ; both Alpine Ascent themes loop
        tax
        jsr select_entry
        jmp music_record
music_event:
        sec
        sbc #1
        sta music_delay
        jsr music_byte
        sta music_mask
        jsr music_byte
        sta music_mask+1
        ldx #0
decode_mask:
        lsr music_mask+1
        ror music_mask
        bcc next_reg
        jsr music_byte
        sta music_regs,x
next_reg:
        inx
        cpx #9
        bne decode_mask
        rts

; X = channel, A = sfx number
chan_start:
        tay
        lda sfx_ptr_lo,y
        sta ch_pl,x
        sta snd_p
        lda sfx_ptr_hi,y
        sta ch_ph,x
        sta snd_p+1
        ldy #64
        lda (snd_p),y
        sta ch_spd,x
        iny
        lda (snd_p),y
        sta ch_ls,x
        iny
        lda (snd_p),y
        sta ch_le,x
        lda #0
        sta ch_note,x
        sta ch_accl,x
        sta ch_acch,x
        lda #1
        sta ch_on,x
; fetch the current note of channel X
load_note:
        lda ch_pitch,x
        sta ch_prev,x
        lda ch_pl,x
        sta snd_p
        lda ch_ph,x
        sta snd_p+1
        lda ch_note,x
        asl
        tay
        lda (snd_p),y
        pha
        and #$3f
        sta ch_pitch,x
        pla
        and #$40
        sta ch_noise,x
        iny
        lda (snd_p),y
        pha
        and #7
        sta ch_vol,x
        pla
        lsr
        lsr
        lsr
        lsr
        and #7
        sta ch_fx,x
        rts

chan_advance:
        lda ch_accl,x
        clc
        adc snd_addl
        sta ch_accl,x
        lda ch_acch,x
        adc snd_addh
        sta ch_acch,x
ca_loop: lda ch_acch,x
        cmp ch_spd,x
        bcc ca_done
        sbc ch_spd,x
        sta ch_acch,x
        inc ch_note,x
        lda ch_le,x
        cmp ch_ls,x
        beq ca_nolp
        bcc ca_nolp
        lda ch_note,x
        cmp ch_le,x
        bcc ca_ok
        lda ch_ls,x
        sta ch_note,x
        jmp ca_ok
ca_nolp: lda ch_note,x
        cmp #32
        bcc ca_ok
        lda #0
        sta ch_on,x
        rts
ca_ok:   jsr load_note
        jmp ca_loop
ca_done: rts

; (A * elapsed) / speed for channel X -> A   (VBI scratch only)
scale_t: sta snd_t
        lda ch_acch,x
        sta snd_t+1
        lda #0
        sta snd_t+2         ; product hi
        ldy #8
stm_l:   lsr snd_t+1
        bcc stm_s
        clc
        adc snd_t
stm_s:   ror
        ror snd_t+3
        dey
        bne stm_l
        sta snd_t+2         ; product = snd_t+2:snd_t+3
        ; divide by speed
        lda #0
        ldy #16
std_l:   asl snd_t+3
        rol snd_t+2
        rol
        cmp ch_spd,x
        bcc std_s
        sbc ch_spd,x
        inc snd_t+3
std_s:   dey
        bne std_l
        lda snd_t+3
        rts

chan_output:
        txa
        asl
        sta snd_t+4         ; register offset
        lda ch_on,x
        bne co_on
        ldy snd_t+4
        lda #0
        sta AUDC1,y
        rts
co_on:   lda ch_pitch,x
        sta snd_p
        lda ch_vol,x
        sta snd_p+1
        lda ch_fx,x
        cmp #1
        bne co_2
        ; slide from the previous pitch
        lda ch_pitch,x
        sec
        sbc ch_prev,x
        bcs co_1p
        lda ch_prev,x
        sec
        sbc ch_pitch,x
        jsr scale_t
        sta snd_t
        lda ch_prev,x
        sec
        sbc snd_t
        sta snd_p
        jmp co_out
co_1p:   jsr scale_t
        clc
        adc ch_prev,x
        sta snd_p
        jmp co_out
co_2:    cmp #3
        bne co_4
        ; drop
        lda ch_pitch,x
        jsr scale_t
        sta snd_t
        lda ch_pitch,x
        sec
        sbc snd_t
        sta snd_p
        jmp co_out
co_4:    cmp #4
        bne co_5
        lda ch_vol,x
        jsr scale_t
        sta snd_p+1
        jmp co_out
co_5:    cmp #5
        bne co_6
        lda ch_vol,x
        jsr scale_t
        sta snd_t
        lda ch_vol,x
        sec
        sbc snd_t
        sta snd_p+1
        jmp co_out
co_6:    cmp #6
        bcc co_out
        ; arpeggio over the note's group of four
        ldy #1
        cmp #6
        beq co_6a
        ldy #2
co_6a:   lda snd_frame
co_6b:   lsr
        dey
        bne co_6b
        and #3
        sta snd_t
        lda ch_note,x
        and #$1c
        ora snd_t
        asl
        tay
        lda ch_pl,x
        sta snd_t+2
        lda ch_ph,x
        sta snd_t+3
        lda (snd_t+2),y
        and #$3f
        sta snd_p
co_out:  ldy snd_p
        lda pitch_audf,y
        ldy ch_fx,x
        cpy #2
        bne co_nv
        ; vibrato: +-1.5%
        sta snd_t
        lsr
        lsr
        lsr
        lsr
        lsr
        lsr
        sta snd_t+1
        lda snd_frame
        and #4
        beq co_vm
        lda snd_t
        clc
        adc snd_t+1
        jmp co_nv
co_vm:   lda snd_t
        sec
        sbc snd_t+1
co_nv:   ldy snd_t+4
        sta AUDF1,y
        lda snd_p+1
        asl
        ora #$a0
        ldy ch_noise,x
        beq co_pure
        and #$0f
        ora #$80
co_pure: ldy snd_t+4
        sta AUDC1,y
        rts
