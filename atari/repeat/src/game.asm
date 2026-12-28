; The game.  Rules as in the original's PlayerMovement class: the plan of
; 4-8 commands repeats until the robot has taken the die to the flag or
; touches a saw; crates and the edge of the board stop a move.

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
        eor #7                  ; pressed now ...
        and cold                ; ... and not before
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
        and #$3f                ; with or without CONTROL and SHIFT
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

; ------------------------------------------------------------ title
title   jsr list_begin
        jsr to_screen
        lda #<[V_TITLE>>8]
        ldx #^V_TITLE
        jsr picture
title_num
        lda #168
        sta px
        lda #155
        sta py
        jsr level_num
        lda speed               ; 1, 2, 4 -> shown as x1, x2, x4
        clc
        adc #SP_DIGIT0
        ldx #176
        stx px
        ldx #176
        stx py
        jsr sprite
        jsr flush
title_l jsr wait_frame
        jsr list_begin
        jsr input
        lda jfire
        bne title_go
        ldx jdir
        bmi title_l
        lda #SFX_CLICK
        jsr play_sfx
        ldx jdir
        beq title_up
        dex
        beq title_right
        dex
        beq title_down
        dec level               ; left
        bpl title_num
        lda #NLEVELS-1
        sta level
        bpl title_num
title_right
        inc level
        lda level
        cmp #NLEVELS
        bcc title_num
        lda #0
        sta level
        beq title_num
title_up
        lda speed
        cmp #4
        bcs title_l
        asl speed
        jmp title_num
title_down
        lda speed
        lsr
        beq title_l
        sta speed
        jmp title_num
title_go
        lda #SFX_CLICK
        jsr play_sfx
        jmp new_level

; level number (level+1), two places from px,py
level_num
        ldx level
        inx
        txa
        ldy #0
level_num_t
        cmp #10
        bcc level_num_o
        sbc #10
        iny
        bne level_num_t
level_num_o
        sta t3
        cpy #0
        beq level_num_1
        tya
        clc
        adc #SP_DIGIT0
        jsr sprite
        lda #8
        jsr add_px
        lda t3
        clc
        adc #SP_DIGIT0
        jmp sprite
level_num_1
        lda t3
        clc
        adc #SP_DIGIT0
        jsr sprite
        lda #8
        jsr add_px
        lda #SP_BLANK
        jmp sprite

add_px  clc
        adc px
        sta px
        bcc add_px_x
        inc px+1
add_px_x
        rts

; ------------------------------------------------------------ level
; build the clean picture of the level, copy it to the screen, empty plan
load_level
        ldx level
        lda level_lo,x
        sta lvp
        lda level_hi,x
        sta lvp+1
        jsr list_begin
        jsr to_clean
        lda #<[V_TEMPLATE>>8]
        ldx #^V_TEMPLATE
        jsr picture
        ldy #0
        sty nplan
        sty hasdie
        sty eraser
        sty nsaws
        sty sel
        sty px+1
        lda (lvp),y
        sta moves
        iny
        lda (lvp),y
        sta rcell
        jsr cell_xy
        stx rcol
        sty rrow
        lda px
        clc
        adc #2
        sta rx
        sta ox
        lda py
        sta ry
        sta oy
        ldy #2
        lda (lvp),y
        jsr cell_xy
        lda px
        clc
        adc #4
        sta diex
        lda py
        clc
        adc #5
        sta diey
        ldy #3
        lda (lvp),y
        jsr cell_xy
        lda #SP_FLAG
        jsr sprite
        lda #0                  ; crates; list of saws
        sta t4
load_c  lda t4
        clc
        adc #4
        tay
        lda (lvp),y
        beq load_n
        lsr
        bcc load_saw
        lda t4
        jsr cell_xy
        lda #SP_CRATE
        jsr sprite
        jmp load_n
load_saw
        lda t4
        jsr cell_xy
        ldx nsaws
        inc nsaws
        lda px
        sta sawx,x
        lda py
        sta sawy,x
load_n  inc t4
        lda t4
        cmp #96
        bne load_c

        lda #148                ; level number
        sta px
        lda #10
        sta py
        jsr level_num
        lda #0                  ; arrow buttons with their rings
        sta t4
load_b  ldx t4
        jsr button_xy
        ldx moves
        lda ringbtn,x
        clc
        adc t4
        jsr sprite
        inc t4
        lda t4
        cmp #4
        bne load_b
        lda #134+1              ; empty plan: centred, 22 pixels per command
        ldx moves
load_s  sec
        sbc #11
        dex
        bne load_s
        sta slotx
        stx t4
