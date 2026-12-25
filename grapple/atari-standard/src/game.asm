;==============================================================================
; One play: from the menu to the end (stages.ts, storyboard.ts)
;==============================================================================
game    ldx #15                 ; a new game has every flag
        lda #0
?flags  sta gone_flags,x
        dex
        bpl ?flags
        lda #1
        jsr play_song
        lda #0
        sta quit
        jsr load_stage
.proc game_loop
?tick   jsr one_tick
        jsr world_tick
        lda ticks               ; late? play the missing steps, draw once
        beq ?draw
        inc late
        cmp #4
        bcc ?tick
        lda #1
        sta ticks
?draw   jsr render
        jsr tell_story
        lda quit
        beq ?tick
        lda #0
        jsr play_song
        rts
.endp

.proc world_tick
        lda joynew
        and #$40
        beq ?play
        jsr pause
?play   jsr hero_keys
        lda story               ; no control while being talked to
        cmp #1
        bne ?free
        lda #0
        sta akeys
?free   jsr actor_tick
        jsr body_centre
        jsr boss_tick
        jsr thwomps_tick
        jsr movers_tick
        jsr cannons_tick
        jsr balls_tick
        jsr bats_tick
        jsr puffs_tick
        jsr check_flags
        jsr deadly_tick
        jmp follow
.endp

; Bodies and puffs go on while the dialogue box is open.
.proc world_idle
        lda page
        bne ?none
        lda #0
        sta akeys
        jsr actor_tick
        jsr body_centre
        jsr boss_tick
        jsr puffs_tick
        jsr follow
        jmp render
?none   rts
.endp

;------------------------------------------------------------------------------
.proc load_stage
        jsr wait_shown
        lda #0
        sta story
        sta locked
        sta fade
        sta shake
        sta s_hy
        sta s_hy+1
        jsr blank
        jsr door_open
        jsr unstamp_thwomps
        jsr reset_things
        jsr boss_reset
        ldx #72                 ; one room below the web game's start, which
        lda #<[240+128]         ; is open at the top; see tools/world.py
        ldy #>[240+128]
        jsr place_hero
        ldx flag_now
        cpx #FLAG_COUNT
        bcs ?entry
        ldy flag_yhi,x
        lda flag_ylo,x
        clc
        adc #7
        bcc ?same
        iny
?same   pha
        lda flag_x,x
        tax
        pla
        jsr place_hero
?entry  lda hardmode            ; hard mode: a used flag and all above it go
        beq ?flags
        ldy flag_now
        ldx #FLAG_COUNT-1
?gone   lda #0
        cpy #$FF
        beq ?keep
        stx t0
        cpy t0
        bcc ?keep
        lda #1
?keep   sta gone_flags,x
        dex
        bpl ?gone
        lda #$FF
        sta flag_now
?flags  jsr body_centre
        jsr follow
        lda cam
        sta ccam                ; stamps draw into the lines they will find
        lda cam+1
        sta ccam+1
        jsr stamp_all
        jsr redraw_all
        lda #0
        sta ticks
        jmp render
.endp

.proc door_open
        ldx #DOOR_COUNT-1
?l      lda door_lo,x
        sta p0
        lda door_hi,x
        sta p0+1
        ldy #0
        lda door_old,x
        sta (p0),y
        dex
        bpl ?l
        ldx #1
?walls  lda wall_h+230,x        ; map rows 223, 224: the gap is column 8
        and #$FE
        sta wall_h+230,x
        lda hook_h+230,x
        and #$FE
        sta hook_h+230,x
        dex
        bpl ?walls
        rts
.endp
.proc door_close
        ldx #DOOR_COUNT-1
?l      lda door_lo,x
        sta p0
        lda door_hi,x
        sta p0+1
        ldy #0
        lda door_new,x
        sta (p0),y
        dex
        bpl ?l
        ldx #1
?walls  lda wall_h+230,x
        ora #1
        sta wall_h+230,x
        lda hook_h+230,x
        ora #1
        sta hook_h+230,x
        dex
        bpl ?walls
        ; redraw what is held in the rings of world lines 3680..3728
        lda #<[3552+128-8]
        sta p2
        lda #>[3552+128-8]
        sta p2+1
        ldy #48
?line   tya
        pha
        sec
        lda p2
        sbc ccam
        tax
        lda p2+1
        sbc ccam+1
        bne ?skip
        cpx #VIEW_H
        bcs ?skip
        lda #1
        sta lcount
        jsr background
        jmp ?next
?skip   inc p2
        bne ?next
        inc p2+1
?next   pla
        tay
        dey
        bne ?line
        rts
.endp

