; Four positions in display-byte / scanline coordinates. Game state remains
; untouched until the original battle routine commits a legal move.
step_x  :4 dta 0
step_y  :4 dta 0
phase   dta 0
shot    dta 0
.proc path
        ldx animation_from
        ldy animation_to
        mva cx,y step_x+3
        mva cy,y step_y+3
        clc
        lda cx,x
        adc step_x+3
        lsr
        sta step_x+1
        clc
        adc cx,x
        lsr
        sta step_x
        lda step_x+1
        sec
        adc step_x+3
        lsr
        sta step_x+2
        clc
        lda cy,x
        adc step_y+3
        lsr
        sta step_y+1
        clc
        adc cy,x
        lsr
        sta step_y
        lda step_y+1
        sec
        adc step_y+3
        lsr
        sta step_y+2
        rts
.endp

.proc animate_move
        ; A two-step player move must follow the open midpoint found by
        ; move_cost. Interpolating directly can cut through a blocked cell.
        lda enemy_busy
        bne ?last
        lda action_move_cost
        cmp #2
        bne ?last
        lda animation_to
        pha
        mva test_cell animation_to
        jsr stride
        mva animation_to animation_from
        pla
        sta animation_to
?last
stride  jsr path
        mva #1 animation_active
        mva #0 phase
?next   jsr draw
        inc phase
        lda phase
        cmp #4
        bcc ?next
        mva #0 animation_active
        rts
.endp

attack_pose dta 0
actor_kind dta 0
.proc animate_attack
        ldx attacker_unit
        mva unit_cell,x animation_from
        ldy unit_type,x
        sty actor_kind
        mva type_shoot_range,y shot
        ldx defender_unit
        mva unit_cell,x animation_to
        jsr path
        jsr compute_damage
        mva attack_damage impact
        ldx attacker_unit
        ldy unit_type,x
        lda type_summon,y
        cmp #255
        beq ?start
        mva #0 impact
        mva #1 shot
?start  mva #8 attack_frame
?frame  ldx attack_frame
        mva gestures-1,x attack_pose
        mva advance_step-1,x phase
        jsr draw
        lda attack_frame
        cmp #4
        bne ?next
        ldx defender_unit
        lda impact
        beq ?magic
        cmp unit_hp,x
        lda #SFX_THUD
        bcc ?sound
        lda #SFX_FALL
        bne ?sound
?magic  lda #SFX_SPARKLE
?sound  jsr sfx.play
?next   dec attack_frame
        bne ?frame
        rts
; Countdown from eight: ready, approach, contact, recovery.
gestures     dta 4,5,5,5,5,4,4,4
advance_step dta 255,0,0,1,1,0,0,255
.endp
impact  dta 0

; X = cell. Recoil lasts two frames and only applies to real damage.
.proc locate_actor
        lda attack_frame
        cmp #3
        bcc ?plain
        cmp #5
        bcs ?plain
        lda impact
        beq ?plain
        cpx animation_to
        bne ?plain
        ldy animation_from
        lda cx,x
        cmp cx,y
        bcc ?left
        adc #0
        bne ?shift
?left   sbc #0
?shift  ldy cy,x
        jmp position
?plain  jmp fight.locate
.endp

; A short white and gold burst spreads from the point of contact.
.proc sparks
        lda attack_frame
        jeq ?done
        cmp #5
        jcs ?done
        lda actor_kind
        cmp #28
        beq ?charm
        cmp #25
        bne ?normal
        ; Return a drop of light from the victim to a wounded vampire.
        ldx attacker_unit
        lda unit_hp,x
        cmp type_hp+25
        bcs ?normal
        ldx attack_frame
        dex
        jsr effect_at
        mva #$28 (dst),y
        jsr advance
        mva #$14 (dst),y
        jmp ?normal
?charm  ldx animation_to
        jsr fight.locate
        ldx attack_frame
?rise   jsr advance
        dex
        bne ?rise
        mwa #heart src
        lda #4
        ldx #5
        jmp sprite