load_p  ldx t4
        jsr slot_xy
        lda #SP_EMPTY
        jsr sprite
        inc t4
        lda t4
        cmp moves
        bne load_p
        jsr counter
        jsr list_run
        jsr list_begin
        jsr to_screen
        lda #<[V_CLEAN>>8]
        ldx #^V_CLEAN
        jsr picture
        jsr board               ; the first frame comes with the picture
        jmp flush

; cell A -> px,py of its corner, X = column, Y = row
cell_xy ldy #0
cell_xy_l
        cmp #12
        bcc cell_xy_c
        sbc #12
        iny
        bne cell_xy_l
cell_xy_c
        tax
        lda colx,x
        sta px
        lda rowy,y
        sta py
        lda #0
        sta px+1
        rts
colx    :12 dta GX+#*20
rowy    :8 dta GY+#*20

; arrow button X (0 up 1 right 2 down 3 left); the original's order on the
; screen is up, down, right, left
button_xy
        lda #<279
        sta px
        lda #>279
        sta px+1
        lda btny,x
        sta py
        rts
btny    dta 34,100,67,133

slot_xy lda slotx
slot_xy_l
        dex
        bmi slot_xy_x
        clc
        adc #22
        bne slot_xy_l
slot_xy_x
        sta px
        lda #0
        sta px+1
        lda #SLOTY
        sta py
        rts

; the box under the arrows: commands left
counter lda #SP_B_COUNT
        jsr box
        lda #<291
        sta px
        lda #>291
        sta px+1
        lda #BOXY+13
        sta py
        lda moves
        sec
        sbc nplan
        clc
        adc #SP_DIGIT0
        jmp sprite

box     pha
        lda #<BOXX
        sta px
        lda #>BOXX
        sta px+1
        lda #BOXY
        sta py
        pla
        jmp sprite

; plan slot X on background sprite A
slot    pha
        stx t3
        jsr slot_xy
        pla
        jsr sprite
        ldx t3
        lda plan,x
        tax
        clc
        lda px
        adc arrx,x
        sta px
        lda py
        adc arry,x
        sta py
        txa
        clc
        adc #SP_ARROW0
        jmp sprite
arrx    dta 8,5,8,5
arry    dta 5,8,5,8

; ------------------------------------------------------------ frame
; append everything that moves: robot off, saws, die, robot
board   lda #0
        sta px+1
        lda ox
        sta px
        lda oy
        sta py
        lda #17
        sta rw
        lda #0
        sta rw+1
        lda #21
        sta rh
        jsr restore
        lda eraser
        beq board_s
        dec eraser
        lda diex
        sta px
        lda diey
        sta py
        lda #13
        sta rw
        lda #12
        sta rh
        jsr restore
board_s ldx nsaws
        beq board_d
        lda FRAMES              ; 1/4 of a tooth every second frame
        lsr
        and #3
        clc
        adc #SP_SAW0
        sta t2
board_l dex
        stx t3
        lda sawx,x
        sta px
        lda sawy,x
        sta py
        lda t2
        jsr sprite
        ldx t3
        bne board_l
board_d lda hasdie
        bne board_r
        lda diex
        sta px
        lda diey
        sta py
        lda #SP_DIE
        jsr sprite
board_r lda rx
        sta px
        sta ox
        lda ry
        sta py
        sta oy
        lda #SP_ROBOT
        jmp sprite

; one frame of the play screen, then the input
frame   jsr list_begin
        jsr board
        jsr flush
        jmp input

; ------------------------------------------------------------ planning
new_level
        jsr load_level
        lda level
        ora introd
        bne plan_loop
        inc introd              ; level 1: the original's welcome text
        lda #18
        ldx #60
        ldy #SP_P_INTRO
        jsr popup
intro_l jsr wait_frame
        jsr input
        lda jopt
        bne to_title
        lda jfire
        beq intro_l
        jsr load_level

plan_loop
        jsr frame
        lda jopt
        beq plan_1
to_title
        jmp title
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
        jsr load_level
        jmp plan_loop
plan_2  lda jdir
        bmi plan_loop
        ldx nplan
        sta plan,x
        lda #SFX_CLICK
        jsr play_sfx
        jsr list_begin
        jsr board
        ldx nplan               ; colour the next piece of the button's ring
        lda plan,x
        tax
        jsr button_xy
        ldx moves
        lda ringseg,x
        clc
        adc nplan
        jsr sprite
        lda nplan
        tax
        clc
        adc #SP_SLOT0
        jsr slot
        inc nplan
        lda nplan
        cmp moves
        beq plan_3
        jsr counter
        jmp plan_4
plan_3  lda #SP_B_START0
        jsr box
plan_4  jsr flush
        jmp plan_loop

plan_full                       ; Start / Reset program
        lda jfire
        bne plan_go
        ldx jdir
        bmi plan_fx
        lda #0
        cpx #0                  ; up
        beq plan_sel
        lda #1
        cpx #2                  ; down
        bne plan_fx
