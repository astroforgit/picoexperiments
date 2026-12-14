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
        jsr path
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

.proc animate_attack
        ldx attacker_unit
        mva unit_cell,x animation_from
        ldy unit_type,x
        mva type_shoot_range,y shot
        ldx defender_unit
        mva unit_cell,x animation_to
        jsr path
        mva #2 attack_frame
        mva #0 phase
?travel jsr draw
        lda shot
        beq ?impact
        inc phase
        lda phase
        cmp #3
        bcc ?travel
?impact mva #1 attack_frame
        jsr draw
        lda #SFX_THUD
        jsr sfx.play
        ldx #4
?hold   jsr wait_frame
        dex
        bne ?hold
        mva #0 attack_frame
        rts
.endp
.proc draw
        jmp render
.endp

; Called in place of the moving fighter's normal cell draw.
.proc moving
        ldx phase
        lda step_x,x
        ldy step_y,x
        jsr position
        lda #4
        ldx #12
        jsr sprite
        lda phase
        and #1
        bne ?done
        ; Lift the passing foot on alternate strides.
        ldx phase
        lda step_y,x
        clc
        adc #10
        tay
        lda step_x,x
        jsr position
        ldy #1
        lda phase
        beq ?lift
        iny
?lift   mva #0 (dst),y
?done   rts
.endp

.proc projectile
        ldx phase
        lda step_y,x
        clc
        adc #4
        tay
        lda step_x,x
        jsr position
        ldy #1
        mva #$56 (dst),y
        iny
        mva #$a0 (dst),y
        jsr advance
        mva #$50 (dst),y
        rts
.endp

; Update just one torso each frame while waiting for input. Only rows 1..8
; change, so the feet, team stripe and adjacent cells remain stationary.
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
        stx slot
        ldy unit_type,x
        mva fighter_lo,y src
        mva fighter_hi,y src+1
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
        ldx #8
        jsr sprite
        ldx slot
        lda unit_cell,x
        cmp cursor_cell
        bne ?done
        tax
        jsr fight.locate
        lda #3
        ldx #10
        jsr border
?done   rts
pulse   dta 0
rhythm  dta 0,32,0,32,32,0,32,0,0,32,0,32
.endp
