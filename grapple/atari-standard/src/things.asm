;==============================================================================
; far <table of high bytes>,<label>: skip object X when it is more than a page
; of 256 lines away from the hero
        .macro far
        lda :1,x
        sec
        sbc ay+2
        clc
        adc #1
        cmp #3
        bcs :2
        .endm
;==============================================================================
; Flags, thwomps, movers, cannons, balls, bats and puffs
;==============================================================================

; Carry set when the object centre ox/oy is closer to the hero's body centre
; than A pixels across and Y pixels down (limits already include the body).
.proc near
        sta t0
        sty t1
        lda ox
        sec
        sbc ax+1
        bcs ?right
        eor #$FF
        adc #1
?right  cmp t0
        bcs ?no
        sec
        lda oy
        sbc pcy
        tax
        lda oy+1
        sbc pcy+1
        beq ?below
        cmp #$FF
        bne ?no
        txa
        eor #$FF
        clc
        adc #1
        bcs ?no
        cmp t1
        bcs ?no
        sec
        rts
?below  cpx t1
        bcs ?no
        sec
        rts
?no     clc
        rts
.endp

.proc body_centre               ; pcy = middle of the hero
        sec
        lda ay+1
        sbc #6
        sta pcy
        lda ay+2
        sbc #0
        sta pcy+1
        rts
.endp

.proc kill_hero
        lda dbg_god
        ora adead
        bne ?no
        lda #1
        sta adead
?no     rts
.endp

.proc clear_things
        lda #0
        ldx #BALLS-1
?ball   sta ba_on,x
        dex
        bpl ?ball
        ldx #PUFFS-1
?puff   sta pf_t,x
        dex
        bpl ?puff
        sta boss_on
        rts
.endp

;------------------------------------------------------------------------------
; Everything back to where the map puts it (a new stage in the web game).
;------------------------------------------------------------------------------
.proc reset_things
        jsr clear_things
        ldx #THW_COUNT-1
?thw    lda thw_x,x
        sta th_x,x
        lda thw_ylo,x
        sta th_y0,x
        lda thw_yhi,x
        sta th_y1,x
        lda #0
        sta th_f,x
        sta th_s,x
        sta th_v0,x
        sta th_v1,x
        dex
        bpl ?thw
        ldx #MOVER_COUNT-1
?mov    lda mover_x,x
        sta mo_x,x
        lda mover_ylo,x
        sta mo_y0,x
        lda mover_yhi,x
        sta mo_y1,x
        lda mover_rot,x
        tay
        lda rot_dir,y
        sta mo_d,x
        lda #0
        sta mo_xf,x
        sta mo_yf,x
        dex
        bpl ?mov
        ldx #CANNON_COUNT-1
?can    lda RANDOM
        and #31
        adc #50
        sta ca_t,x
        dex
        bpl ?can
        ldx #BAT_COUNT-1
?bat    lda bat_x,x
        sta bt_x,x
        lda bat_ylo,x
        sta bt_y0,x
        lda bat_yhi,x
        sta bt_y1,x
        lda #0
        sta bt_s,x
        sta bt_xf,x
        sta bt_yf,x
        sta bt_vx0,x
        sta bt_vx1,x
        sta bt_vy0,x
        sta bt_vy1,x
        lda #2
        sta bt_h,x
        dex
        bpl ?bat
        rts
.endp
rot_dir dta DOWN,LEFT,UP,RIGHT

; Before a restart: take the thwomps out of the cells where they rest now.
.proc unstamp_thwomps
        ldx #THW_COUNT-1
?thw    lda th_x,x              ; 0: the very first start
        beq ?next
        lda th_s,x              ; a moving one is not in the background
        cmp #1
        beq ?next
        stx t_i
        lda #0
        jsr thw_stamp
        ldx t_i
?next   dex
        bpl ?thw
        rts
.endp

.proc stamp_all                 ; flags and sleeping thwomps into the cells
        ldx #FLAG_COUNT-1
?flag   stx t_i
        jsr flag_stamp
        ldx t_i
        dex
        bpl ?flag
        ldx #THW_COUNT-1
?thw    stx t_i
        lda #5
        jsr thw_stamp
        ldx t_i
        dex
        bpl ?thw
        ldx #BAT_COUNT-1
?bat    stx t_i
        lda #7
        jsr bat_stamp
        ldx t_i
        dex
        bpl ?bat
        rts
.endp
t_i     dta 0

.proc bat_stamp                 ; bat X, A = stamp: 7 asleep, 0 gone
        pha
        lda bt_x,x
        sec
        sbc #8
        sta ox
        lda bt_y0,x
        sec
        sbc #8
        sta oy
        lda bt_y1,x
        sbc #0
        sta oy+1
        pla
        jmp stamp
.endp

.proc flag_stamp                ; flag X as it should look now
        jsr flag_block
        lda gone_flags,x
        bne ?none
        lda flag_rot,x
        beq ?upright
        lda #2
