; The game.  The rules are those of Repeat (../repeat): the plan of 4 to 8
; steps repeats until the hero reaches the goal with his keys, or falls into
; a manhole, or runs into a hooligan.

; one step of the game: picture, input, counters
game_tick
        jsr render
        jsr flip
        jsr ambient
        ldx #hanimt
        jsr count_up
        ldx #copt
        jsr count_up
        ldx #goalt
        jsr count_up
        inc tick
        bne game_t1
        inc tick+1
game_t1 lda tick
        and #3
        bne game_t2
        ldx cyc5
        inx
        cpx #5
        bcc game_c5
        ldx #0
game_c5 stx cyc5
        ldx cyc6
        inx
        cpx #6
        bcc game_c6
        ldx #0
game_c6 stx cyc6
        ldx cyc8
        inx
        txa
        and #7
        sta cyc8
game_t2 lda react
        bmi input
        inc reactt
        lda reactt
        cmp #12
        bcc input
        lda #$ff
        sta react

; ------------------------------------------------------------ input
input   lda #$ff
        sta jdir
        lda #0
        sta jfire
        sta jopt
        lda PORTA
        and #$0f
        cmp jold
        beq input_fire
        sta jold
        ldx #3
input_d cmp joydirs,x           ; only straight directions count
        beq input_dset
        dex
        bpl input_d
        bmi input_fire
input_dset
        stx jdir
input_fire
        lda TRIG0
        cmp fold
        beq input_con
        sta fold
        cmp #0
        bne input_con
        inc jfire
input_con
        lda CONSOL
        and #7
        cmp cold
        beq input_key
        tax
        eor #7
        and cold
        stx cold
        lsr
        bcc input_sel
        inc jfire               ; START = fire
input_sel
        lsr
        bcc input_opt
        pha
        lda muson               ; SELECT: music on / off
        eor #$ff
        sta muson
        pla
input_opt
        lsr
        bcc input_key
        inc jopt
input_key
        lda CH
        cmp #$ff
        beq input_x
        ldx #$ff
        stx CH
        and #$3f
        ldx #7
input_k cmp keys,x
        beq input_kset
        dex
        bpl input_k
input_x rts
input_kset
        cpx #4
        bcs input_k4
        stx jdir
        rts
input_k4
        cpx #6
        bcs input_k6
        inc jfire
        rts
input_k6
        bne input_m
        inc jopt
        rts
input_m lda muson
        eor #$ff
        sta muson
        rts
joydirs dta $0e,$07,$0d,$0b
keys    dta 14,7,15,6,33,12,28,37       ; - * = + (cursor), space, return, esc, M

; ------------------------------------------------------------ level
; load the level: things, hero, still picture; empty plan
load_level
        ldx level
        lda level_lo,x
        sta lvp
        lda level_hi,x
        sta lvp+1
        ldy #5
        lda (lvp),y
        clc
        adc #1
        cmp district
        beq load_1
        sta district            ; other people live here
        lda district
        clc
        adc #G_DISTRICT1-1
        jsr load_group
        lda #V_DPAL/$1000       ; and the ground has its own colours
        ldx #>MEMW
        jsr load_pal
        ldx #NAMB-1
        lda #0
load_am sta amtype,x
        dex
        bpl load_am
load_1  ldy #0
        lda (lvp),y
        sta moves
        ldy #4
        lda (lvp),y
        sta home
        lda #0
        sta nplan
        sta running
        sta haskeys
        sta cop
        sta scene
        sta panel
        sta nobj
        sta pc_
        lda #$ff
        sta react
        sta hideob
        sta goalan
        ldy #1
        lda (lvp),y
        sta rcell
        jsr cell_rc
        stx rcol
        sty rrow
        jsr hero_home
        lda #0                  ; list of things, row by row
        sta t0
load_c  lda t0
        ldy #2
        cmp (lvp),y
        bne load_c1
        ldx #15                 ; keys
        bne load_add
load_c1 iny
        cmp (lvp),y
        bne load_c2
        ldx #16                 ; goal
        bne load_add
load_c2 clc
        adc #6
        tay
        lda (lvp),y
        beq load_n
        tax
load_add
        stx t1
        lda t0
        jsr cell_rc
        txa
        ldx nobj
        sta ocol,x
        tya
        sta orow,x
        lda t1
        sta okind,x
        lda RANDOM
        and #3
        sta phase,x
        inc nobj