; Camera: the hero 128 lines below the top, never past the floor.
.proc follow
        sec
        lda ay+1
        sbc #128
        sta cam
        lda ay+2
        sbc #0
        sta cam+1
        lda cam
        cmp #<CAM_MAX
        lda cam+1
        sbc #>CAM_MAX
        bcs ?floor
        lda locked
        beq ?shake
?floor  lda #<CAM_MAX
        sta cam
        lda #>CAM_MAX
        sta cam+1
?shake  lda shake
        beq ?done
        lda RANDOM
        and #7
        sta t0
        sec
        lda cam
        sbc t0
        sta cam
        bcs ?done
        dec cam+1
?done   rts
.endp

;------------------------------------------------------------------------------
; storyboard.ts
;------------------------------------------------------------------------------
.proc tell_story
        lda adead
        bne ?death
        lda boss_actor+adead-actor
        beq ?go_on
        jmp ?win
?go_on  lda story
        beq ?gameplay
        cmp #1
        beq ?intro
        rts

?death  lda #SFX_glitch
        sta fx_id
        lda m_song
        pha
        lda #0
        sta m_song
        lda #50
        sta shake
?rattle jsr one_tick
        jsr actor_tick
        jsr puffs_tick
        jsr follow
        jsr render
        dec shake
        bne ?rattle
        pla
        sta m_song
        cmp #1
        beq ?caves
        lda #1
        jsr play_song
?caves  jmp load_stage

?gameplay                       ; y > 3618: the room closes
        lda ay+1
        cmp #<[3618+128]
        lda ay+2
        sbc #>[3618+128]
        bcc ?nothing
        lda #1
        sta story
        sta aflip
        jsr door_close
        lda #120                ; centre of the closed gap
        sta ox
        lda #<[3584+128]
        sta oy
        lda #>[3584+128]
        sta oy+1
        lda #DOWN
        ldx #8
        jsr burst
        lda #0
        jsr play_song
        lda #100
        sta st_time
?nothing
        rts

?intro  lda ay+1
        cmp #<[3760+128]
        lda ay+2
        sbc #>[3760+128]
        bcc ?high
        lda #1
        sta locked
?high   lda seenboss
        bne ?fight
        dec st_time
        bne ?nothing
        lda #TALK_d
        jsr talk
        lda #1
        sta seenboss
        lda #25
        jsr idle_for
?fight  lda locked              ; both must stand in the room
        beq ?nothing
        lda #2
        sta story
        jsr play_song
        jmp boss_start

?win    lda #0
        jsr play_song
        lda #100
        jsr idle_for
        lda #TALK_w
        jsr talk
        lda #250                ; five seconds of shaking into white
        sta shake
?fade   jsr one_tick
        jsr puffs_tick
        jsr follow
        jsr render
        lda shake
        lsr
        lsr
        lsr
        lsr
        eor #15
        and #$0E
        sta fade
        lda shake
        and #31
        bne ?nosound
        lda #SFX_glitch
        sta fx_id
?nosound
        dec shake
        bne ?fade
        lda #150
        sta st_time
?white  jsr one_tick
        dec st_time
        bne ?white
        lda #1
        sta quit
        rts
.endp
; Say the texts from number A of talk_lo/hi on (tools/build.py), up to a 0.
.proc talk
        sta talk_i
?next   ldy talk_i
        ldx talk_hi,y
        beq ?done
        lda talk_lo,y
        jsr say
        inc talk_i
        bne ?next
?done   lda page
        bne ?page
        jmp dialog_end
?page   rts
.endp
talk_i  dta 0

.proc idle_for                  ; A ticks
        sta idle_t
?l      jsr one_tick
        jsr world_idle
        dec idle_t
        bne ?l
        rts
.endp
idle_t  dta 0

;------------------------------------------------------------------------------
; START or Esc: silence and a still picture until it is pressed again.
.proc pause
        lda m_song
        pha
        lda #0
        sta m_song
?wait   jsr one_tick
        lda joynew
        and #$40
        beq ?wait
        pla
        sta m_song
        rts
.endp

;------------------------------------------------------------------------------
; Draw everything that moves into the hidden ring and queue it for display.
;------------------------------------------------------------------------------
.proc render
        jsr wait_shown
        jsr scroll
        ldx back
        lda flip_hi,x
        sta bufhi
        jsr restore
        lda #0
        sta s_en
        sta s_ra
        sta s_rb
        sta s_ra+1
        sta s_rb+1
        sta s_hy
        sta s_hy+1
        lda page
        beq ?things
        jmp present
?things ldx #PUFFS-1
?puff   lda pf_t,x
        beq ?nopuff
        stx t_i
        jsr draw_puff
        ldx t_i
?nopuff dex
        bpl ?puff
        jsr zone_mode
        ldx #MOVER_COUNT-1