?upright
        clc
        adc #1
        cpx flag_now
        bne ?low
        adc #0                  ; carry set by the equal compare
?low    jmp stamp
?none   lda #0
        jmp stamp
.endp
.proc flag_block
        lda flag_x,x
        sec
        sbc #8
        sta ox
        lda flag_ylo,x
        sec
        sbc #8
        sta oy
        lda flag_yhi,x
        sbc #0
        sta oy+1
        rts
.endp
gone_flags :16 dta 0

.proc check_flags
        ldx #FLAG_COUNT-1
?each   cpx flag_now
        beq ?next
        far flag_yhi,?next
        lda gone_flags,x
        bne ?next
        stx t_i
        lda flag_x,x            ; body 16x16 above the pole's middle
        sta ox
        lda flag_ylo,x
        sec
        sbc #8
        sta oy
        lda flag_yhi,x
        sbc #0
        sta oy+1
        lda #12
        ldy #14
        jsr near
        bcs ?got
        ldx t_i
?next   dex
        bpl ?each
        rts
?got    ldx flag_now
        lda t_i
        sta flag_now
        cpx #$FF
        beq ?first
        jsr flag_stamp
?first  ldx flag_now
        jsr flag_stamp
        ldx flag_now
        lda flag_x,x
        sta ox
        lda flag_ylo,x
        sta oy
        lda flag_yhi,x
        sta oy+1
        lda #UP
        ldx #8
        jsr burst
        lda #SFX_flag
        sta fx_id
        rts
.endp

;------------------------------------------------------------------------------
; Thwomps. While they stand still they are part of the background.
;------------------------------------------------------------------------------
.proc thw_stamp                 ; thwomp X, A = stamp
        pha
        jsr thw_corner
        pla
        jmp stamp
.endp
.proc thw_corner
        lda th_x,x
        sec
        sbc #8
        sta ox
        lda th_y0,x
        sec
        sbc #8
        sta oy
        lda th_y1,x
        sbc #0
        sta oy+1
        rts
.endp
.proc thw_centre
        lda th_x,x
        sta ox
        lda th_y0,x
        sta oy
        lda th_y1,x
        sta oy+1
        rts
.endp

.proc thwomps_tick
        ldx #THW_COUNT-1
?each   stx t_i
        lda th_s,x
        beq ?awake
        cmp #1
        beq ?fall
        dec th_t,x
        bne ?next
        lda #0
        sta th_s,x
        lda #5
        jsr thw_stamp
        jmp ?next
?awake  lda th_x,x              ; in its column, or close enough for its row?
        sec
        sbc ax+1
        clc
        adc #4
        cmp #8
        bcc ?look
        far th_y1,?next
?look   jsr thw_look
        jmp ?next
?fall   jsr thw_move
?next   ldx t_i
        dex
        bpl ?each
        rts
.endp

; Look left, right, up and down; a wall or another thwomp hides the hero.
.proc thw_look
        lda adead
        bne ?no
        jsr thw_centre
        lda ay+1                ; level with the body?
        sec
        sbc #1
        sta t2
        lda ay+2
        sbc #0
        sta t3                  ; last body line
        sec
        lda t2
        sbc oy
        tay
        lda t3
        sbc oy+1
        bne ?column
        cpy #12
        bcs ?column
        lda ox
        cmp ax+1
        lda #LEFT
        bcs ?row
        lda #RIGHT
?row    sta t7
        jmp ray_row
?no     rts
?column lda ox                  ; above or below it?
        sec
        sbc ax+1
        clc
        adc #4
        cmp #8
        bcs ?no
        lda oy
        cmp ay+1
        lda oy+1
        sbc ay+2
        lda #DOWN
        bcc ?col
        lda #UP
?col    sta t7
        jmp ray_column
.endp

.proc ray_row                   ; same row: columns between ox and the hero
        lda oy
        sta py
        lda oy+1
        sta py+1
        lda ox
        cmp ax+1
        bcc ?left_first
        lda ax+1
        ldx ox
        jmp ?ordered
?left_first
        ldx ax+1
?ordered
        stx t6                  ; right end
        sta px
        sta t5                  ; left end
?step   lda px
        cmp t6
        bcs ?clear
        jsr at_hook
        bne ?no
        lda px
        clc
        adc #8
        sta px
        jmp ?step
?clear  ldy #THW_COUNT-1        ; another thwomp in between?
?other  cpy t_i
        beq ?next
        lda th_x,y
        cmp t5
        bcc ?next
        cmp t6
        bcs ?next
        sec
        lda th_y0,y
        sbc oy
        tax
        lda th_y1,y
        sbc oy+1
        jsr within8
        bcs ?no
?next   dey
        bpl ?other
        jmp thw_start
?no     rts
.endp