load_n  inc t0
        lda t0
        cmp #96
        bne load_c

        jsr list_begin          ; still picture: ground
        jsr to_clean
        lda #0
        sta mirror
        sta gcell
load_g  lda gcell
        jsr cell_rc
        txa
        jsr cell_pos
        lda #24
        jsr fy_add
        ldx district
        lda ground_lo-1,x
        ldy ground_hi-1,x
        jsr fid_set
        lda gcell               ; tile of the street, in the light of this cell
        clc                     ; (behind the 96 things)
        adc #6+96
        tay
        lda (lvp),y
        jsr fid_add
        jsr draw
        inc gcell
        lda gcell
        cmp #96
        bne load_g
        lda #0                  ; border: two pieces above
        sta fx
        sta fx+1
        lda #24
        sta fy
        lda #0
        jsr edge
        lda #160
        sta fx
        lda #1
        jsr edge
        ldx #7                  ; and one on each side of every row
load_e  stx gcell
        lda rowy,x
        clc
        adc #24
        sta fy
        lda #0
        sta fx
        sta fx+1
        jsr edge_row
        clc
        adc #2
        jsr edge
        lda #<304
        sta fx
        lda #>304
        sta fx+1
        jsr edge_row
        clc
        adc #10
        jsr edge
        ldx gcell
        dex
        bpl load_e
        lda #0                  ; bar
        sta fx
        sta fx+1
        lda #HUDY+24
        sta fy
        lda #F_HUD
        jsr draw_a
        lda #160
        sta fx
        lda #F_HUD+1
        jsr draw_a
        lda #6
        sta fx
        lda #0
        sta fx+1
        lda #HUDY+5+24
        sta fy
        lda #<w_level
        ldy #>w_level
        jsr string
        lda #0                  ; a letter space, then the number
        jsr glyph
        ldx #0
        jsr level_digits
        lda #255
        sta tbuf,x
        lda #<tbuf
        ldy #>tbuf
        jsr string
        ldx moves               ; unused places are covered
load_u  cpx #8
        bcs load_w
        stx gcell
        jsr step_pos
        lda #HUDY+2+24
        sta fy
        lda gcell               ; three pieces of stone in turn
load_u3 cmp #3
        bcc load_u4
        sbc #3
        bcs load_u3
load_u4 adc #F_HUD+3
        jsr draw_a
        ldx gcell
        inx
        bne load_u
load_w  jsr list_run
        lda #0
        jmp word
gcell   dta 0
; piece A of the border at fx, fy
edge    pha
        ldx district
        lda edge_lo-1,x
        ldy edge_hi-1,x
        jsr fid_set
        pla
        jsr fid_add
        jmp draw
edge_row
        lda gcell               ; (behind things and ground)
        clc
        adc #6+96+96
        tay
        lda (lvp),y
        rts

; word A (0 plan, 1 start, 2 clear, 3 running) into the bar
word    pha
        jsr list_begin
        jsr to_clean
        lda #0
        sta mirror
        sta fx+1
        lda #248                ; stone over the old word
        sta fx
        lda #HUDY+4+24
        sta fy
        lda #F_HUD+2
        jsr draw_a
        lda #250
        sta fx
        lda #0
        sta fx+1
        lda #HUDY+5+24
        sta fy
        pla
        tax
        lda word_lo,x
        ldy word_hi,x
        jsr string
        jmp list_run
word_lo dta <w_plan,<w_start,<w_clear,<w_run
word_hi dta >w_plan,>w_start,>w_clear,>w_run

; cell A -> X = column, Y = row
cell_rc ldy #0
cell_rc_l
        cmp #12
        bcc cell_rc_x
        sbc #12
        iny
        bne cell_rc_l
cell_rc_x
        tax
        rts

; the hero stands in his cell and sways
hero_home
        ldx rcol
        lda colx,x
        sta hx
        lda colxh,x
        sta hx+1
        ldx rrow
        stx hrow
        lda rowy,x
        sta hy
        lda #1
        sta hshow
hero_idle
        lda #A_IDLE
hero_set
        sta hanim
        lda #0
        sta hanimt
        sta hmir
        rts