?mov    stx t_i
        lda mo_x,x
        sta ox
        lda mo_y0,x
        sec
        sbc #8
        sta oy
        lda mo_y1,x
        sbc #0
        sta oy+1
        jsr in_view
        bcc ?nomov
        jsr draw_mover
?nomov  ldx t_i
        dex
        bpl ?mov
        ldx #THW_COUNT-1
?thw    stx t_i
        jsr draw_thwomp
        ldx t_i
        dex
        bpl ?thw
        ldx #BALLS-1
?ball   lda ba_on,x
        beq ?noball
        stx t_i
        lda ba_x,x
        sta ox
        lda ba_y0,x
        sec
        sbc #5
        sta oy
        lda ba_y1,x
        sbc #0
        sta oy+1
        jsr in_view
        bcc ?ballx
        lda #<[spr_ball+6]      ; the ball is 10 lines in the middle
        sta p2
        lda #>[spr_ball+6]
        sta p2+1
        lda #10
        sta t1
        jsr draw
?ballx  ldx t_i
?noball dex
        bpl ?ball
        ldx #BAT_COUNT-1
?bat    lda bt_s,x              ; asleep: part of the background
        bmi ?nobat
        beq ?nobat
        stx t_i
        jsr draw_bat
        ldx t_i
?nobat  dex
        bpl ?bat
        jsr boss_near
        bcc ?hero
        jsr boss_swap
        ldx #1
        jsr draw_actor
        jsr boss_swap
?hero   ldx #0
        jsr draw_actor
        jmp present
.endp
flip_hi dta CLEAN^SCR0,CLEAN^SCR1

.proc zone_mode                 ; which liquid can be seen
        lda #0
        sta s_mode
        lda cam
        cmp #<[WET_TOP-VIEW_H]
        lda cam+1
        sbc #>[WET_TOP-VIEW_H]
        bcc ?done
        lda cam
        cmp #<WET_END
        lda cam+1
        sbc #>WET_END
        bcs ?lava
        lda #1
        sta s_mode
        rts
?lava   lda cam
        cmp #<[1988+128-VIEW_H]
        lda cam+1
        sbc #>[1988+128-VIEW_H]
        bcc ?done
        lda cam
        cmp #<[2468+128]
        lda cam+1
        sbc #>[2468+128]
        bcs ?done
        lda #2
        sta s_mode
?done   rts
.endp

.proc draw_puff
        lda pf_x,x
        clc
        adc #6                  ; 4 pixels wide, kept in the left of 16
        sta ox
        cmp #180
        bcs ?no
        sec
        lda pf_y0,x
        sbc #2
        sta oy
        lda pf_y1,x
        sbc #0
        sta oy+1
        lda pf_k,x
        bne ?bubble
        lda pf_t,x              ; shrinks at the end of its life
        lsr
        lsr
        lsr
        eor #3
        jmp ?shape
?bubble lda #4
?shape  asl
        asl
        asl
        clc
        adc #<spr_puff
        sta p2
        lda #>spr_puff
        adc #0
        sta p2+1
        jsr in_view
        bcc ?no
        lda #4
        sta t1
        jmp draw
?no     rts
.endp

.proc draw_thwomp
        jsr thw_corner
        lda th_x,x
        sta ox
        jsr in_view
        bcc ?no
        ldx t_i
        lda th_s,x
        cmp #2
        beq ?no                 ; asleep: no red
        cmp #1
        bne ?eyes
        lda #<spr_thwomp
        sta p2
        lda #>spr_thwomp
        sta p2+1
        lda #16
        sta t1
        jsr draw
        lda s_en                ; a moving one gets a player of its own
        cmp #8
?eyes   lda s_mode
        bne ?no
        sec                     ; whole eye on screen?
        lda oy
        sbc cam
        tay
        lda oy+1
        sbc cam+1
        bne ?no
        cpy #VIEW_H-16
        bcs ?no
        tya
        clc
        adc #8+5
        sta t0
        lda ox
        lsr
        clc
        adc #PM_X-4
        sta t1
        ldy #3                  ; a player already at this X, or a free one
?find   lda s_en
        beq ?free
        tax
?used   dex
        tya
        cmp s_ep,x
        beq ?taken
        cpx #0
        bne ?used
?free   lda t1
        sta s_ex,y
        jmp ?have
?taken  lda s_ex,y
        cmp t1
        beq ?have
        dey
        bne ?find
?no     rts
?have   ldx s_en
        cpx #8
        bcs ?no
        tya
        sta s_ep,x
        lda t0
        sta s_ey,x
        ldy t_i
        lda th_s,y
        sta s_ek,x
        inc s_en
        rts
.endp

.proc draw_bat
        jsr bat_centre
        sec
        lda oy
        sbc #8
        sta oy
        bcs ?ok
        dec oy+1