.proc within8                   ; |A:X| < 8 -> carry set
        cmp #0
        beq ?pos
        cmp #$FF
        bne ?no
        cpx #<-7
        rts
?pos    cpx #8
        bcs ?no
        sec
        rts
?no     clc
        rts
.endp

.proc ray_column
        lda ox
        sta px
        lda oy
        sta py
        lda oy+1
        sta py+1
        jsr cell_of
        sty t5
        stx t6
        lda t2                  ; the body's last line
        sta py
        lda t3
        sta py+1
        jsr cell_of
        cpy t5
        bcs ?down
        tya                     ; order the rows
        ldy t5
        sta t5
?down   sty t4
        ldx t6
        ldy t5
        cpx #8
        bcs ?high
?low    lda hook_l,y
        and bit12,x
        bne ?no
        cpy t4
        iny
        bcc ?low
        bcs ?clear
?high   lda hook_h,y
        and bit12,x
        bne ?no
        cpy t4
        iny
        bcc ?high
?clear  ldy #THW_COUNT-1
?other  cpy t_i
        beq ?next
        lda th_x,y
        sec
        sbc ox
        clc
        adc #7
        cmp #15
        bcs ?next
        ; between thwomp and hero when it is on the hero's side of us and
        ; on our side of the hero
        lda th_y0,y
        cmp oy
        lda th_y1,y
        sbc oy+1
        lda #0
        rol
        sta t6                  ; 1: at or below us
        lda th_y0,y
        cmp ay+1
        lda th_y1,y
        sbc ay+2
        lda #0
        rol
        eor t6                  ; differs: between the two
        bne ?no
?next   dey
        bpl ?other
        jmp thw_start
?no     rts
.endp

.proc thw_start
        ldx t_i
        lda t7
        sta th_d,x
        lda #1
        sta th_s,x
        lda #0
        sta th_v0,x
        sta th_v1,x
        sta th_f,x
        jmp thw_stamp           ; leave the background empty
.endp

.proc thw_move
        clc                     ; 1000 px/s2 up to 300 px/s
        lda th_v0,x
        adc #102
        sta th_v0,x
        lda th_v1,x
        adc #0
        cmp #6
        bcc ?ok
        lda #0
        sta th_v0,x
        lda #6
?ok     sta th_v1,x
        lda th_d,x
        cmp #UP
        beq ?up
        cmp #DOWN
        beq ?down
        cmp #LEFT
        beq ?left
        clc
        lda th_f,x
        adc th_v0,x
        sta th_f,x
        lda th_x,x
        adc th_v1,x
        sta th_x,x
        jmp ?test
?left   sec
        lda th_f,x
        sbc th_v0,x
        sta th_f,x
        lda th_x,x
        sbc th_v1,x
        sta th_x,x
        jmp ?test
?down   clc
        lda th_f,x
        adc th_v0,x
        sta th_f,x
        lda th_y0,x
        adc th_v1,x
        sta th_y0,x
        bcc ?test
        inc th_y1,x
        bne ?test
?up     sec
        lda th_f,x
        sbc th_v0,x
        sta th_f,x
        lda th_y0,x
        sbc th_v1,x
        sta th_y0,x
        bcs ?test
        dec th_y1,x
?test   jsr thw_centre
        ldx t_i
        ldy th_d,x
        lda th_x,x              ; two corners of the front
        clc
        adc front1x,y
        sta px
        lda front1y,y
        jsr ?line
        jsr at_hook
        bne ?hit
        ldx t_i
        ldy th_d,x
        lda th_x,x
        clc
        adc front2x,y
        sta px
        lda front2y,y
        jsr ?line
        jsr at_hook
        bne ?hit
        ldy #THW_COUNT-1        ; other thwomps
?other  cpy t_i
        beq ?next
        lda th_x,y
        sec
        sbc ox
        clc
        adc #15
        cmp #31
        bcs ?next
        sec
        lda th_y0,y
        sbc oy
        tax
        lda th_y1,y
        sbc oy+1
        beq ?above
        cmp #$FF
        bne ?next
        cpx #<-15
        bcs ?hit
        bcc ?next
?above  cpx #16
        bcc ?hit
?next   dey
        bpl ?other
        rts
?hit    ldx t_i                 ; shafts and blocks share the 16-pixel grid
        ldy th_d,x
        cpy #UP
        bcs ?vertical
        lda th_x,x
        clc
        adc settle,y
        and #$F0
        ora #8
        sta th_x,x
        jmp ?sleep
?vertical
        lda th_y0,x
        clc
        adc settle,y
        sta th_y0,x
        lda th_y1,x
        adc settleh,y
        sta th_y1,x
        lda th_y0,x
        and #$F0
        ora #8
        sta th_y0,x
?sleep  lda #2
        sta th_s,x
        lda #35
        sta th_t,x
        lda #6
        jsr thw_stamp
        ldx t_i
        jsr thw_centre
        lda #4
        ldx #6
        jsr burst
        lda #SFX_thwomp
        sta fx_id
        rts