; ------------------------------------------------------------ menu
to_menu ldx #$ff
        txs
        lda #1
        sta menu
menu_new
        jsr load_level
menu_t  lda #T_MENU
        jsr text_set
        lda #1
        sta panel
        lda #150
        sta panely
menu_l  jsr game_tick
        jsr hiccup
        lda jfire
        bne menu_go
        ldx jdir
        bmi menu_l
        lda #SFX_CLICK
        jsr play_sfx
        ldx jdir
        beq menu_up
        dex
        beq menu_right
        dex
        beq menu_down
        dec level
        bpl menu_new
        lda #NLEVELS-1
        sta level
        bne menu_new
menu_right
        inc level
        lda level
        cmp #NLEVELS
        bcc menu_new
        lda #0
        sta level
        beq menu_new
menu_up lda speed
        cmp #3
        bcs menu_l
        inc speed
        bne menu_t
menu_down
        lda speed
        cmp #2
        bcc menu_l
        dec speed
        bne menu_t
menu_go lda #SFX_CLICK
        jsr play_sfx
        lda #0
        sta menu

; ------------------------------------------------------------ planning
new_level
        jsr load_level
        lda level
        ora introd
        bne plan_loop
        inc introd
        lda #T_INTRO
        jsr text_set
        lda #150
        jsr say
plan_loop
        jsr game_tick
        jsr hiccup
        lda jopt
        beq plan_1
        jmp to_menu
plan_1  lda nplan
        cmp moves
        bcs plan_full
        lda jfire               ; fire: clear an unfinished plan
        beq plan_2
        lda nplan
        beq plan_loop
clear_plan
        lda #SFX_CLICK
        jsr play_sfx
again   jsr load_level
        jmp plan_loop
plan_2  lda jdir
        bmi plan_loop
        ldx nplan
        sta plan,x
        lda #SFX_CLICK
        jsr play_sfx
        jsr list_begin          ; footprints into the bar
        jsr to_clean
        ldx nplan
        jsr step_pos
        ldx nplan
        lda plan,x
        clc
        adc #F_STEPS
        jsr draw_a
        jsr list_run
        inc nplan
        lda nplan
        cmp moves
        bne plan_loop
        lda #0
        sta selx
        lda #1
        jsr word
        jmp plan_loop
plan_full                       ; up/down: start or clear
        lda jfire
        bne plan_go
        lda jdir
        bmi plan_loop
        lsr
        bcs plan_loop
        lda selx
        eor #1
        sta selx
        clc
        adc #1
        jsr word
        lda #SFX_CLICK
        jsr play_sfx
        jmp plan_loop
plan_go lda selx
        bne clear_plan
        lda #3
        jsr word
        lda #1
        sta running
        jmp step
selx    dta 0

; standing still: a hiccup now and then
hiccup  lda hanim
        bne hiccup_1
        dec hict
        bne hiccup_x
        lda RANDOM              ; 2.5 to 7.6 seconds
        lsr
        ora #$40
        sta hict
        lda #SFX_HIC
        jsr play_sfx
        lda #A_HIC
        jmp hero_set
hiccup_1
        lda hanimt
        cmp #18
        bcc hiccup_x
        jmp hero_idle
hiccup_x
        rts

; ------------------------------------------------------------ walking
; every picture on the way comes through here: OPTION and fire end the run
run_tick
        jsr game_tick
        lda jopt
        beq run_t1
        jmp to_menu
run_t1  lda jfire
        beq run_tx
        ldx #$ff
        txs
        jmp clear_plan
run_tx  rts

step    ldx pc_
        lda plan,x
        sta mdir
        tax
        lda walkan,x            ; keeps staggering from step to step
        cmp hanim
        beq step_1
        jsr hero_set
        ldx mdir
step_1  lda walkmir,x
        sta hmir
        jsr target
        bcc step_free
        jsr bump
        jmp step_done
step_free
        lda tcell               ; what stands there?
        jsr thing_at
        lda tkind
        cmp #14
        bne step_walk
        jmp fight
step_walk
        lda tcol
        sta rcol
        ldx trow
        stx rrow
        cpx hrow                ; draw in front of the lower row
        bcc step_w1
        stx hrow
step_w1 lda tcell
        sta rcell
        lda #24
        jsr walk
        ldx rrow
        stx hrow
        lda rcell
        jsr thing_at
        lda tkind
        cmp #13
        bne step_2
        jmp fall
