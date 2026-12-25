;==============================================================================
; The hero, his grapple, and the shared body of the boss (player.ts, grapple.ts)
; Speeds are 8.8 pixels per 1/50 s.
;==============================================================================
GRAVITY  = 82                   ; 800 px/s2
FRICTION = 102                  ; 1000 px/s2
MAXFALL  = $0800                ; 400 px/s
PULL     = $0400                ; 200 px/s
RUN      = 328                  ; 64 px/s
BREAK_T  = 35                   ; 0.7 s
WET_TOP  = 984+128
WET_END  = 1608+128

bit12   dta 1,2,4,8,16,32,64,128,1,2,4,8

; px, py -> Y = map row, X = column
.proc cell_of
        lda py+1
        asl
        asl
        asl
        asl
        sta t0
        lda py
        lsr
        lsr
        lsr
        lsr
        ora t0
        tay
        lda px
        clc
        adc #16
        lsr
        lsr
        lsr
        lsr
        tax
        rts
.endp
        .macro bit_test
        jsr cell_of
        cpx #8
        bcs ?high
        lda :1_l,y
        and bit12,x
        rts
?high   lda :1_h,y
        and bit12,x
        rts
        .endm
.proc at_wall
        bit_test wall
.endp
.proc at_hook
        bit_test hook
.endp
.proc at_kill
        bit_test kill
.endp

.proc place_hero                ; X, A/Y = biased feet
        stx ax+1
        sta ay+1
        sty ay+2
        lda #0
        ldx #actor_end-avx-1
?clr    sta avx,x
        dex
        bpl ?clr
        sta ax
        sta ay
        lda #$FF
        sta awas
        rts
.endp

.proc hero_keys
        lda joy
        and #15
        sta akeys
        rts
.endp

ground  dta 0

.proc actor_tick
        lda adead
        beq ?alive
        lda isboss
        bne ?alive              ; the beaten boss still falls
        lda #5
        jmp animate
?alive  ; on the ground?
        lda ay+1
        sta py
        lda ay+2
        sta py+1
        jsr left_foot
        jsr at_wall
        bne ?ground
        jsr right_foot
        jsr at_wall
?ground sta ground

        lda akeys
        and #$30
        beq ?norun
        and #$10
        beq ?runr
        lda #<-RUN
        ldx #>-RUN
        bne ?run
?runr   lda #<RUN
        ldx #>RUN
?run    sta avx
        stx avx+1
?norun  lda ajump
        beq ?nojump
        lda #0
        sta avy
        sta ajump
        lda #>-PULL
        sta avy+1
?nojump
        jsr grapple_keys
        jsr water
        lda ground
        beq ?air
        jsr slow
?air    jsr clamp_fall

        ; gravity only acts while the grapple is off
        lda ghook
        bne ?move
        lda #GRAVITY
        ldx awet
        beq ?dry
        lda #GRAVITY/2
?dry    clc
        adc avy
        sta avy
        bcc ?move
        inc avy+1
?move   jsr move_x
        jsr move_y
        lda ghook
        cmp #1
        bne ?anchored
        jsr hook_fly
?anchored
        lda ghook               ; the hook keeps to the hero's line
        beq ?anim
        lda gdir
        cmp #UP
        bcc ?level
        lda ax+1
        sta hx
        jmp ?anim
?level  sec
        lda ay+1
        sbc #6
        sta hy
        lda ay+2
        sbc #0
        sta hy+1

?anim   ; player.ts postUpdate
        lda adead
        beq ?notdead
        lda #5
        bne ?set
?notdead
        lda gcool
        bne ?fall
        lda ghook
        beq ?free
        ldx gdir
        lda dir_anim,x
        jmp ?set
?free   lda avy+1
        bmi ?rising
        bne ?fall
        lda avy
        cmp #103                ; 20 px/s
        bcs ?fall
?idle   lda akeys
        and #$30
        beq ?stand
        lda #1
        bne ?set
?rising cmp #$FF
        bne ?jump
        lda avy
        cmp #<-51               ; -10 px/s
        bcs ?idle
?jump   lda #2
        bne ?set
?fall   lda #3
        bne ?set
?stand  lda #0
?set    jmp animate
.endp
dir_anim dta 4,4,2,3            ; L R U D
; idle, run, jump, fall, sideways, dead: first frame, count, ticks per frame
anim_first dta 0,4,9,11,14,13
anim_count dta 4,5,2,2,2,1
anim_ticks dta 4,4,4,4,3,8

.proc animate                   ; A = animation
        cmp aanim
        beq ?go
        sta aanim
        ldy #0
        sty astep
        sty atime
?go     ldx aanim
        inc atime
        lda atime
        cmp anim_ticks,x
        bcc ?show
        lda #0
        sta atime
        inc astep
        lda astep
        cmp anim_count,x
        bcc ?show
        lda #0
        sta astep
?show   lda anim_first,x
        clc
        adc astep
        sta aframe
        rts
.endp