?line   bmi ?neg
        clc
        adc oy
        sta py
        lda oy+1
        adc #0
        sta py+1
        rts
?neg    clc
        adc oy
        sta py
        lda oy+1
        adc #$FF
        sta py+1
        rts
.endp
front1x dta -8,7,-8,-8
front1y dta -8,-8,-8,7
front2x dta -8,7,7,7
front2y dta 7,7,-8,7
settle  dta 7,-8,7,-8           ; back out of the wall, then onto the grid
settleh dta 0,$FF,0,$FF

;------------------------------------------------------------------------------
.proc movers_tick               ; 32 px/s, bouncing between walls
        ldx #MOVER_COUNT-1
?each   stx t_i
        lda mo_d,x
        cmp #UP
        beq ?up
        cmp #DOWN
        beq ?down
        cmp #LEFT
        beq ?left
        clc
        lda mo_xf,x
        adc #164
        sta mo_xf,x
        bcc ?next               ; still on the same pixel
        inc mo_x,x
        jmp ?test
?left   sec
        lda mo_xf,x
        sbc #164
        sta mo_xf,x
        bcs ?next
        dec mo_x,x
        jmp ?test
?down   clc
        lda mo_yf,x
        adc #164
        sta mo_yf,x
        bcc ?next
        inc mo_y0,x
        bne ?test
        inc mo_y1,x
        jmp ?test
?up     sec
        lda mo_yf,x
        sbc #164
        sta mo_yf,x
        bcs ?next
        lda mo_y0,x
        bne ?lowy
        dec mo_y1,x
?lowy   dec mo_y0,x
?test   ldy mo_d,x
        lda mo_x,x
        clc
        adc edge_x,y
        sta px
        clc
        lda edge_y,y
        bmi ?neg
        adc mo_y0,x
        sta py
        lda mo_y1,x
        adc #0
        jmp ?set
?neg    adc mo_y0,x
        sta py
        lda mo_y1,x
        adc #$FF
?set    sta py+1
        jsr at_hook
        beq ?next
        ldx t_i
        lda mo_d,x
        eor #1
        sta mo_d,x
?next   ldx t_i
        dex
        bmi ?done
        jmp ?each
?done   rts
.endp
edge_x  dta -6,5,0,0
edge_y  dta 0,0,-6,5

;------------------------------------------------------------------------------
.proc cannons_tick
        ldx #CANNON_COUNT-1
?each   stx t_i
        dec ca_t,x
        bne ?next
        lda #50                 ; one shot a second...
        sta ca_t,x
        sec                     ; ...while within 120 pixels of the camera
        lda cannon_ylo,x
        sbc cam
        tay
        lda cannon_yhi,x
        sbc cam+1
        bne ?next
        cpy #VIEW_H
        bcs ?next
        jsr free_ball
        bcc ?next
        ldx t_i
        lda cannon_rot,x
        beq ?upleft
        lda cannon_x,x
        clc
        adc #7
        sta ba_x,y
        lda cannon_ylo,x
        adc #7
        sta ba_y0,y
        lda cannon_yhi,x
        adc #0
        sta ba_y1,y
        lda #<905               ; 250 px/s at 45 degrees
        sta ba_vx0,y
        sta ba_vy0,y
        lda #>905
        sta ba_vx1,y
        sta ba_vy1,y
        bne ?sound
?upleft lda cannon_x,x
        sec
        sbc #7
        sta ba_x,y
        lda cannon_ylo,x
        sbc #7
        sta ba_y0,y
        lda cannon_yhi,x
        sbc #0
        sta ba_y1,y
        lda #<-905
        sta ba_vx0,y
        sta ba_vy0,y
        lda #>-905
        sta ba_vx1,y
        sta ba_vy1,y
?sound  lda #SFX_cannon
        sta fx_id
?next   ldx t_i
        dex
        bmi ?done
        jmp ?each
?done   rts
.endp

.proc free_ball                 ; Y = slot, carry set when there is one
        ldy #BALLS-1
?find   lda ba_on,y
        beq ?got
        dey
        bpl ?find
        clc
        rts
?got    sta ba_xf,y
        sta ba_yf,y
        lda #1
        sta ba_on,y
        sec
        rts
.endp

.proc balls_tick
        ldx #BALLS-1
?each   stx t_i
        lda ba_on,x
        bne ?live
        jmp ?next
?live   lda ba_vx1,x            ; drag 200 px/s2
        bmi ?left
        lda ba_vx0,x
        sec
        sbc #20
        sta ba_vx0,x
        lda ba_vx1,x
        sbc #0
        sta ba_vx1,x
        bpl ?fall
?zero   lda #0
        sta ba_vx0,x
        sta ba_vx1,x
        beq ?fall