step_2  cmp #15
        bne step_3
        lda haskeys
        bne step_3
        inc haskeys
        lda #SFX_KEYS
        jsr play_sfx
        lda #A_KEYS
        jsr hero_set
        lda #26
        jsr run_for
step_3  lda tkind
        cmp #16
        bne step_done
        lda haskeys
        beq step_done
        jmp goal
step_done
        ldx pc_
        inx
        cpx moves
        bcc step_4
        ldx #0
step_4  stx pc_
        jmp step
walkan  dta A_UP,A_SIDE,A_DOWN,A_SIDE
walkmir dta 0,0,0,$ff

; walk A pixels in direction mdir
walk    sta mt
walk_l  lda speed
        asl
        sta t0
        jsr hero_move
        lda hanimt
        and #7
        bne walk_1
        lda #SFX_STEP
        jsr play_sfx
walk_1  jsr run_tick
        lda speed
        asl
        sta t0
        sec
        lda mt
        sbc t0
        sta mt
        bne walk_l
        rts

; move the picture of the hero by t0 pixels
hero_move
        lda mdir
        beq hero_mu
        cmp #2
        beq hero_md
        bcs hero_ml
        clc
        lda hx
        adc t0
        sta hx
        bcc hero_mx
        inc hx+1
        rts
hero_ml sec
        lda hx
        sbc t0
        sta hx
        bcs hero_mx
        dec hx+1
        rts
hero_mu sec
        lda hy
        sbc t0
        sta hy
        rts
hero_md clc
        lda hy
        adc t0
        sta hy
hero_mx rts

run_for sta mt
run_f1  jsr run_tick
        dec mt
        bne run_f1
        rts

; into something: a bit forward, the thing reacts, back
bump    lda #2
        sta t0
        jsr hero_move
        jsr run_tick
        lda #3
        sta t0
        jsr hero_move
        lda #SFX_BUMP
        jsr play_sfx
        lda tkind
        bmi bump_1              ; the edge of the board
        ldx tindex
        cmp #12                 ; right half of a parked car: the car before it
        bne bump_0
        dex
bump_0  stx react
        lda #0
        sta reactt
bump_1  lda #A_BUMP
        jsr hero_set
        lda #12
        jsr run_for
        lda mdir                ; back
        eor #2
        sta mdir
        lda #5
        sta t0
        jsr hero_move
        jmp hero_idle

; target cell of the step: tcol, trow, tcell; C = 1 blocked (tkind = $ff:
; the edge, else what is in the way)
target  ldx rcol
        ldy rrow
        lda mdir
        beq target_u
        cmp #2
        beq target_d
        bcs target_l
        inx
        cpx #12
        bcs target_b
        bcc target_t
target_l
        dex
        bmi target_b
        bpl target_t
target_u
        dey
        bmi target_b
        bpl target_t
target_d
        iny
        cpy #8
        bcs target_b
target_t
        stx tcol
        sty trow
        txa
target_m
        dey
        bmi target_c
        clc
        adc #12
        bne target_m
target_c
        sta tcell
        jsr thing_at
        lda tkind
        beq target_f
        cmp #13
        bcs target_f
        sec
        rts
target_f
        clc
        rts
target_b
        lda #$ff
        sta tkind
        sec
        rts

; thing in cell A: tkind (0 nothing), tindex
thing_at
        jsr cell_rc
        stx t0
        sty t1
        ldx nobj
thing_l dex
        bmi thing_no
        lda ocol,x
        cmp t0
        bne thing_l
        lda orow,x
        cmp t1
        bne thing_l
        lda okind,x
        sta tkind
        stx tindex
        rts
thing_no
        lda #0
        sta tkind
        rts
tindex  dta 0

; ------------------------------------------------------------ what happens
fall    lda tindex              ; the animation shows the manhole itself
        sta hideob
        lda #A_FALL
        jsr hero_set
        lda #SFX_FALL
        jsr play_sfx
        lda #44
        jsr run_for
        lda #T_HOLE
        ldy #TN_HOLE
        bne lost

fight   ldx tindex              ; he lifts the bat, the hero walks into him
        stx react
        lda #0
        sta reactt
        jsr hero_idle
        lda #11
        jsr run_for
        ldx trow
        cpx hrow
        bcc fight_1
        stx hrow
