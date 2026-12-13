; Render-only accents in the free space following the story code.
; The solid red core still shows actual HP lost. Four flecks travel
; outwards on contact frames 4,3,2 and fade from ivory to gold to coral.
.proc impact_sparks
        ldx battle.attack_frame
        lda color-2,x
        sta fr_col
        lda radius-2,x
        sta spread
        lda #1
        sta fr_h
        sta fr_w
        cpx #2
        beq ?thin
        inc fr_w
?thin   lda battle.foot_y
        sec
        sbc #14
        sec
        sbc spread
        sta calc_y
        jsr pair
        clc
        lda calc_y
        adc spread
        adc spread
        sta calc_y
pair    lda battle.foot_x
        sec
        sbc spread
        sta calc_x
        mva #0 calc_x+1
        jsr fill_rect
        lda battle.foot_x
        clc
        adc spread
        sta calc_x
        bcc ?right
        inc calc_x+1
?right  jmp fill_rect
spread  dta 0
radius  dta 9,7,5
color   dta 6,2,3
.endp

; One half-step behind the bright head, even for vertical shots.
.proc projectile_tail
        lda battle.attack_frame
        cmp #8
        beq ?done
        lda battle.projectile_x
        sec
        sbc battle.projectile_dx
        sta calc_x
        lda battle.projectile_y
        sec
        sbc battle.projectile_dy
        sec
        sbc #12
        sta calc_y
        mva #3 fr_w
        mva #1 fr_h
        mva #2 fr_col
        jmp fill_rect
?done   rts
.endp