?left   lda ba_vx0,x
        clc
        adc #20
        sta ba_vx0,x
        lda ba_vx1,x
        adc #0
        sta ba_vx1,x
        bpl ?zero
?fall   lda ba_vy0,x            ; gravity 400 px/s2
        clc
        adc #41
        sta ba_vy0,x
        bcc ?move
        inc ba_vy1,x
?move   clc
        lda ba_xf,x
        adc ba_vx0,x
        sta ba_xf,x
        lda ba_x,x
        adc ba_vx1,x
        sta ba_x,x
        sta ox
        ldy #0
        lda ba_vy1,x
        bpl ?plus
        dey
?plus   sty t1
        clc
        lda ba_yf,x
        adc ba_vy0,x
        sta ba_yf,x
        lda ba_y0,x
        adc ba_vy1,x
        sta ba_y0,x
        sta oy
        lda ba_y1,x
        adc t1
        sta ba_y1,x
        sta oy+1
        ldy #3                  ; four points of the 4-pixel circle
?point  sty t7
        lda ox
        clc
        adc round_x,y
        sta px
        lda round_y,y
        jsr thw_move.?line
        jsr at_hook
        bne ?hit
        ldy t7
        dey
        bpl ?point
        jmp ?next
?hit    ldx t_i
        lda #0
        sta ba_on,x
        lda #4
        ldx #5
        jsr burst
        lda #SFX_thwomp
        sta fx_id
?next   ldx t_i
        dex
        bmi ?done
        jmp ?each
?done   rts
.endp
round_x dta -4,3,0,0
round_y dta 0,0,-4,3

;------------------------------------------------------------------------------
; Bats: asleep until they see the hero, then drift after him.
;------------------------------------------------------------------------------
.proc bats_tick
        inc bat_turn
        ldx #BAT_COUNT-1
?each   stx t_i
        lda bt_s,x
        bmi ?next
        beq ?asleep
        cmp #2
        bne ?fly
        dec bt_t,x
        bne ?next
        lda #1
        sta bt_s,x
        lda #0                  ; active always starts by dropping
        sta bt_vy0,x
        lda #164
        sta bt_vy0,x
        lda #0
        sta bt_vy1,x
?fly    jsr bat_fly
        jmp ?next
?asleep txa                     ; each looks around every fourth step
        eor bat_turn
        and #3
        bne ?next
        jsr bat_sees
        bcc ?next
        ldx t_i
        lda #1
        sta bt_s,x
        lda #164                ; 32 px/s down
        sta bt_vy0,x
        lda #0
        jsr bat_stamp
?next   ldx t_i
        dex
        bmi ?done
        jmp ?each
?done   rts
.endp

.proc bat_centre
        lda bt_x,x
        sta ox
        lda bt_y0,x
        sta oy
        lda bt_y1,x
        sta oy+1
        rts
.endp

; Walk the line to the hero in 16 steps when he is on the same screen.
.proc bat_sees
        jsr bat_centre
        sec
        lda pcy
        sbc oy
        sta t4
        lda pcy+1
        sbc oy+1
        sta t5
        beq ?near
        cmp #$FF
        beq ?near
        clc
        rts
?near   lda #0
        sta t6                  ; fractions
        sta t7
        lda ox
        sta px
        lda oy
        sta py
        lda oy+1
        sta py+1
        lda #16
        sta lcnt2
        sec
        lda ax+1
        sbc ox
        sta t2                  ; dx, sign from the borrow
        lda #0
        sbc #0
        sta t3
?step   clc                     ; px += dx/16, py += dy/16 with fractions
        lda t6
        adc t2
        sta t6
        lda t3
        adc #0
        sta t1                  ; units of 256/16
        jsr ?spread_x
        clc
        lda t7
        adc t4
        sta t7
        lda t5
        adc #0
        sta t1
        jsr ?spread_y
        jsr at_wall
        bne ?blocked
        dec lcnt2
        bne ?step
        sec
        rts
?blocked
        clc
        rts
?spread_x                       ; t1:t6 holds the remainder; move 1/16 of it
        lda t1
        asl
        asl
        asl
        asl
        sta t0
        lda t6
        lsr
        lsr
        lsr
        lsr
        ora t0
        clc
        adc px
        sta px
        lda t6
        and #15
        sta t6
        rts
?spread_y
        ldx #0
        lda t1
        bpl ?pos
        dex
?pos    asl
        asl
        asl
        asl
        sta t0
        lda t7
        lsr
        lsr
        lsr
        lsr
        ora t0
        clc
        adc py
        sta py
        txa
        adc py+1
        sta py+1
        lda t7
        and #15
        sta t7
        rts
.endp
lcnt2   dta 0
bat_turn dta 0