fight_1 lda #A_FIGHT
        jsr hero_set
        lda tindex
        sta hideob
        lda #12
        sta mt
        lda #2                  ; the cloud rolls between the two
        sta t0
        jsr fight_move
        lda #SFX_FIGHT
        jsr play_sfx
        lda #70
        jsr run_for
        lda #A_BEATEN
        jsr hero_set
        lda #T_FIGHT
        ldy #TN_FIGHT
lost    jsr any_text
        jsr say_down
        jmp again
fight_move
        jsr hero_move
        jsr run_tick
        lda #2
        sta t0
        dec mt
        dec mt
        bne fight_move
        rts

; one of Y texts from A on
any_text
        sta t0
        sty t1
any_t1  lda RANDOM
        and #3
        cmp t1
        bcs any_t1
        adc t0
        jmp text_set

; show the text (A = y) until fire
say_down
        lda #164
        ldx hrow                ; away from the hero
        cpx #4
        bcc say
        lda #24
say     sta panely
        lda #1
        sta panel
        lda #0
        sta running
say_l   jsr game_tick
        lda jopt
        beq say_1
        jmp to_menu
say_1   lda jfire
        beq say_l
        lda #0
        sta panel
        rts

goal    lda #0
        sta running
        sta hshow
        sta goalt
        lda #SFX_DOOR
        jsr play_sfx
        lda home
        beq goal_car
        lda #A_ENTERD
        sta goalan
        lda #SFX_WIN
        sta t0
        lda #60
        jsr film
        lda #SFX_WIN
        jsr play_sfx
        lda #G_SCENE_HOME
        jsr load_group
        lda #1
        sta scene
        lda #T_HOME
        ldy #TN_HOME
        jmp goal_say

goal_car
        lda #A_ENTERC
        sta goalan
        lda #50
        jsr film
        lda #SFX_COP
        jsr play_sfx
        lda rrow                ; the policeman comes from the farther side
        sta copy_
        lda #A_COPW
        sta cop
        ldx #0
        stx copmir
        stx copt
        lda rcol
        cmp #6
        bcs goal_c1
        dec copmir              ; from the right
        lda #<320
        sta copx
        lda #>320
        sta copx+1
        bne goal_w
goal_c1 lda #<[-28]
        sta copx
        lda #$ff
        sta copx+1
goal_w  lda #1                  ; until he stands beside the car
        jsr film
        jsr cop_step
        sec                     ; distance to the cell of the car, 16 bits
        lda copx
        sbc hx
        tax
        lda copx+1
        sbc hx+1
        sta t0
        txa
        clc
        adc #30
        tax
        lda t0
        adc #0
        bne goal_w
        cpx #60
        bcs goal_w
        lda #A_COPK
        sta cop
        lda #0
        sta copt
        lda #SFX_BUMP
        jsr play_sfx
        lda #36
        jsr film
        lda #A_COPA             ; and back with the hero
        sta cop
        lda #0
        sta copt
        lda copmir
        eor #$ff
        sta copmir
        lda #$ff                ; the car is empty again
        sta goalan
        lda #SFX_COP
        jsr play_sfx
        lda #45
        sta mt2
goal_a  lda #1
        jsr film
        jsr cop_step
        dec mt2
        bne goal_a
        lda #G_SCENE_JAIL
        jsr load_group
        lda #0
        sta cop
        lda #2
        sta scene
        lda #T_JAIL
        ldy #TN_JAIL
goal_say
        jsr any_text
        lda #150
        jsr say
        ldx level
        inx
        cpx #NLEVELS
        bcc goal_n
        lda #0
        sta scene
        lda #T_END
        jsr text_set
        lda #100
        jsr say
        ldx #0
goal_n  stx level
        jmp new_level
mt2     dta 0

; the policeman moves 2 pixels
cop_step
        lda copmir
        bmi cop_l
        clc
        lda copx
        adc #3
        sta copx
        bcc cop_x
        inc copx+1
        rts
cop_l   sec
        lda copx
        sbc #3
        sta copx
        bcs cop_x
        dec copx+1
cop_x   rts

; A steps of film without control
film    sta mt
film_l  jsr game_tick
        dec mt
        bne film_l
        rts