.proc left_foot                 ; leftmost pixel of the body
        lda ax+1
        sec
        sbc #4
        sta px
        rts
.endp
.proc right_foot                ; rightmost, counting a partly covered pixel
        lda ax
        cmp #1
        lda ax+1
        adc #3
        sta px
        rts
.endp

.proc clamp_fall
        lda avy+1
        bmi ?rise
        cmp #>MAXFALL
        bcc ?ok
        lda #>MAXFALL
        bne ?set
?rise   cmp #>-MAXFALL
        bcs ?ok
        lda #>-MAXFALL
?set    sta avy+1
        lda #0
        sta avy
?ok     rts
.endp

; Ground friction and water drag: 1000 px/s2 towards zero.
.proc slow
        lda avx+1
        bmi ?left
        lda avx
        sec
        sbc #FRICTION
        sta avx
        bcs ?ok
        lda avx+1
        beq ?zero
        dec avx+1
?ok     rts
?left   lda avx
        clc
        adc #FRICTION
        sta avx
        bcc ?ok
        inc avx+1
        beq ?zero
        rts
?zero   lda #0
        sta avx
        sta avx+1
        rts
.endp

.proc water
        lda #0
        sta awet
        ldx isboss
        bne ?known
        lda ay+1                ; feet below the surface...
        cmp #<[WET_TOP+1]
        lda ay+2
        sbc #>[WET_TOP+1]
        bcc ?known
        lda ay+1                ; ...and head above the bottom
        cmp #<[WET_END+12]
        lda ay+2
        sbc #>[WET_END+12]
        bcs ?known
        inc awet
?known  lda awet
        cmp awas
        beq ?same
        ldx awas
        sta awas
        cpx #$FF
        beq ?same
        lda #SFX_water
        sta fx_id
        jsr hero_centre
        lda #4
        ldy avy+1
        bmi ?up
        lda #DOWN
        bne ?splash
?up     lda #UP
?splash ldx #6
        jsr burst
?same   lda awet
        beq ?done
        jsr slow
        dec abub
        bpl ?done
        lda #49                 ; bubbles every second
        sta abub
        jsr hero_centre
        jsr bubble
        jsr bubble
?done   rts
.endp

.proc hero_centre               ; ox, oy = middle of the body
        lda ax+1
        sta ox
        sec
        lda ay+1
        sbc #6
        sta oy
        lda ay+2
        sbc #0
        sta oy+1
        rts
.endp

.proc grapple_keys
        lda gcool
        beq ?ready
        dec gcool
?ready  lda ghook
        beq ?free
        ldx gdir
        lda akeys
        and bit12,x
        beq ?release
        lda adead
        beq ?held
?release
        lda #0
        sta ghook
?free   lda gcool
        ora adead
        bne ?done
        lda akeys               ; the last tested key wins: down, up, right, left
        ldx #3
?find   and bit12,x
        bne ?fire
        lda akeys
        dex
        bpl ?find
?done   rts
?fire   stx gdir
        lda #1
        sta ghook
        jsr hero_centre
        lda ox
        sta hx
        lda oy
        sta hy
        lda oy+1
        sta hy+1
        cpx #0
        bne ?noleft
        inx
        stx aflip
        bne ?sound
?noleft cpx #1
        bne ?sound
        dex
        stx aflip
?sound  lda #SFX_shoot
        sta fx_id
?held   lda #0
        sta avx
        sta avx+1
        sta avy
        sta avy+1
        lda ghook
        cmp #2
        bne ?done
        ldx gdir
        lda pull_x,x
        sta avx+1
        lda pull_y,x
        sta avy+1
        rts
.endp
pull_x  dta >-PULL,>PULL,0,0
pull_y  dta 0,0,>-PULL,>PULL

; Half speed in water: t1:t2 = velocity A/X, t3 = sign byte
.proc speed
        sta t1
        stx t2
        lda awet
        beq ?dry
        cpx #$80
        ror t2
        ror t1
?dry    lda t2
        ora #$7F
        bmi ?neg
        lda #0
?neg    sta t3
        rts
.endp

.proc move_x
        lda avx
        ora avx+1
        beq ?done
        lda avx
        ldx avx+1
        jsr speed
        clc
        lda ax
        adc t1
        sta ax
        lda ax+1
        adc t2
        sta ax+1
        lda t2
        bmi ?left
        jsr right_foot
        jsr body_side
        beq ?done
        lda px                  ; stop with the body against the wall
        clc
        adc #16
        and #$F0
        sec
        sbc #20
        jmp ?stop
?left   jsr left_foot
        jsr body_side
        beq ?done
        lda px
        clc
        adc #16
        and #$F0
        clc
        adc #4
?stop   sta ax+1
        lda #0
        sta ax
        sta avx
        sta avx+1
?done   rts
.endp