.proc bat_fly
        jsr bat_centre
        sec                     ; vector to the hero
        lda ax+1
        sbc ox
        sta t2
        lda #0
        sbc #0
        sta t3
        sec
        lda pcy
        sbc oy
        sta t4
        lda pcy+1
        sbc oy+1
        sta t5
        jsr unit                ; t2/t3 and t4/t5 become 0..255 with a sign
        ldx t_i
        lda t2
        jsr ?small
        ldy t3
        bmi ?left
        clc
        adc bt_vx0,x
        sta bt_vx0,x
        bcc ?y
        inc bt_vx1,x
        jmp ?y
?left   sta t0
        lda bt_vx0,x
        sec
        sbc t0
        sta bt_vx0,x
        bcs ?y
        dec bt_vx1,x
?y      lda t4
        jsr ?small
        ldy t5
        bmi ?up
        clc
        adc bt_vy0,x
        sta bt_vy0,x
        bcc ?limit
        inc bt_vy1,x
        jmp ?limit
?up     sta t0
        lda bt_vy0,x
        sec
        sbc t0
        sta bt_vy0,x
        bcs ?limit
        dec bt_vy1,x
?limit  lda bt_vx0,x            ; above 32 px/s: lose 1/64 a tick
        sta t0
        lda bt_vx1,x
        sta t1
        jsr ?abs4
        sta t6
        lda bt_vy0,x
        sta t0
        lda bt_vy1,x
        sta t1
        jsr ?abs4
        cmp t6
        bcs ?order
        ldy t6
        sta t6
        tya
?order  sta t7
        lda t6
        lsr
        adc t7
        cmp #43
        bcc ?moved
        jsr bat_drag
?moved  jsr bat_move
        rts
?small  lsr                     ; 64 px/s2 = 6.5: q/32 - q/128
        lsr
        lsr
        lsr
        lsr
        sta t0
        lsr
        lsr
        sta t1
        lda t0
        sec
        sbc t1
        rts
?abs4   lda t1                  ; |t1:t0| / 4
        bpl ?plus
        sec
        lda #0
        sbc t0
        sta t0
        lda #0
        sbc t1
        sta t1
?plus   lsr t1
        ror t0
        lsr t1
        ror t0
        lda t0
        rts
.endp

.proc bat_drag
        lda bt_vx0,x
        ldy bt_vx1,x
        jsr ?part
        sec
        lda bt_vx0,x
        sbc t0
        sta bt_vx0,x
        lda bt_vx1,x
        sbc t1
        sta bt_vx1,x
        lda bt_vy0,x
        ldy bt_vy1,x
        jsr ?part
        sec
        lda bt_vy0,x
        sbc t0
        sta bt_vy0,x
        lda bt_vy1,x
        sbc t1
        sta bt_vy1,x
        rts
?part   sta t0
        sty t1
        ldy #6
?s      lda t1
        cmp #$80
        ror t1
        ror t0
        dey
        bne ?s
        rts
.endp

.proc bat_move                  ; 8x4 body, stops at walls
        ldx t_i
        clc
        lda bt_xf,x
        adc bt_vx0,x
        sta bt_xf,x
        lda bt_x,x
        sta t6
        adc bt_vx1,x
        sta bt_x,x
        sta px
        lda bt_vx1,x
        bmi ?l
        lda #3
        bne ?sx
?l      lda #-4
?sx     clc
        adc px
        sta px
        lda bt_y0,x
        sta py
        lda bt_y1,x
        sta py+1
        jsr at_hook
        beq ?vert
        ldx t_i
        lda t6
        sta bt_x,x
        lda #0
        sta bt_vx0,x
        sta bt_vx1,x
?vert   ldx t_i
        ldy #0
        lda bt_vy1,x
        bpl ?plus
        dey
?plus   sty t1
        lda bt_y0,x
        sta t6
        lda bt_y1,x
        sta t7
        clc
        lda bt_yf,x
        adc bt_vy0,x
        sta bt_yf,x
        lda bt_y0,x
        adc bt_vy1,x
        sta bt_y0,x
        sta oy
        lda bt_y1,x
        adc t1
        sta bt_y1,x
        sta oy+1
        lda bt_x,x
        sta px
        lda t1
        bmi ?u
        lda #1
        bne ?sy
?u      lda #-2
?sy     jsr thw_move.?line
        jsr at_hook
        beq ?done
        ldx t_i
        lda t6
        sta bt_y0,x
        lda t7
        sta bt_y1,x
        lda #0
        sta bt_vy0,x
        sta bt_vy1,x
?done   rts
.endp

; Vector t3:t2, t5:t4 (signed) to unit length: t2, t4 = 0..255, t3/t5 keep
; the sign. Length is taken as max + 3/8 min.
.proc unit
        ldx #0
        jsr ?abs
        ldx #2
        jsr ?abs
?fit    lda t3
        ora t5
        and #$7F
        bne ?half
        lda t2
        ora t4
        bpl ?small
?half   jsr ?shift
        jmp ?fit
?small  lda t2
        cmp t4
        bcs ?x_big
        lsr
        sta t0
        lsr
        clc
        adc t0
        lsr
        adc t4
        jmp ?len
