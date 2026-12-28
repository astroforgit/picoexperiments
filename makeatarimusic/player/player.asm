; Four voice music for one POKEY.  Data: tools/amusic.py build SONG.py
; Assembler: MADS.  See docs/PLAYER.md.
;
;   MUS_ZP = $xx        before this file: two free bytes in the zero page
;   jsr mus_init        once: POKEY ready, silence
;   lda #MUS_NAME
;   jsr mus_start       play a section of the song from its beginning
;   jsr mus_frame       once in every TV frame (vertical blank); changes A X Y
;   jsr mus_stop        silence
;   mus_mute            not 0: the music goes on without sound
;   mus_sfx             not 0: voice 4 (AUDF4, AUDC4) belongs to a sound effect

MUS_POKEY = $d200

mus_init
        lda #0
        sta MUS_POKEY+8         ; AUDCTL
        sta mus_mute
        sta mus_sfx
        sta mus_ntsc
        lda #3
        sta MUS_POKEY+15        ; SKCTL
        lda $d014               ; PAL flag of GTIA
        and #$0e
        beq mus_stop
        inc mus_ntsc
mus_stop
        lda #0
        sta mus_on
        ldx #3
mus_s1  lda #$ff
        sta mus_vins,x
        dex
        bpl mus_s1
        lda #0
        sta MUS_POKEY+1
        sta MUS_POKEY+3
        sta MUS_POKEY+5
        ldx mus_sfx
        bne mus_s2
        sta MUS_POKEY+7
mus_s2  rts

; A = number of the section
mus_start
        pha
        jsr mus_stop
        pla
        tax
        lda mus_first,x
        sta mus_line
        lda mus_end,x
        sta mus_last
        lda mus_loop,x
        sta mus_back
        lda mus_speed,x
        sta mus_len
        lda #0
        sta mus_row
        sta mus_acc
        lda #1
        sta mus_wait
        jsr mus_tracks
        lda #1
        sta mus_on              ; last: the interrupt may come at any time
        rts

; the four tracks of line mus_line
mus_tracks
        ldx mus_line
        ldy mus_l0,x
        lda mus_plo,y
        sta mus_vlo
        lda mus_phi,y
        sta mus_vhi
        ldy mus_l1,x
        lda mus_plo,y
        sta mus_vlo+1
        lda mus_phi,y
        sta mus_vhi+1
        ldy mus_l2,x
        lda mus_plo,y
        sta mus_vlo+2
        lda mus_phi,y
        sta mus_vhi+2
        ldy mus_l3,x
        lda mus_plo,y
        sta mus_vlo+3
        lda mus_phi,y
        sta mus_vhi+3
mus_x   rts

mus_frame
        lda mus_on
        beq mus_x
        dec mus_wait
        beq mus_f0
        jmp mus_env
mus_f0  cmp #2                  ; after the last row of a section without a loop
        bne mus_f1
        jmp mus_stop
mus_f1  lda mus_len
        sta mus_wait
        ldx mus_ntsc
        beq mus_f3
        clc                     ; NTSC: 6 frames for 5
        adc mus_acc
mus_f2  cmp #5
        bcc mus_f4
        sbc #5
        inc mus_wait
        bne mus_f2
mus_f4  sta mus_acc
mus_f3  ldx #3
mus_v   lda mus_vlo,x
        sta MUS_ZP
        lda mus_vhi,x
        sta MUS_ZP+1
        ldy mus_row
        lda (MUS_ZP),y
        beq mus_vn              ; the note goes on
        cmp #$ff
        beq mus_vo              ; off
        pha
        and #$3f
        sta mus_vnot,x
        lda #0
        sta mus_vtim,x
        pla
        asl                     ; bits 6, 7: instrument of this voice
        rol
        rol
        and #3
        ora mus_4,x
        tay
        lda mus_band,y
mus_vo  sta mus_vins,x
mus_vn  dex
        bpl mus_v
        inc mus_row
        lda mus_row
        cmp #MUS_ROWS
        bcc mus_env
        lda #0
        sta mus_row
        ldx mus_line
        inx
        cpx mus_last
        bcc mus_nl
        ldx mus_back
        cpx #$ff
        bne mus_nl
        lda #2                  ; no loop: this row still sounds
        sta mus_on
        bne mus_env
mus_nl  stx mus_line
        jsr mus_tracks

; the instruments: one frame for every voice
mus_env ldx #3
mus_e   lda mus_vins,x
        bpl mus_e1
        lda #0
        beq mus_w
mus_e1  tay
        lda mus_ilo,y
        sta MUS_ZP
        lda mus_ihi,y
        sta MUS_ZP+1
        lda mus_ilen,y
        sta mus_ilen1
        lda mus_vtim,x
        pha
        clc
        adc #1
        cmp mus_ilen1
        bcc mus_e2
        lda mus_iloop,y
mus_e2  sta mus_vtim,x
        pla
        tay
        lda (MUS_ZP),y
        sta mus_ctl
        tya
        clc
        adc mus_ilen1
        tay
        lda (MUS_ZP),y          ; half tones, 96 = fixed AUDF
        cmp #96
        beq mus_fix
        clc
        adc mus_vnot,x
        sta mus_f
        tya
        clc
        adc mus_ilen1
        tay
        lda (MUS_ZP),y          ; fine tune
        ldy mus_f
        clc
        adc mus_pitch,y
        jmp mus_p
mus_fix tya
        clc
        adc mus_ilen1
        tay
        lda (MUS_ZP),y
mus_p   sta mus_f
        lda mus_ctl
        ldy mus_mute
        beq mus_w
        lda #0
mus_w   cpx #3
        bne mus_w1
        ldy mus_sfx
        bne mus_w2
mus_w1  pha
        txa
        asl
        tay
        lda mus_f
        sta MUS_POKEY,y
        pla
        sta MUS_POKEY+1,y
mus_w2  dex
        bmi mus_w3
        jmp mus_e
mus_w3  rts

mus_4   dta 0,4,8,12
mus_on    dta 0                 ; 0 silence, 1 plays, 2 ends
mus_mute  dta 0
mus_sfx   dta 0
mus_ntsc  dta 0
mus_line  dta 0
mus_last  dta 0
mus_back  dta 0
mus_row   dta 0
mus_len   dta 0
mus_wait  dta 0
mus_acc   dta 0
mus_ilen1 dta 0
mus_ctl   dta 0
mus_f     dta 0
mus_vlo   dta 0,0,0,0
mus_vhi   dta 0,0,0,0
mus_vnot  dta 0,0,0,0
mus_vtim  dta 0,0,0,0
mus_vins  dta 0,0,0,0