?normal lda impact
        beq ?done
        lda attack_frame
        cmp #2
        bcc ?done
        ldx animation_to
        jsr locate_actor
        ldx attack_frame
        mva radius-2,x spread
        lda top-2,x
        tax
?up     jsr advance
        dex
        bne ?up
        jsr pair
?down   jsr advance
        dec spread
        bne ?down
pair    ldx attack_frame
        ldy #0
        mva left-2,x (dst),y
        ldy #3
        mva right-2,x (dst),y
?done   rts
left    dta $40,$20,$0a
right   dta $01,$08,$a0
top     dta 1,2,3
radius  dta 8,6,4
spread  dta 0
heart   dta 0,$28,$28,0, 0,$95,$56,0, 0,$25,$58,0, 0,$09,$60,0, 0,$02,$80,0
effect_at
        lda step_y,x
        clc
        adc #4
        tay
        lda step_x,x
        jsr position
        ldy #1
        rts
.endp
.proc draw
        jmp render
.endp

; Called in place of the moving fighter's normal cell draw.
.proc moving
        lda animation_active
        bne ?walk
        lda phase
        bpl ?walk
        ldx animation_from
        jsr fight.locate
        jmp ?paint
?walk   ldx phase
        ldy step_y,x
        txa
        and #1
        beq ?place
        dey
        lda animation_active
        beq ?place
        lda costume.kind
        cmp #6
        bcc ?place
        cmp #9
        bcs ?place
        dey
?place  lda step_x,x
        jsr position
?paint  lda #4
        ldx #10
        jmp sprite
.endp

; A summoned skeleton already exists in the rules. Uncover it from the
; ground up as the spell lands without changing its real HP or position.
.proc reveal
        lda attack_frame
        beq ?done
        lda actor_kind
        cmp #22
        bne ?done
        ldx slot
        cpx defender_unit
        bne ?done
        lda attack_frame
        cmp #2
        bcc ?done
        cmp #5
        bcc ?partial
        lda #5
?partial sec
        sbc #1
        asl
        asl
        asl
        tay
        dey
        lda #0
?clear  sta costume.buffer,y
        dey
        bpl ?clear
?done   rts
.endp

.proc projectile
        lda #7
        sec
        sbc attack_frame
        cmp #3
        bcs ?done
        tax
        lda step_y,x
        clc
        adc #4
        tay
        lda step_x,x
        jsr position
        lda actor_kind
        cmp #22
        beq ?star
        cmp #29
        beq ?star
        cmp #18
        beq ?bone
        ldy #1
        mva #$56 (dst),y
        iny
        mva #$a0 (dst),y
        jsr advance
        mva #$50 (dst),y
?done   rts
?bone   ldy #1
        mva #$82 (dst),y
        jsr advance
        mva #$aa (dst),y
        jsr advance
        mva #$82 (dst),y
        rts
?star   ldy #1
        mva #$08 (dst),y
        jsr advance
        mva #$69 (dst),y
        jsr advance
        mva #$08 (dst),y
        rts
.endp

; Shift the head and shoulders by a single line. Both poses keep the
; original team stripe, torso base, feet and cursor corners intact.
.proc breathe
        lda screen_mode
        cmp #2
        bne ?done
        lda popup_open
        ora game_state
        bne ?done
        inc pulse
        lda pulse
        and #15
        cmp unit_count
        bcs ?done
        tax
        lda unit_hp,x
        beq ?done
        lda fight.targets,x
        ora unit_charge,x
        bne ?done
        stx slot
        ldy unit_type,x
        lda #0
        jsr costume
        lda unit_cell,x
        tax
        jsr fight.locate
        jsr advance
        lda pulse
        ldy slot
        eor rhythm,y
        and #32
        bne ?low
        clc
        lda src
        adc #4
        sta src
        bcc ?low
        inc src+1
?low    lda #4
        ldx #5
        jsr sprite
        ldx slot
        lda unit_cell,x
        cmp cursor_cell
        bne ?done
        tax
        jsr fight.locate
        jsr fight.corners
?done   rts
pulse   dta 0
rhythm  dta 0,32,0,32,32,0,32,0,0,32,0,32
.endp
