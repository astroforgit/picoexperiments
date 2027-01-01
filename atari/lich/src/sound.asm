; ------------------------------------------------------------------
; The sound effects of ../src/sound.asm (PICO-8 sfx on POKEY, run from the vertical blank).  An
; effect takes voice 4 or, when that is busy, voice 3 away from the music for as long as it lasts.
; One PICO-8 "speed" unit is 183/22050 s; snd_addl/h is that many units per frame in 8.8.
; ------------------------------------------------------------------
sound_init
        lda snd_add
        sta snd_addl
        lda #0
        sta AUDCTL
        ldx #7
si_clr  sta AUDF1,x
        dex
        bpl si_clr
        lda #3
        sta SKCTL
        ldx #3
        lda #0
si_ch   sta ch_on,x
        sta ch_pitch,x
        dex
        bpl si_ch
        lda #$ff
        sta sfx_q
        sta sfx_q+1
        lda #2
        sta snd_addh
        rts

sound_tick
st_nm   lda sfx_q
        cmp #$ff
        beq st_s2
        ldx #$ff
        stx sfx_q
        jsr sfx_start
st_s2   lda sfx_q+1
        cmp #$ff
        beq st_ns
        ldx #$ff
        stx sfx_q+1
        jsr sfx_start
st_ns   ldx #0
st_adv  lda ch_on,x
        beq st_a1
        jsr chan_advance
st_a1   inx
        cpx #4
        bne st_adv
st_out  ldx #0
st_o    jsr chan_output
        inx
        cpx #4
        bne st_o
        inc snd_frame
        rts

; start sound effect A on a free channel (3, then 2), else on 3
sfx_start
        ldx #3
        ldy ch_on+3
        beq ss_go
        ldx #2
        ldy ch_on+2
        beq ss_go
        ldx #3
ss_go   pha
        lda #1
        sta ch_sfx,x
        pla
        jmp chan_start

; sfx(A): queue a sound effect (keeps X, Y)
sfx     pha
        lda sfx_q
        cmp #$ff
        bne sfx_2
        pla
        sta sfx_q
        rts
sfx_2   pla
        sta sfx_q+1
        rts

; music(A): 24 the hero has died, $fe he has won; src/music.asm finds the rest out by itself
music   sta mus_req
        rts

; X = channel, A = sfx number
chan_start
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
load_note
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

chan_advance
        lda ch_accl,x
        clc
        adc snd_addl
        sta ch_accl,x
        lda ch_acch,x
        adc snd_addh
        sta ch_acch,x
ca_loop lda ch_acch,x
        cmp ch_spd,x
        bcc ca_done
        sbc ch_spd,x
        sta ch_acch,x
ca_nl   inc ch_note,x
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
ca_nolp lda ch_note,x
        cmp #32
        bcc ca_ok
        lda #0
        sta ch_on,x
        sta ch_sfx,x
        rts
ca_ok   jsr load_note
        jmp ca_loop
ca_done rts

; (A * elapsed) / speed for channel X -> A   (VBI scratch only)
scale_t sta snd_t
        lda ch_acch,x
        sta snd_t+1
        lda #0
        sta snd_t+2         ; product hi
        ldy #8
stm_l   lsr snd_t+1
        bcc stm_s
        clc
        adc snd_t
stm_s   ror
        ror snd_t+3
        dey
        bne stm_l
        sta snd_t+2         ; product = snd_t+2:snd_t+3
        ; divide by speed
        lda #0
        ldy #16
std_l   asl snd_t+3
        rol snd_t+2
        rol
        cmp ch_spd,x
        bcc std_s
        sbc ch_spd,x
        inc snd_t+3
std_s   dey
        bne std_l
        lda snd_t+3
        rts

chan_output
        lda #0
        sta lent,x
        txa
        asl
        sta snd_t+4         ; register offset
        lda ch_on,x
        bne co_on
        lda MUSRAM              ; the music has this voice (mus_on)
        bne co_off
        ldy snd_t+4
        lda #0
        sta AUDC1,y
co_off  rts
co_on   lda ch_pitch,x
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
co_1p   jsr scale_t
        clc
        adc ch_prev,x
        sta snd_p
        jmp co_out
co_2    cmp #3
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
co_4    cmp #4
        bne co_5
        lda ch_vol,x
        jsr scale_t
        sta snd_p+1
        jmp co_out
co_5    cmp #5
        bne co_6
        lda ch_vol,x
        jsr scale_t
        sta snd_t
        lda ch_vol,x
        sec
        sbc snd_t
        sta snd_p+1
        jmp co_out
co_6    cmp #6
        bcc co_out
        ; arpeggio over the note's group of four
        ldy #1
        cmp #6
        beq co_6a
        ldy #2
co_6a   lda snd_frame
co_6b   lsr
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
co_out  ldy snd_p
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
co_vm   lda snd_t
        sec
        sbc snd_t+1
co_nv   sta snd_t
        lda snd_p+1
        asl
        sta lent,x
        bne co_loud
        lda MUSRAM              ; the silent end of an effect: the music may go on
        bne co_lent
co_loud lda snd_t
        ldy snd_t+4
        sta AUDF1,y
        lda lent,x
        ora #$a0
        ldy ch_noise,x
        beq co_pure
        and #$0f
        ora #$80
co_pure ldy snd_t+4
        sta AUDC1,y
co_lent rts