plan_sel
        cmp sel
        bne plan_new
plan_fx jmp plan_loop
plan_new
        sta sel
        lda #SFX_CLICK
        jsr play_sfx
        jsr list_begin
        jsr board
        lda sel
        clc
        adc #SP_B_START0
        jsr box
        jsr flush
        jmp plan_loop
plan_go lda sel
        beq run_plan
        jmp clear_plan
run_plan

; ------------------------------------------------------------ running
        lda #SFX_START
        jsr play_sfx
        lda #0
        sta pc_
        jsr list_begin
        jsr board
        lda #SP_B_RESET
        jsr box
        jsr flush

step    ldx pc_
        lda plan,x
        sta mdir
        jsr target              ; X = new column, Y = new row, C = blocked
        lda #0
        rol
        sta mblock
        bne step_1
        stx rcol
        sty rrow
        lda t4
        sta rcell
step_1  lda rx
        sta basex
        lda ry
        sta basey
        lda #0
        sta mt
        jsr list_begin          ; show the running command
        jsr board
        ldx pc_
        lda #SP_LIVE
        jsr slot
        jsr flush
step_f  lda mt
        clc
        adc speed
        sta mt
        tax
        ldy mblock
        beq step_go
        lda bump,x              ; 1/5 of a cell forth and back
        tax
step_go stx t2
        ldx mdir
        lda basex
        ldy dirx,x
        jsr shift
        sta rx
        lda basey
        ldy diry,x
        jsr shift
        sta ry
        jsr frame
        lda jopt
        beq step_2
        jmp title
step_2  lda jfire               ; Reset level
        beq step_3
        jmp clear_plan
step_3  lda mt
        cmp #20
        bcc step_f

        jsr list_begin          ; the command is done
        jsr board
        ldx pc_
        txa
        clc
        adc #SP_SLOT0
        jsr slot
        jsr flush
        ldx pc_
        inx
        cpx moves
        bcc step_4
        ldx #0
step_4  stx pc_
        ldy #2
        lda (lvp),y
        cmp rcell
        bne step_5
        lda hasdie
        bne step_5
        inc hasdie
        inc eraser
        lda #SFX_DIE
        jsr play_sfx
step_5  lda rcell
        clc
        adc #4
        tay
        lda (lvp),y
        cmp #2
        beq lose
        ldy #3
        lda (lvp),y
        cmp rcell
        bne step_6
        lda hasdie
        bne win
step_6  jmp step

lose    lda #SFX_LOSE
        ldy #SP_P_TRY
        jsr message
        jsr load_level
        jmp plan_loop

win     ldy #SP_P_NEXT
        ldx level
        inx
        cpx #NLEVELS
        bcc win_1
        ldy #SP_P_END           ; after the last level: level 1 again
        ldx #0
win_1   stx level
        lda #SFX_WIN
        jsr message
        jmp new_level

; effect A, panel Y for 1.5 seconds
message sty t4
        jsr play_sfx
        jsr frame               ; (the die may still have to go)
        ldy t4
        lda #69
        ldx #92
        jsr popup
        ldx #75
message_w
        jsr wait_frame
        dex
        bne message_w
        jmp input               ; forget what was pressed meanwhile

; panel Y at A,X
popup   sta px
        stx py
        lda #0
        sta px+1
        sty t4
        jsr list_begin
        lda t4
        jsr sprite
        jmp flush

; A + t2 (Y = 1), A - t2 (Y = 2) or A (Y = 0)
shift   dey
        bmi shift_x
        bne shift_m
        clc
        adc t2
shift_x rts
shift_m sec
        sbc t2
        rts
dirx    dta 0,1,0,2             ; up right down left
diry    dta 2,0,1,0
bump    dta 0,1,1,2,2,2,3,3,4,4,4,4,3,3,2,2,2,1,1,1,0

; where command mdir leads: X = column, Y = row, t4 = cell; C = 1 blocked
target  ldx rcol
        ldy rrow
        lda mdir
        beq target_u
        cmp #2
        bcc target_r
        beq target_d
        dex                     ; left
        bmi target_b
        lda rcell
        sbc #1                  ; (C = 1)
        jmp target_t
target_r
        inx
        cpx #12
        bcs target_b
        lda rcell
        adc #1                  ; (C = 0)
        jmp target_t
target_u
        dey
        bmi target_b
        lda rcell
        sec
        sbc #12
        jmp target_t
target_d
        iny
        cpy #8
        bcs target_b
        lda rcell
        adc #12                 ; (C = 0)
target_t
        sta t4
        sty t3
        clc
        adc #4
        tay
        lda (lvp),y
        ldy t3
        cmp #1
        beq target_b
        clc
        rts
target_b
        sec
        rts

sawx    .ds 24
sawy    .ds 24
