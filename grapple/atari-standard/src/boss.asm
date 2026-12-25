;==============================================================================
; The boss (boss.ts): the hero's own body, played by short scripts
;==============================================================================
.proc boss_swap                 ; exchange the running actor with the other one
        ldx #ACTOR_SIZE-1
?l      ldy actor,x
        lda boss_actor,x
        sta actor,x
        tya
        sta boss_actor,x
        dex
        bpl ?l
        rts
.endp

.proc boss_reset
        lda #0
        ldx #ACTOR_SIZE-1
?clr    sta boss_actor,x
        dex
        bpl ?clr
        lda #BOSS_X
        sta boss_actor+ax+1-actor
        lda #<[BOSS_Y+8]
        sta boss_actor+ay+1-actor
        lda #>[BOSS_Y+8]
        sta boss_actor+ay+2-actor
        lda #1
        sta boss_actor+isboss-actor
        sta boss_on
        lda #6
        sta boss_hp
        lda #$FF                ; standing until the talk is over
        sta boss_act
        lda #0
        sta boss_gl
        rts
.endp

.proc boss_start
        lda #0
        sta boss_act
        sta boss_pc
        lda #1
        sta boss_t
        rts
.endp

; Script steps: keys, ticks. Keys $80 = shoot at the hero, $40 = jump,
; $10/$20 = run left/right, 1/2/4/8 = grapple. Two zeros: choose what is next.
bs_start  dta 0,25+25,2,35,0,50,0,0
bs_right  dta 0,25,2,35,0,50,0,0
bs_left   dta 1,35,0,50,0,0
bs_attr   dta $20,12,$60,13,4,50,0,25,2,15,$80,1,0,25,0,0
bs_attl   dta $10,12,$50,13,4,50,0,25,1,15,$80,1,0,25,0,0
bs_intup  dta 4,50,0,25
bs_intr   dta 2,15,0,25,0,0
bs_intupl dta 4,50,0,25
bs_intl   dta 1,15,0,25,0,0
bs_at     dta bs_start-bs_start,bs_right-bs_start,bs_attr-bs_start,bs_left-bs_start,bs_attl-bs_start
bs_hurt   dta bs_intr-bs_start,bs_intup-bs_start,bs_intl-bs_start,bs_intupl-bs_start

; Carry set when he matters: far above his room he costs no time.
.proc boss_near
        lda cam
        cmp #<[BOSS_Y-VIEW_H-32]
        lda cam+1
        sbc #>[BOSS_Y-VIEW_H-32]
        rts
.endp

.proc boss_tick
        jsr boss_near
        bcc ?done
        lda ax+1                ; keep the hero's place for aiming
        sta aim_x
        lda pcy
        sta aim_y
        lda pcy+1
        sta aim_y+1
        lda boss_gl
        beq ?steady
        dec boss_gl
?steady jsr boss_swap
        lda boss_act
        bmi ?body
        lda adead
        bne ?body
        dec boss_t
        bne ?body
        jsr boss_next
?body   jsr actor_tick
        jsr boss_swap
?done   rts
.endp
aim_x   dta 0
aim_y   dta a(0)

.proc boss_next
        ldx boss_pc
        lda bs_start+1,x
        bne ?step
        lda RANDOM              ; towards the far side: grapple or attack
        and #1
        tay
        iny
        lda ax+1
        cmp #96
        bcc ?right
        iny
        iny
?right  ldx bs_at,y
        lda bs_start+1,x
?step   sta boss_t
        lda bs_start,x
        inx
        inx
        stx boss_pc
        sta t0
        and #$0F
        sta t1
        lda t0
        and #$30
        ora t1
        sta akeys
        and #$11
        beq ?notleft
        lda #1
        sta aflip
?notleft
        lda akeys
        and #$22
        beq ?notright
        lda #0
        sta aflip
?notright
        lda t0
        and #$40
        sta ajump
        lda t0
        bpl ?done
        jmp boss_shoot
?done   rts
.endp

.proc boss_shoot
        sec
        lda aim_x
        sbc ax+1
        sta t2
        lda #0
        sbc #0
        sta t3
        sec                     ; boss.ts aims from its feet
        lda aim_y
        sbc ay+1
        sta t4
        lda aim_y+1
        sbc ay+2
        sta t5
        jsr unit
        jsr free_ball
        bcc ?none
        lda t2                  ; 200 px/s: 4 pixels a tick
        ldx t3
        jsr ?four
        lda t0
        sta ba_vx0,y
        lda t1
        sta ba_vx1,y
        sec
        lda #0                  ; and the kick back
        sbc t0
        sta avx
        lda #0
        sbc t1
        sta avx+1
        lda t4
        ldx t5
        jsr ?four
        lda t0
        sta ba_vy0,y
        lda t1
        sta ba_vy1,y
        sec
        lda #0
        sbc t0
        sta avy
        lda #0
        sbc t1
        sta avy+1
        lda t2
        ldx t3
        jsr ?ten
        clc
        adc ax+1
        sta ba_x,y
        lda t4
        ldx t5
        jsr ?ten
        ldx #0
        cmp #0
        bpl ?down
        dex
?down   clc
        adc ay+1
        sta ba_y0,y
        txa
        adc ay+2
        sta ba_y1,y
        lda #SFX_cannon
        sta fx_id
?none   rts
?four   sta t0                  ; t1:t0 = +-A*4
        lda #0
        sta t1
        asl t0
        rol t1
        asl t0
        rol t1
        cpx #$80
        bcc ?ok
        lda #0
        sec
        sbc t0
        sta t0
        lda #0
        sbc t1
        sta t1
?ok     rts
?ten    lsr                     ; +-A*10/256
        lsr
        lsr
        sta t0
        lsr
        lsr
        clc
        adc t0
        lsr
        lsr
        cpx #$80
        bcc ?plus
        eor #$FF
        clc
        adc #1
?plus   rts
.endp

; The hero's hook hits the boss (called with the hero as the actor).
.proc boss_hit
        ldy gdir
        lda boss_actor+avx+1-actor
        clc
        adc pull_x,y
        sta boss_actor+avx+1-actor
        lda boss_actor+avy+1-actor
        clc
        adc pull_y,y
        sta boss_actor+avy+1-actor
        lda gdir
        eor #1
        ldx #5
        jsr burst
        lda #SFX_glitch
        sta fx_id
        lda #25
        sta boss_gl
        lda boss_act            ; no script yet: cannot be hurt before the talk
        bmi ?done
        dec boss_hp
        bne ?hurt
        lda #1
        sta boss_actor+adead-actor
        lda #0
        sta boss_actor+akeys-actor
        sta boss_actor+ghook-actor
        rts
?hurt   lda #0
        sta boss_actor+akeys-actor
        ldy #0
        lda boss_actor+ax+1-actor
        cmp #96
        bcc ?left
        ldy #2
?left   lda RANDOM
        bmi ?plain
        iny
?plain  lda bs_hurt,y
        sta boss_pc
        lda #1
        sta boss_t
?done   rts
.endp
