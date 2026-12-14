; The CPU renderer animates a step by showing the destination, then the hit.
.proc animate_move
        ldx animation_unit
        mva animation_to unit_cell,x
        mva #1 animation_active
        jsr draw
        mva #0 animation_active
        ldx animation_unit
        mva animation_from unit_cell,x
        rts
.endp
.proc animate_attack
        mva #1 attack_frame
        jsr draw
        lda #SFX_THUD
        jsr sfx.play
        ldx #5
?hold   jsr wait_frame
        dex
        bne ?hold
        mva #0 attack_frame
        rts
.endp
.proc draw
        jmp render
.endp
