; ------------------------------------------------------------------
; NES APU -> POKEY. The game's sound driver writes the APU registers
; into a RAM copy at $0A00 (register $40xx at $0Axx) and calls
; convert_audio once per game frame. Timer-high writes are recorded
; separately from their values: writing zero also starts a new note.
; Pulse 1/2 -> POKEY 1/2, triangle -> 3, noise -> 4; 8-bit, 64 kHz clock.
; Length counters, envelopes and the linear counter are stepped per call.
; Music has its own player (music.asm). Only channels with an active effect
; are converted; a channel whose effect has ended is silenced once and then
; belongs to the music again. The pulses' sweep units are stepped, too.
; ------------------------------------------------------------------
APU     = $0A00

convert_audio
        php
        pha
        txa
        pha
        tya
        pha
        cld
        ldx #0                  ; pulse 1
        jsr effect_pulse
        ldx #1                  ; pulse 2
        jsr effect_pulse
        ldx #2
        jsr effect_active
        bcc ca_noise
        jsr triangle
ca_noise
        ldx #3
        jsr effect_active
        bcc ca_done
        jsr noise
ca_done
        pla
        tay
        pla
        tax
        pla
        plp
        rts

reset_2a03_audio
        pha
        lda #0
        sta AUDC1
        sta AUDC1+2
        sta AUDC1+4
        sta AUDC1+6
        sta s_len
        sta s_len+1
        sta s_len+2
        sta s_len+3
        pla
        rts

; X = 0/1: registers at APU+4X
pulse   txa
        asl
        asl
        sta pu_y
        tay                     ; register offset
        lda s_trigger,x
        beq pu_1
        lda APU+3,y
        ; new note: length, timer high, envelope restart
        pha
        and #7
        sta s_hi,x
        pla
        lsr
        lsr
        lsr
        sty pu_y
        tay
        lda len_tab,y
        sta s_len,x
        ldy pu_y
        lda #1
        sta s_start,x
        lda #0
        sta s_trigger,x
pu_1    jsr sweep
        ldy pu_y
        lda APU+$15
        and bit_tab,x
        bne pu_2
        sta s_len,x             ; channel disabled
pu_2    lda APU,y
        jsr envelope            ; A = volume after envelope/length
        sta s_vol
        ldy pu_y
        lda sw_mute
        beq pu_2b
        lda #0
        sta s_vol
pu_2b   ; timer: below 8 the NES pulse is silent
        lda s_lo,x
        sta s_t
        lda s_hi,x
        sta s_t+1
        bne pu_3
        lda s_t
        cmp #8
        bcs pu_3
        lda #0
        sta s_vol
pu_3    lda #0
        sta s_oct               ; pulse: f = CPU / (16 (t+1))
        jsr timer_audf
        lda s_vol
        sta s_vol
        txa
        asl
        tay
        lda s_audf
        sta AUDF1,y
        lda s_vol
        ora #$A0                ; pure tone
        sta AUDC1,y
        rts
pu_y    dta 0

; A = $4000-style register (--LC VVVV), X = channel; steps the envelope
; (4 quarter frames) and the length counter (2 half frames).
; Returns A = output volume (0 when the length counter is 0).
envelope
        sta s_reg
        lda s_start,x
        beq ev_1
        lda #0
        sta s_start,x
        lda #15
        sta s_env,x
        lda s_reg
        and #15
        sta s_div,x
        jmp ev_len
ev_1    ldy #4
ev_q    lda s_div,x
        beq ev_clk
        dec s_div,x
        jmp ev_n
ev_clk  lda s_reg
        and #15
        sta s_div,x
        lda s_env,x
        beq ev_loop
        dec s_env,x
        jmp ev_n
ev_loop lda s_reg
        and #$20
        beq ev_n
        lda #15
        sta s_env,x
ev_n    dey
        bne ev_q
ev_len  lda s_reg
        and #$20                ; halt flag
        bne ev_out
        lda s_len,x
        sec
        sbc #2
        bcs ev_l1
        lda #0
ev_l1   sta s_len,x
ev_out  lda s_len,x
        beq ev_rts
        lda s_reg
        and #$10
        beq ev_env
        lda s_reg
        and #15
        rts
ev_env  lda s_env,x
ev_rts  rts