.proc body_side                 ; is the column px solid beside the body?
        lda ay
        cmp #1                  ; carry when a part of the next pixel is used
        lda ay+1
        sbc #0
        sta py
        lda ay+2
        sbc #0
        sta py+1
        jsr at_wall
        bne ?hit
        sec
        lda ay+1
        sbc #12
        sta py
        lda ay+2
        sbc #0
        sta py+1
        jsr at_wall
?hit    rts
.endp

.proc move_y
        lda avy
        ora avy+1
        beq ?done
        lda avy
        ldx avy+1
        jsr speed
        clc
        lda ay
        adc t1
        sta ay
        lda ay+1
        adc t2
        sta ay+1
        lda ay+2
        adc t3
        sta ay+2
        lda t2
        bmi ?up
        lda ay                  ; last body pixel, rounded up
        cmp #1
        lda ay+1
        sbc #0
        sta py
        lda ay+2
        sbc #0
        sta py+1
        jsr both_feet
        beq ?done
        lda py
        and #$F0
        sta ay+1
        lda py+1
        sta ay+2
        jmp ?stop
?up     sec
        lda ay+1
        sbc #12
        sta py
        lda ay+2
        sbc #0
        sta py+1
        jsr both_feet
        beq ?done
        lda py
        and #$F0
        clc
        adc #28
        sta ay+1
        lda py+1
        adc #0
        sta ay+2
?stop   lda #0
        sta ay
        sta avy
        sta avy+1
?done   rts
.endp

.proc both_feet
        jsr left_foot
        jsr at_wall
        bne ?hit
        jsr right_foot
        jsr at_wall
?hit    rts
.endp

;------------------------------------------------------------------------------
; The flying hook: a 6x6 box, 16 pixels a tick, checked every 8.
;------------------------------------------------------------------------------
.proc hook_fly
        lda #2
        sta hsteps
?step   ldx gdir
        lda hx
        clc
        adc fly_x,x
        sta hx
        lda hy
        clc
        adc fly_y,x
        sta hy
        lda hy+1
        adc fly_yh,x
        sta hy+1
        lda isboss
        bne ?walls
        jsr hook_enemies
        bcs ?gone
?walls  ldx gdir                ; the two leading corners
        lda hx
        clc
        adc lead1x,x
        sta px
        ldy lead1y,x
        jsr ?set_y
        jsr at_hook
        bne ?hit
        ldx gdir
        lda hx
        clc
        adc lead2x,x
        sta px
        ldy lead2y,x
        jsr ?set_y
        jsr at_hook
        bne ?hit
        jsr in_lava
        bcs ?break
        dec hsteps
        bne ?step
        rts
?break  jsr hook_break
        lda #SFX_break
        sta fx_id
?gone   rts
?hit    lda #2
        sta ghook
        lda #SFX_hit
        sta fx_id
        ldx gdir                ; rest the hook against the wall
        cpx #UP
        bcs ?vertical
        lda px
        clc
        adc #16
        and #$F0
        adc snap,x
        sta hx
        rts
?vertical
        lda py
        and #$F0
        clc
        adc snap,x
        sta hy
        lda py+1
        adc #0
        sta hy+1
        cpx #DOWN
        bne ?ok
        lda hy
        sec
        sbc #22
        sta hy
        bcs ?ok
        dec hy+1
?ok     rts
?set_y  clc
        tya
        bmi ?neg
        adc hy
        sta py
        lda hy+1
        adc #0
        sta py+1
        rts
?neg    adc hy
        sta py
        lda hy+1
        adc #$FF
        sta py+1
        rts
.endp
hsteps  dta 0
fly_x   dta -8,8,0,0
fly_y   dta 0,0,-8,8
fly_yh  dta 0,0,$FF,0
lead1x  dta -3,2,-3,-3
lead1y  dta -3,-3,-3,2
lead2x  dta -3,2,2,2
lead2y  dta 2,2,-3,2
snap    dta 3,<-19,19,19

.proc hook_break
        lda #0
        sta ghook
        lda #BREAK_T
        sta gcool
        rts
.endp

; Carry set when px, py is inside lava (stages.ts).
.proc in_lava
        ldx #3
?each   lda px
        clc
        adc #16
        cmp lava_l,x
        bcc ?next
        cmp lava_r,x
        bcs ?next
        lda py
        cmp lava_t0,x
        lda py+1
        sbc lava_t1,x
        bcc ?next
        lda py
        cmp lava_b0,x
        lda py+1
        sbc lava_b1,x
        bcs ?next
        sec
        rts
?next   dex
        bpl ?each
        clc
        rts
.endp
lava_l  dta 40+16,40+16,132+16,-4+16
lava_r  dta 120+16,120+16,164+16,28+16
lava_t0 dta <[1988+128],<[2148+128],<[2308+128],<[2372+128]
lava_t1 dta >[1988+128],>[2148+128],>[2308+128],>[2372+128]
lava_b0 dta <[2028+128],<[2188+128],<[2404+128],<[2468+128]
lava_b1 dta >[2028+128],>[2188+128],>[2404+128],>[2468+128]