?ok     jsr in_view
        bcc ?no
        ldx t_i
        lda bt_s,x
        cmp #2                  ; stunned: blink
        bne ?fly
        lda bt_t,x
        and #2
        beq ?no
?fly    lda frames
        lsr
        lsr
        and #7
        tay
        lda bat_frames,y
        sta t0
        lda ax+1                ; faces the hero
        cmp ox
        bcs ?right
        lda t0
        ora #32
        sta t0
?right  clc
        lda t0
        adc #<spr_bat
        sta p2
        lda #>spr_bat
        adc #0
        sta p2+1
        lda #16
        sta t1
        jmp draw
?no     rts
.endp
bat_frames dta 0,64,128,128,192,0,64,128

; The running actor X (0 hero, 1 boss): rope, hook, body and hair.
.proc draw_actor
        stx a_n
        lda ghook
        bne ?hooked
        jmp ?body
?hooked jsr rope_and_hook
?body   lda ax+1
        sta ox
        lda isboss
        beq ?steady
        lda boss_gl             ; hit: the picture jumps sideways
        beq ?steady
        lda RANDOM
        and #15
        clc
        adc ox
        sec
        sbc #8
        cmp #153
        bcs ?steady
        cmp #8
        bcc ?steady
        sta ox
?steady sec
        lda ay+1
        sbc #16
        sta oy
        lda ay+2
        sbc #0
        sta oy+1
        jsr in_view
        bcs ?seen
        rts
?seen   lda aframe              ; 32 bytes a picture, right then left
        asl
        ora aflip
        sta t0
        lda #0
        sta t1
        lda t0
        ldx #5
?mul    asl
        rol t1
        dex
        bne ?mul
        sta t0
        clc
        adc #<spr_hero
        sta p2
        lda t1
        adc #>spr_hero
        sta p2+1
        ldx a_n                 ; hair: same order, a half-pixel version more
        lda ox
        lsr
        php
        clc
        adc #PM_X-4
        sta s_hx,x
        clc
        lda t0
        adc #<spr_hair
        sta s_hlo,x
        lda t1
        adc #>spr_hair
        sta s_hhi,x
        plp
        bcc ?even
        lda s_hlo,x
        adc #15                 ; carry is set
        sta s_hlo,x
        bcc ?even
        inc s_hhi,x
?even   sec
        lda oy
        sbc cam
        tay
        lda oy+1
        sbc cam+1
        bne ?draw
        cpy #VIEW_H-15
        bcs ?draw
        tya
        adc #8
        cpx #1                  ; the boss's player may be water elsewhere
        bne ?ok
        ldy s_mode
        bne ?draw
?ok     sta s_hy,x
?draw   lda #16
        sta t1
        jmp draw
.endp
a_n     dta 0

.proc rope_and_hook
        lda gdir
        cmp #UP
        bcs ?vertical
        sec                     ; sideways: two lines from hand to hook
        lda ay+1
        sbc #6
        sta oy
        lda ay+2
        sbc #0
        sta oy+1
        jsr in_view
        bcc ?hook
        lda ax+1
        ldx hx
        cmp hx
        bcc ?ordered
        txa
        ldx ax+1
?ordered
        sta t4
        stx t5
        cpx #170
        bcs ?hook
        jsr draw_rope
        jmp ?hook
?vertical
        ldx a_n                 ; up or down: a missile
        lda ax+1
        lsr
        clc
        adc #PM_X
        sta s_rx,x
        sec
        lda ay+1
        sbc #6
        sta py
        lda ay+2
        sbc #0
        sta py+1
        jsr ?line
        sta t4
        lda hy
        sta py
        lda hy+1
        sta py+1
        jsr ?line
        cmp t4
        bcs ?down
        sta s_ra,x
        lda t4
        sta s_rb,x
        jmp ?hook
?down   sta s_rb,x
        lda t4
        sta s_ra,x
?hook   lda hx
        sta ox
        cmp #170
        bcs ?no
        sec
        lda hy
        sbc #6
        sta oy
        lda hy+1
        sbc #0
        sta oy+1
        jsr in_view
        bcc ?no
        lda gdir
        asl
        asl
        asl
        asl
        asl
        clc
        adc #<[spr_hook+4]
        sta p2
        lda #>[spr_hook+4]
        adc #0
        sta p2+1
        lda #12
        sta t1
        jmp draw
?no     rts
?line   sec                     ; player-memory line of py, kept on screen
        lda py
        sbc cam
        tay
        lda py+1
        sbc cam+1
        beq ?in
        bmi ?top
?bottom lda #VIEW_H+8
        rts
?top    lda #8
        rts
?in     cpy #VIEW_H
        bcs ?bottom
        tya
        clc
        adc #8
        rts
.endp