triangle
        ldx #2
        lda s_trigger+2
        beq tr_1
        lda APU+$0B
        pha
        and #7
        sta s_hi+2
        pla
        lsr
        lsr
        lsr
        tay
        lda len_tab,y
        sta s_len+2
        lda #1
        sta s_start+2           ; linear counter reload
        lda #0
        sta s_trigger+2
tr_1    lda APU+$15
        and #4
        bne tr_2
        sta s_len+2
tr_2    ; linear counter: 4 quarter-frame clocks
        ldy #4
tr_q    lda s_start+2
        beq tr_dec
        lda APU+$08
        and #$7F
        sta s_lin
        lda APU+$08
        bmi tr_n                ; control set: keep reloading
        lda #0
        sta s_start+2
        beq tr_n
tr_dec  lda s_lin
        beq tr_n
        dec s_lin
tr_n    dey
        bne tr_q
        ; length counter (halted by the control flag)
        lda APU+$08
        bmi tr_3
        lda s_len+2
        sec
        sbc #2
        bcs tr_l
        lda #0
tr_l    sta s_len+2
tr_3    lda #0
        sta s_vol
        lda s_len+2
        beq tr_4
        lda s_lin
        beq tr_4
        lda #TRI_VOL
        sta s_vol
tr_4    lda APU+$0A
        sta s_t
        lda s_hi+2
        sta s_t+1
        lda #1
        sta s_oct               ; triangle: one octave below a pulse
        jsr timer_audf
        lda s_audf
        sta AUDF1+4
        lda s_vol
        ora #$A0
        sta AUDC1+4
        rts
TRI_VOL = 9

noise   ldx #3
        lda s_trigger+3
        beq no_1
        lda APU+$0F
        lsr
        lsr
        lsr
        tay
        lda len_tab,y
        sta s_len+3
        lda #1
        sta s_start+3
        lda #0
        sta s_trigger+3
no_1    lda APU+$15
        and #8
        bne no_2
        sta s_len+3
no_2    lda APU+$0C
        jsr envelope
        ora #$80                ; noise
        sta AUDC1+6
        lda APU+$0E
        and #15
        tay
        lda noise_tab,y
        sta AUDF1+6
        rts

; C = 1 when effect track 4+X owns this channel. Otherwise clear both
; POKEY output and converter state, so a finished effect cannot ring on.
SFX_TRACK = $0711
effect_pulse
        jsr effect_active
        bcc ep_done
        jmp pulse
ep_done rts

effect_active
        lda SFX_TRACK,x
        bne ea_yes
        sta s_len,x
        sta s_start,x
        sta s_hi,x
        sta s_trigger,x
        cpx #2
        bcs ea_own
        sta s_lotrig,x
        sta s_swdiv,x
ea_own  lda s_owned,x
        beq ea_free             ; the music drives this channel
        txa
        asl
        tay
        lda #0
        sta AUDC1,y
        sta s_owned,x
ea_free txa
        asl
        asl
        tay
        lda #0
        sta APU+3,y
        cpx #2
        bcs ea_no
        lda APU+2,y
        sta s_lo,x
ea_no   clc
        rts
ea_yes  lda #1
        sta s_owned,x
        sec
        rts

; s_t = 11-bit timer, s_oct = 0 pulse / 1 triangle -> s_audf for POKEY's
; 64 kHz clock: AUDF+1 = (t+1) * pitch_k / 512 (* 2 for the triangle),
; raised by octaves until it fits in 8 bits.
timer_audf
        inc s_t
        bne ta_1
        inc s_t+1
ta_1    lda #0
        sta s_p
        sta s_p+1
        sta s_p+2
        sta s_m+2
        lda s_t
        sta s_m
        lda s_t+1
        sta s_m+1
        lda pitch_k
        sta s_k
        ldy #8
ta_mul  lsr s_k
        bcc ta_sh
        lda s_p
        clc
        adc s_m
        sta s_p
        lda s_p+1
        adc s_m+1
        sta s_p+1
        lda s_p+2
        adc s_m+2
        sta s_p+2
ta_sh   asl s_m
        rol s_m+1
        rol s_m+2
        dey
        bne ta_mul
        ; value = p >> (9 - oct): keep p+1/p+2 as a 16-bit number
        lda s_oct
        bne ta_oct
        lsr s_p+2
        ror s_p+1
ta_oct  lda s_p+2               ; while value > 256: next octave up
        beq ta_ok
        cmp #1
        bne ta_up
        lda s_p+1
        beq ta_ok               ; exactly 256
ta_up   lsr s_p+2
        ror s_p+1
        jmp ta_oct