?x_big  lda t4
        lsr
        sta t0
        lsr
        clc
        adc t0
        lsr
        adc t2
?len    sta t1
        bne ?div
        inc t1
?div    lda t2
        jsr ?ratio
        sta t2
        lda t4
        jsr ?ratio
        sta t4
        rts
?abs    lda t3,x
        bpl ?pos
        sec
        lda #0
        sbc t2,x
        sta t2,x
        lda #0
        sbc t3,x
        ora #$80                ; remember the sign in bit 7
        sta t3,x
?pos    rts
?shift  lda t3
        and #$80
        sta t0
        lda t3
        and #$7F
        lsr
        ror t2
        ora t0
        sta t3
        lda t5
        and #$80
        sta t0
        lda t5
        and #$7F
        lsr
        ror t4
        ora t0
        sta t5
        rts
?ratio  cmp t1                  ; A*256/t1
        bcs ?one
        ldx #8
        ldy #0
        sty t0
?bit    asl
        bcs ?sub
        cmp t1
        bcc ?zero
?sub    sbc t1
        sec
?zero   rol t0
        dex
        bne ?bit
        lda t0
        rts
?one    lda #$FF
        rts
.endp

; A hook in flight against bats and the boss. Carry set when it broke.
.proc hook_enemies
        ldx #BAT_COUNT-1
?bat    lda bt_s,x
        cmp #1
        beq ?try
        cmp #0
        bne ?next
?try    stx t7
        jsr bat_centre
        lda ox
        sec
        sbc hx
        clc
        adc #7
        cmp #15
        bcs ?next
        jsr ?dy
        cpx #<-8
        bcs ?close
        cpx #9
        bcc ?close
?nextx  ldx t7
?next   ldx t7
        dex
        bmi ?boss
        stx t7
        jmp ?bat
?close  tay                     ; high byte 0 or $FF only
        beq ?hit
        iny
        bne ?nextx
?hit    ldx t7
        lda bt_s,x
        bne ?up                 ; asleep: take it out of the background
        txa
        pha
        lda #0
        jsr bat_stamp
        pla
        tax
        stx t7
        jsr bat_centre
?up     ldy gdir
        lda knock_x,y           ; 100 px/s away from the hook
        clc
        adc bt_vx1,x
        sta bt_vx1,x
        lda knock_y,y
        clc
        adc bt_vy1,x
        sta bt_vy1,x
        lda #2
        sta bt_s,x
        lda #10
        sta bt_t,x
        dec bt_h,x
        php
        lda #SFX_bat
        sta fx_id
        lda gdir
        eor #1
        ldx #5
        jsr burst
        plp
        bne ?alive
        ldx t7
        lda #$FF
        sta bt_s,x
        lda #4
        ldx #10
        jsr burst
?alive  jsr hook_break
        sec
        rts
?boss   lda boss_on
        beq ?none
        lda boss_actor+adead-actor
        bne ?none
        lda boss_actor+ax+1-actor
        sta ox
        sec
        sbc hx
        clc
        adc #7
        cmp #15
        bcs ?none
        sec
        lda boss_actor+ay+1-actor
        sbc #6
        sta oy
        lda boss_actor+ay+2-actor
        sbc #0
        sta oy+1
        jsr ?dy
        tay
        beq ?low
        iny
        bne ?none
        cpx #<-9
        bcc ?none
        bcs ?strike
?low    cpx #10
        bcs ?none
?strike jsr boss_hit
        jsr hook_break
        sec
        rts
?none   clc
        rts
?dy     sec
        lda oy
        sbc hy
        tax
        lda oy+1
        sbc hy+1
        rts
.endp
knock_x dta -2,2,0,0
knock_y dta 0,0,-2,2

;------------------------------------------------------------------------------
; Puffs
;------------------------------------------------------------------------------
; X puffs from ox/oy; A = direction they lean to, 4 = every way.
.proc burst
        sta t5
        stx t6
?more   jsr ?slot
        lda #24
        sta pf_t,x
        lda #0
        sta pf_k,x
        jsr ?random
        lda t1
        sta pf_vx0,x
        lda t2
        sta pf_vx1,x
        jsr ?random
        lda t1
        sta pf_vy0,x
        lda t2
        sta pf_vy1,x
        ldy t5
        cpy #4
        beq ?next
        lda lean_x,y
        clc
        adc pf_vx1,x
        sta pf_vx1,x
        lda lean_y,y
        clc
        adc pf_vy1,x
        sta pf_vy1,x
?next   dec t6
        bne ?more
        rts
?random lda RANDOM              ; -1 .. +1 pixels a tick
        sta t1
        lda #0
        sta t2
        lda RANDOM
        bmi ?neg
        rts
?neg    dec t2
        rts
?slot   ldx pf_next
        inx
        cpx #PUFFS
        bcc ?ok
        ldx #0
?ok     stx pf_next
        lda ox
        sta pf_x,x
        lda oy
        sta pf_y0,x
        lda oy+1
        sta pf_y1,x
        lda #0
        sta pf_xf,x
        sta pf_yf,x
        rts
.endp
lean_x  dta -1,1,0,0
lean_y  dta 0,0,-1,1

.proc bubble
        jsr burst.?slot
        lda #48
        sta pf_t,x
        lda #1
        sta pf_k,x
        lda RANDOM
        and #31
        sec
        sbc #16
        sta pf_vx0,x
        lda #0
        sbc #0
        sta pf_vx1,x
        lda RANDOM              ; 20..40 px/s up
        and #63
        eor #$FF
        sec
        sbc #110
        sta pf_vy0,x
        lda #$FF
        sta pf_vy1,x
        rts
.endp

.proc puffs_tick
        ldx #PUFFS-1
?each   lda pf_t,x
        beq ?next
        dec pf_t,x
        clc
        lda pf_xf,x
        adc pf_vx0,x
        sta pf_xf,x
        lda pf_x,x
        adc pf_vx1,x
        sta pf_x,x
        cmp #165
        bcc ?in
        cmp #250
        bcs ?in
        lda #0
        sta pf_t,x
?in     ldy #0
        lda pf_vy1,x
        bpl ?plus
        dey
?plus   sty t0
        clc
        lda pf_yf,x
        adc pf_vy0,x
        sta pf_yf,x
        lda pf_y0,x
        adc pf_vy1,x
        sta pf_y0,x
        lda pf_y1,x
        adc t0
        sta pf_y1,x
?next   dex
        bpl ?each
        rts
.endp

;------------------------------------------------------------------------------
; Everything that kills the hero.
;------------------------------------------------------------------------------
.proc deadly_tick
        lda adead
        beq ?alive
?done0  rts
?alive  ; spikes and cannons: 14x14 inside their cell
        jsr left_foot
        jsr ?pair
        bne ?kill
        jsr right_foot
        jsr ?pair
        bne ?kill
        ; lava, with the four corners
        lda ay+2
        cmp #>[1988+128]
        bcc ?movers
        cmp #>[2468+128+256]
        bcs ?movers
        jsr left_foot
        jsr ?lava
        bcs ?kill
        jsr right_foot
        jsr ?lava
        bcc ?movers
?kill   jmp kill_hero
?movers ldx #MOVER_COUNT-1
?mov    far mo_y1,?nomov
        stx t_i
        lda mo_x,x
        sta ox
        lda mo_y0,x
        sta oy
        lda mo_y1,x
        sta oy+1
        lda #10
        ldy #12
        jsr near
        bcs ?kill
        ldx t_i
?nomov  dex
        bpl ?mov
        ldx #THW_COUNT-1
?thw    far th_y1,?nothw
        stx t_i
        jsr thw_centre
        lda #12
        ldy #14
        jsr near
        bcs ?kill
        ldx t_i
?nothw  dex
        bpl ?thw
        ldx #BALLS-1
?ball   lda ba_on,x
        beq ?noball
        stx t_i
        lda ba_x,x
        sta ox
        lda ba_y0,x
        sta oy
        lda ba_y1,x
        sta oy+1
        lda #7
        ldy #9
        jsr near
        bcs ?kill
        ldx t_i
?noball dex
        bpl ?ball
        ldx #BAT_COUNT-1
?bat    lda bt_s,x
        bmi ?nobat
        stx t_i
        jsr bat_centre
        lda #8
        ldy #8
        jsr near
        bcs ?killb
        ldx t_i
?nobat  dex
        bpl ?bat
        lda boss_on
        beq ?done
        lda boss_actor+adead-actor
        bne ?done
        lda boss_actor+ax+1-actor
        sta ox
        sec
        lda boss_actor+ay+1-actor
        sbc #6
        sta oy
        lda boss_actor+ay+2-actor
        sbc #0
        sta oy+1
        lda #8
        ldy #12
        jsr near
        bcs ?killb
?done   rts
?killb  jmp kill_hero

?pair   jsr ?bottom
        jsr ?spike
        bne ?yes
        jsr ?top
?spike  lda py                  ; the outer pixel of the cell is safe
        and #15
        beq ?safe
        cmp #15
        beq ?safe
        lda px
        and #15
        beq ?safe
        cmp #15
        beq ?safe
        jmp at_kill
?safe   lda #0
?yes    rts
?lava   jsr ?bottom
        jsr in_lava
        bcs ?yes
        jsr ?top
        jmp in_lava
?bottom sec
        lda ay+1
        sbc #1
        sta py
        lda ay+2
        sbc #0
        sta py+1
        rts
?top    sec
        lda ay+1
        sbc #12
        sta py
        lda ay+2
        sbc #0
        sta py+1
        rts
.endp