ta_ok   lda s_p+1
        sec
        sbc #1
        bcs ta_2
        lda #0
ta_2    sta s_audf
        rts

; NES length counter values (in half frames)
len_tab dta 10,254,20,2,40,4,80,6,160,8,60,10,14,12,26,14
        dta 12,16,24,18,48,20,96,22,192,24,72,26,16,28,32,30
; NES noise periods mapped to POKEY 64 kHz dividers
noise_tab dta 0,0,0,0,1,2,3,4,6,8,13,17,26,35,72,144
bit_tab dta 1,2,4,8

; Replacement for the driver's self-modifying STA $0Axx at $07B9.
; Preserve A/X/Y and flags just like STA, and capture zero-valued strobes.
effect_apu_write
        php
        pha
        sty apu_saved_y
        ldy $07BA
        sta APU,y
        cpy #8
        bcs aw_hi
        tya                     ; the pulses: timer low and sweep writes
        and #3
        beq aw_done
        cmp #3
        beq aw_hi
        pha
        tya
        lsr
        lsr
        tay                     ; channel 0/1
        pla
        cmp #2
        bne aw_sw
        lda #1
        sta s_lotrig,y
        bne aw_done
aw_sw   lda #1                  ; $4001/$4005: the sweep divider reloads
        sta s_swrel,y
        bne aw_done
aw_hi   tya
        and #3
        cmp #3
        bne aw_done
        txa
        pha
        tya
        lsr
        lsr
        tax
        lda #1
        sta s_trigger,x
        pla
        tax
aw_done ldy apu_saved_y
        pla
        plp
        rts
apu_saved_y dta 0

; The sweep unit of pulse X: two half-frame clocks per call. Register
; EPPP NSSS: enabled, divider period - 1, down in period, shift. It changes
; the channel's period s_hi:s_lo itself, as in the 2A03 (pulse 1 subtracts
; one more). sw_mute = 1 when the unit silences the channel. Keeps X.
sweep   lda s_lotrig,x
        beq sw_0
        lda #0
        sta s_lotrig,x
        lda APU+2,y
        sta s_lo,x
sw_0    lda APU+1,y
        sta sw_reg
        lda #2
        sta sw_n
sw_clk  jsr sw_target
        lda s_swdiv,x
        bne sw_rel
        lda sw_reg
        bpl sw_rel              ; not enabled
        and #7
        beq sw_rel              ; shift 0: no change
        lda sw_mute
        bne sw_rel
        lda sw_t
        sta s_lo,x
        lda sw_t+1
        sta s_hi,x
sw_rel  lda s_swdiv,x
        beq sw_ld
        lda s_swrel,x
        bne sw_ld
        dec s_swdiv,x
        jmp sw_nx
sw_ld   lda sw_reg
        lsr
        lsr
        lsr
        lsr
        and #7
        sta s_swdiv,x
        lda #0
        sta s_swrel,x
sw_nx   dec sw_n
        bne sw_clk
        jmp sw_target           ; the mute state after the last change

; sw_t = the period after one step, sw_mute
sw_target
        lda s_hi,x
        sta sw_t+1
        lda s_lo,x
        sta sw_t
        lda sw_reg
        and #7
        tay
        beq sg_2
sg_1    lsr sw_t+1
        ror sw_t
        dey
        bne sg_1
sg_2    lda #0
        sta sw_mute
        lda s_hi,x
        bne sg_3
        lda s_lo,x
        cmp #8
        bcc sg_mute
sg_3    lda sw_reg
        and #8
        bne sg_neg
        lda s_lo,x
        clc
        adc sw_t
        sta sw_t
        lda s_hi,x
        adc sw_t+1
        sta sw_t+1
        cmp #8                  ; above $7FF: silent, even when not enabled
        bcs sg_mute
        rts
sg_neg  lda s_lo,x
        cpx #1                  ; C = 0 for pulse 1: one more
        sbc sw_t
        sta sw_t
        lda s_hi,x
        sbc sw_t+1
        sta sw_t+1
        bcs sg_rts
        lda #0
        sta sw_t
        sta sw_t+1
sg_rts  rts
sg_mute lda #1
        sta sw_mute
        rts
s_lo    dta 0,0
s_lotrig dta 0,0
s_swdiv dta 0,0
s_swrel dta 0,0
sw_reg  dta 0
sw_n    dta 0
sw_t    dta a(0)
sw_mute dta 0
