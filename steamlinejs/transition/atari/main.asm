; ---------------------------------------------------------------------------
; TRANSITION - Atari XL/XE edition
; Native 6502 program, assembled with MADS 2.x
;
; Based on transition.txt by NinaBirb. The display/build structure follows
; atari/sokoban-3d, which remains an unchanged reference project.
; ---------------------------------------------------------------------------

        opt h+

; OS shadow registers
SDMCTL  = $022f
SDLSTL  = $0230
COLOR0  = $02c4
COLOR1  = $02c5
COLOR2  = $02c6
COLOR3  = $02c7
COLBK   = $02c8
PCOLR0  = $02c0
PCOLR1  = $02c1
PCOLR2  = $02c2
PCOLR3  = $02c3
GPRIOR  = $026f
CHBAS   = $02f4
STICK0  = $0278
STRIG0  = $0284
ATRACT  = $004d
RTCLOK2 = $0014
CH      = $02fc

; Hardware registers
AUDF4   = $d206               ; sound effects; voices 1-3 and the drums are music
AUDC4   = $d207
SETVBV  = $e45c
XITVBV  = $e462
SKSTAT  = $d20f
CONSOL  = $d01f
PRIOR   = $d01b
NMIEN   = $d40e

; Entity collision layer
E_NONE     = 0
E_WALL1    = 1
E_WALL2    = 2
E_GWALL    = 3
E_LOCK1    = 4
E_LOCK2    = 5
E_GLOCK    = 6
E_PLAYER1  = 7
E_PLAYER2  = 8
E_GPLAYER  = 9
E_PPLAYER1 = 10
E_PPLAYER2 = 11
E_CRATE1   = 12
E_CRATE2   = 13
E_GCRATE   = 14
E_PCRATE1  = 15
E_PCRATE2  = 16
E_KEY1     = 17
E_KEY2     = 18
E_GKEY     = 19
E_PKEY1    = 20
E_PKEY2    = 21
E_DEAD1    = 22
E_DEAD2    = 23
E_GDEAD    = 24

; Persistent spawn layer
S_NONE   = 0
S_WALL1  = 1
S_WALL2  = 2
S_LOCK1  = 3
S_LOCK2  = 4
S_KEY1   = 5
S_KEY2   = 6
S_CRATE1 = 7
S_CRATE2 = 8
S_DEAD1  = 9
S_DEAD2  = 10

; Floor layer bits
F_TARGET = 1
F_DEATH  = 2
F_FLAG   = 4
F_NFLAG  = 8

; GTIA mode 10 palette indexes. Blue and gray deliberately have separate,
; fixed registers: blue marks the immutable/purple family and player clothing,
; while gray is reserved for inactive players.
P_DARK   = 0
P_ORANGE = 1
P_WHITE  = 2
P_BLUE   = 3
P_GRAY   = 4
P_GREEN1 = 5
P_GREEN2 = 6
P_YELLOW = 7
P_BROWN  = 8
P_TRANS  = $ff

WALL_EDGE_TOP    = 1
WALL_EDGE_BOTTOM = 2
WALL_EDGE_LEFT   = 4
WALL_EDGE_RIGHT  = 8

SCREEN       = $8000
CHARSET      = $8400
DLIST_TEXT   = $8800
DLIST_GAME   = $8900
DLIST_TITLE  = $8a00
GAME_SCREEN1 = $4000
GAME_SCREEN2 = $5000
GAME_SCREEN3 = $6000
TITLE_BITMAP = $7000
DESCRIPTION_TEXT = $7a00
GAME_SCREEN1_END = GAME_SCREEN1+$0a00
GAME_SCREEN2_END = GAME_SCREEN2+$0a00
ENTITY_GRID  = $9000
SPAWN_GRID   = $9200
FLOOR_GRID   = $9400
UNDO_GRID    = $9600
VISIBLE_ENTITY = $9800
VISIBLE_FLOOR  = $9900
VISIBLE_DIRTY  = $9a00

BOARD_W = 26
BOARD_H = 13
ROOM_W  = 13
CELL_COUNT = 338
SPRITE_W = 6
SPRITE_H = 7
SPRITE_SIZE = SPRITE_W*SPRITE_H
BOARD_Y = 5
GAME_ROW_BYTES = 40
LEVEL_COUNT = 21
DESCRIPTION_PAGE_COUNT = 5

; Zero-page pointers
str_ptr    = $80
dest_ptr   = $82
cell_ptr   = $84
source_ptr = $86
floor_ptr  = $88
MUS_ZP     = $8a                ; two bytes, used in the vertical blank

; The tile pictures lie under the BASIC ROM: switch it off before they are loaded.
        org $0600
BasicOff
        lda $d301
        ora #$02
        sta $d301
        lda #1
        sta $03f8               ; BASICF: it stays off after RESET
        rts
        ini BasicOff

        org $2000

Start
        sei
        lda #0
        sta SDMCTL
        jsr mus_init
        jsr InitCharset
        mwa #DLIST_TEXT SDLSTL
        lda #>CHARSET
        sta CHBAS
        lda #$c0
        sta NMIEN
        lda #$22
        sta SDMCTL
        cli
        lda #MUS_TITLE
        jsr mus_start
        lda #7
        ldx #>MusicVbi
        ldy #<MusicVbi
        jsr SETVBV

        jsr RunTitleMenu
        lda #MUS_GAME
        jsr mus_start
        lda #0
        sta level_no

BeginLevel
        jsr ShowIntro
        jsr WaitFire
        jsr ResetLevel

MainLoop
        jsr WaitFrame
        lda level_won
        beq ml_play
        jmp LevelWon
ml_play jsr AnimateCells
        lda #0
        sta ATRACT
        jsr ReadKeyboard
        jsr ReadConsole
        jsr ReadJoystick
        jmp MainLoop

; ---------------------------------------------------------------------------
; Input
; ---------------------------------------------------------------------------

ReadKeyboard
        lda CH
        cmp #$ff
        beq rk_done
        pha
        lda #$ff
        sta CH
        pla
        and #$3f
        cmp #$17                ; Z
        bne rk_reset
        jsr UndoMove
        rts
rk_reset
        cmp #$25                ; M
        bne rk_restart
        lda mus_mute
        eor #1
        sta mus_mute
        rts
rk_restart
        cmp #$28                ; R
        bne rk_up
        jsr ResetLevel
        rts
rk_up
        cmp #$0e                ; cursor up
        bne rk_down
        lda #0
        jsr TryMove
        rts
rk_down
        cmp #$0f
        bne rk_left
        lda #1
        jsr TryMove
        rts
rk_left
        cmp #$06
        bne rk_right
        lda #2
        jsr TryMove
        rts
rk_right
        cmp #$07
        bne rk_done
        lda #3
        jsr TryMove
rk_done
        rts

ReadConsole
        lda CONSOL
        cmp #7
        bne rc_pressed
        lda #0
        sta console_latch
        rts
rc_pressed
        lda console_latch
        bne rc_done
        lda #1
        sta console_latch
        lda CONSOL
        and #4                  ; OPTION
        bne rc_select
        jsr UndoMove
        rts
rc_select
        lda CONSOL
        and #2                  ; SELECT
        bne rc_done
        jsr ResetLevel
rc_done
        rts

ReadJoystick
        lda input_delay
        beq rj_ready
        dec input_delay
rj_ready
        lda STICK0
        cmp #15
        bne rj_direction
        lda #0
        sta input_delay
        sta joy_held
        rts
rj_direction
        ldx input_delay
        bne rj_done
        cmp #14
        bne rj_down
        lda #0
        jsr rj_move
        rts
rj_down
        cmp #13
        bne rj_left
        lda #1
        jsr rj_move
        rts
rj_left
        cmp #11
        bne rj_right
        lda #2
        jsr rj_move
        rts
rj_right
        cmp #7
        bne rj_done
        lda #3
        jsr rj_move
rj_done
        rts
rj_move jsr TryMove
        lda #1
        sta joy_held
        rts

; ---------------------------------------------------------------------------
; Movement and push chains
; ---------------------------------------------------------------------------

TryMove
        ldx player_type
        bne tm_alive
        jmp tm_blocked
tm_alive
        sta direction
        ldx #0
        stx chain_len
        stx slide_count
        tax
        lda player_x
        clc
        adc dx_table,x
        sta next_x
        lda player_y
        clc
        adc dy_table,x
        sta next_y
        lda next_x
        cmp #BOARD_W
        bcc tm_y_in_bounds
        jmp tm_blocked
tm_y_in_bounds
        lda next_y
        cmp #BOARD_H
        bcc tm_get_destination
        jmp tm_blocked

tm_get_destination
        ldx next_x
        ldy next_y
        jsr GetEntity
        sta scan_entity
        bne tm_destination_occupied
        jmp tm_walk
tm_destination_occupied
        jsr IsPushable
        bcs tm_begin_scan
        jmp tm_blocked

tm_begin_scan
        lda #0
        sta chain_len
        lda next_x
        sta scan_x
        lda next_y
        sta scan_y
tm_scan
        ldx scan_x
        ldy scan_y
        jsr GetEntity
        sta scan_entity
        bne tm_scan_occupied
        jmp tm_push
tm_scan_occupied
        jsr IsPushable
        bcc tm_scan_blocker
        ldx chain_len
        lda scan_x
        sta chain_x,x
        lda scan_y
        sta chain_y,x
        lda scan_entity
        sta chain_entity,x
        inc chain_len
        ldx direction
        lda scan_x
        clc
        adc dx_table,x
        sta scan_x
        lda scan_y
        clc
        adc dy_table,x
        sta scan_y
        lda scan_x
        cmp #BOARD_W
        bcc tm_scan_y_bounds
        jmp tm_blocked
tm_scan_y_bounds
        lda scan_y
        cmp #BOARD_H
        bcc tm_scan
        jmp tm_blocked

tm_scan_blocker
        lda scan_entity
        jsr IsLock
        bcs tm_have_lock
        jmp tm_blocked
tm_have_lock
        ldx chain_len
        bne tm_have_chain
        jmp tm_blocked
tm_have_chain
        dex
        lda chain_entity,x
        jsr IsKey
        bcs tm_key_unlocks
        jmp tm_blocked
tm_key_unlocks
        jmp tm_unlock

tm_walk
        jsr SaveUndo
        ldx player_x
        ldy player_y
        lda #E_NONE
        jsr SetEntity
        ldx next_x
        ldy next_y
        lda player_type
        jsr SetEntity
        lda next_x
        sta player_x
        lda next_y
        sta player_y
        jmp tm_finish

tm_push
        jsr SaveUndo
        lda scan_x
        sta shift_x
        lda scan_y
        sta shift_y
        ldx chain_len
        dex
tm_shift_loop
        stx chain_index
        lda chain_entity,x
        pha
        ldx shift_x
        ldy shift_y
        pla
        jsr SetEntity
        ldx chain_index
        lda chain_x,x
        sta shift_x
        lda chain_y,x
        sta shift_y
        dex
        bpl tm_shift_loop
        lda chain_len
        sta slide_count
        inc pushes
        jmp tm_place_player

tm_unlock
        jsr SaveUndo
        ldx chain_len           ; the key itself does not slide
        dex
        stx slide_count
        ; Remove the lock and the key that reached it.
        ldx scan_x
        ldy scan_y
        lda #E_NONE
        jsr SetEntity
        ldx chain_len
        dex
        stx chain_index
        lda chain_x,x
        sta shift_x
        lda chain_y,x
        sta shift_y
        ldx shift_x
        ldy shift_y
        lda #E_NONE
        jsr SetEntity
        ldx chain_index
        dex
        bmi tm_place_player
tm_unlock_shift
        stx chain_index
        lda chain_entity,x
        pha
        ldx shift_x
        ldy shift_y
        pla
        jsr SetEntity
        ldx chain_index
        lda chain_x,x
        sta shift_x
        lda chain_y,x
        sta shift_y
        dex
        bpl tm_unlock_shift
        lda #$70
        ldx #4
        jsr Sfx

tm_place_player
        ldx player_x
        ldy player_y
        lda #E_NONE
        jsr SetEntity
        ldx next_x
        ldy next_y
        lda player_type
        jsr SetEntity
        lda next_x
        sta player_x
        lda next_y
        sta player_y

tm_finish
        inc moves
        lda move_sound_timer
        bne tm_sound
        lda #$98
        ldx #1
        jsr Sfx
tm_sound
        jsr StartSlide
        jsr ApplyLateRules
        jsr FinishSlide
        ldx #0
        lda joy_held
        bne tm_repeat
        ldx #5                  ; a short touch is one step
tm_repeat
        stx input_delay
        rts

tm_blocked
        lda #12
        sta hero_bump
        sta input_delay
        lda #0
        sta idle_lo
        sta idle_hi
        lda #$e0
        ldx #2
        jmp Sfx

; A=entity. Carry set for a pushable object.
IsPushable
        cmp #E_CRATE1
        bcc ip_no
        cmp #E_GDEAD+1
        bcs ip_no
        ; Locks are below this range; players are below crates.
        sec
        rts
ip_no
        clc
        rts

IsKey
        cmp #E_KEY1
        bcc ik_no
        cmp #E_PKEY2+1
        bcs ik_no
        sec
        rts
ik_no
        clc
        rts

IsLock
        cmp #E_LOCK1
        bcc il_no
        cmp #E_GLOCK+1
        bcs il_no
        sec
        rts
il_no
        clc
        rts

IsCrate
        cmp #E_CRATE1
        bcc ic_no
        cmp #E_PCRATE2+1
        bcs ic_no
        sec
        rts
ic_no
        clc
        rts

IsGObject
        cmp #E_GWALL
        beq igo_yes
        cmp #E_GPLAYER
        beq igo_yes
        cmp #E_GCRATE
        beq igo_yes
        cmp #E_GKEY
        beq igo_yes
        cmp #E_GDEAD
        beq igo_yes
        clc
        rts
igo_yes
        sec
        rts

; ---------------------------------------------------------------------------
; PuzzleScript late-rule phases
; ---------------------------------------------------------------------------

ApplyLateRules
        jsr FindPlayer
        bcs alr_have_player
        jmp alr_targets
alr_have_player
        ldx player_x
        ldy player_y
        jsr GetFloor
        and #F_DEATH
        beq alr_special
        jsr HandleDeath

alr_special
        jsr FindPlayer
        bcs alr_have_special_player
        jmp alr_targets
alr_have_special_player
        jsr ApplyBlockedTransfers

        ; Reset the object family belonging to the room left behind. This is
        ; deliberately before ordinary boundary respawning, as in the source.
        jsr FindPlayer
        bcs alr_have_reset_player
        jmp alr_targets
alr_have_reset_player
        lda player_x
        cmp #ROOM_W
        bcc alr_reset_room2
        jsr ResetRoom1Objects
        jmp alr_boundary
alr_reset_room2
        jsr ResetRoom2Objects

alr_boundary
        jsr FindPlayer
        bcc alr_targets
        lda player_type
        cmp #E_PLAYER1
        bne alr_check_player2
        lda player_x
        cmp #ROOM_W
        bcc alr_targets
        ldx player_x
        ldy player_y
        lda #E_NONE
        jsr SetEntity
        lda reset1_x
        cmp #$ff
        beq alr_targets
        ldx reset1_x
        ldy reset1_y
        jsr GetEntity
        jsr IsGObject
        bcs alr_no_player
        ldx reset1_x
        ldy reset1_y
        lda #E_PLAYER1
        jsr SetEntity
        jmp alr_refresh

alr_check_player2
        cmp #E_PLAYER2
        bne alr_targets
        lda player_x
        cmp #ROOM_W
        bcs alr_targets
        ldx player_x
        ldy player_y
        lda #E_NONE
        jsr SetEntity
        lda reset2_x
        cmp #$ff
        beq alr_targets
        ldx reset2_x
        ldy reset2_y
        jsr GetEntity
        bne alr_no_player
        ldx reset2_x
        ldy reset2_y
        lda #E_PLAYER2
        jsr SetEntity
alr_refresh
        jsr FindPlayer
        lda #$48
        ldx #2
        jsr Sfx
        jmp alr_targets
alr_no_player
        jsr FindPlayer

alr_targets
        jsr UpdateTargets
        jsr CheckWin
        rts

ApplyBlockedTransfers
        lda player_type
        cmp #E_PLAYER1
        bne abt_player2
        lda player_x
        cmp #ROOM_W
        bcs abt_p1_crossed
        rts
abt_p1_crossed
        lda reset1_x
        cmp #$ff
        bne abt_p1_has_reset
        rts
abt_p1_has_reset
        ldx reset1_x
        ldy reset1_y
        jsr GetEntity
        jsr IsGObject
        bcs abt_p1_blocked
        rts
abt_p1_blocked

        lda #E_DEAD1
        jsr FindTypeRoom2
        bcs abt_p1_room2
        lda #E_DEAD1
        jsr FindTypeAll
        bcs abt_p1_dead_found
        rts
abt_p1_dead_found
        lda #E_PLAYER1
        sta transfer_type
        jmp abt_do_player1
abt_p1_room2
        lda #E_PLAYER2
        sta transfer_type
abt_do_player1
        ldx player_x
        ldy player_y
        lda #E_NONE
        jsr SetEntity
        lda #$ff
        sta reset1_x
        ldx found_x
        ldy found_y
        lda transfer_type
        jsr SetEntity
        lda transfer_type
        cmp #E_PLAYER2
        bne abt_set_reset1
        lda found_x
        sta reset2_x
        lda found_y
        sta reset2_y
        jmp abt_refresh
abt_set_reset1
        lda found_x
        sta reset1_x
        lda found_y
        sta reset1_y
        jmp abt_refresh

abt_player2
        cmp #E_PLAYER2
        beq abt_p2_type
        rts
abt_p2_type
        lda player_x
        cmp #ROOM_W
        bcc abt_p2_crossed
        rts
abt_p2_crossed
        lda reset2_x
        cmp #$ff
        bne abt_p2_has_reset
        rts
abt_p2_has_reset
        ldx reset2_x
        ldy reset2_y
        jsr GetEntity
        jsr IsGObject
        bcs abt_p2_blocked
        rts
abt_p2_blocked

        lda #E_DEAD2
        jsr FindTypeRoom1
        bcs abt_p2_room1
        lda #E_DEAD1
        jsr FindTypeRoom1
        bcs abt_p2_room1
        lda #E_DEAD2
        jsr FindTypeAll
        bcs abt_p2_dead_found
        rts
abt_p2_dead_found
        lda #E_PLAYER2
        sta transfer_type
        jmp abt_do_player2
abt_p2_room1
        lda #E_PLAYER1
        sta transfer_type
abt_do_player2
        ldx player_x
        ldy player_y
        lda #E_NONE
        jsr SetEntity
        lda #$ff
        sta reset2_x
        ldx found_x
        ldy found_y
        lda transfer_type
        jsr SetEntity
        lda transfer_type
        cmp #E_PLAYER1
        bne abt_set_reset2
        lda found_x
        sta reset1_x
        lda found_y
        sta reset1_y
        jmp abt_refresh
abt_set_reset2
        lda found_x
        sta reset2_x
        lda found_y
        sta reset2_y
abt_refresh
        jsr FindPlayer
        lda #$48
        ldx #2
        jsr Sfx
abt_done
        rts

HandleDeath
        lda player_type
        sta dead_player_type
        ldx player_x
        ldy player_y
        lda #E_NONE
        jsr SetEntity

        ; First source rule: a Player1 with a start place keeps being Player1.
        lda dead_player_type
        cmp #E_PLAYER1
        bne hd_other
        lda reset1_x
        cmp #$ff
        beq hd_other
        lda #E_DEAD1
        jsr FindTypeAll
        bcs hd_player1
hd_other
        lda #E_DEAD1
        jsr FindTypeRoom2
        bcs hd_player2
        lda #E_DEAD2
        jsr FindTypeRoom1
        bcs hd_player1
        lda #E_GDEAD
        jsr FindTypeAll
        bcs hd_gplayer
        lda #E_DEAD1
        jsr FindTypeAll
        bcs hd_player1
        lda #E_DEAD2
        jsr FindTypeAll
        bcs hd_player2
        jmp hd_sound            ; no body left: the player is gone, as in the source

hd_player1
        lda #E_PLAYER1
        sta transfer_type
        lda found_x
        sta reset1_x
        lda found_y
        sta reset1_y
        jmp hd_place
hd_player2
        lda #E_PLAYER2
        sta transfer_type
        lda found_x
        sta reset2_x
        lda found_y
        sta reset2_y
        jmp hd_place
hd_gplayer
        lda #E_GPLAYER
        sta transfer_type
hd_place
        ldx found_x
        ldy found_y
        lda transfer_type
        jsr SetEntity
        jmp hd_sound

hd_sound
        jsr FindPlayer
        bcc hd_tone
        ldx player_x            ; the new body may lie on a hazard as well
        ldy player_y
        jsr GetFloor
        and #F_DEATH
        beq hd_tone
        jmp HandleDeath
hd_tone
        lda #$b8
        ldx #4
        jsr Sfx
        rts

; Remove every Room 1 family object, then recreate it at unblocked spawners.
ResetRoom1Objects
        ldy #1
        bne ResetFamily
ResetRoom2Objects
        ldy #2
ResetFamily
        sty reset_family
        ldx #0
rf_low  ldy ENTITY_GRID,x
        lda ent_family,y
        and reset_family
        beq rf_l1
        lda #E_NONE
        sta ENTITY_GRID,x
rf_l1   ldy SPAWN_GRID,x
        beq rf_l2
        lda spawn_family,y
        and reset_family
        beq rf_l2
        lda ENTITY_GRID,x
        bne rf_l2
        lda spawn_entity,y
        sta ENTITY_GRID,x
rf_l2   inx
        bne rf_low
rf_high ldy ENTITY_GRID+$100,x
        lda ent_family,y
        and reset_family
        beq rf_h1
        lda #E_NONE
        sta ENTITY_GRID+$100,x
rf_h1   ldy SPAWN_GRID+$100,x
        beq rf_h2
        lda spawn_family,y
        and reset_family
        beq rf_h2
        lda ENTITY_GRID+$100,x
        bne rf_h2
        lda spawn_entity,y
        sta ENTITY_GRID+$100,x
rf_h2   inx
        cpx #CELL_COUNT-256
        bne rf_high
        rts
;                 none w1 w2 gw l1 l2 gl  players     c1 c2 gc pc pc  k1 k2 gk pk pk  d1 d2 gd
ent_family   dta  0,   1, 2, 0, 1, 2, 0,  0,0,0,0,0,  1, 2, 0, 0, 0,  1, 2, 0, 0, 0,  1, 2, 0
spawn_family dta  0,1,2,1,2,1,2,1,2,1,2
spawn_entity dta  0,E_WALL1,E_WALL2,E_LOCK1,E_LOCK2,E_KEY1,E_KEY2,E_CRATE1,E_CRATE2,E_DEAD1,E_DEAD2

UpdateTargets
        lda #0
        sta has_target
        sta open_target
        tax
ut_low  lda FLOOR_GRID,x
        lsr                     ; F_TARGET
        bcc ut_l1
        sta has_target
        inc has_target
        lda ENTITY_GRID,x
        jsr IsCrate
        bcs ut_l1
        inc open_target
ut_l1   inx
        bne ut_low
ut_high lda FLOOR_GRID+$100,x
        lsr
        bcc ut_h1
        sta has_target
        inc has_target
        lda ENTITY_GRID+$100,x
        jsr IsCrate
        bcs ut_h1
        inc open_target
ut_h1   inx
        cpx #CELL_COUNT-256
        bne ut_high
        lda has_target
        beq ut_done
        ldy #F_FLAG
        lda open_target
        beq ut_flags
        ldy #F_NFLAG
ut_flags
        sty floor_temp
        ldx #0
utf_low lda FLOOR_GRID,x
        and #F_FLAG+F_NFLAG
        beq utf_l1
        lda FLOOR_GRID,x
        and #$f3
        ora floor_temp
        sta FLOOR_GRID,x
utf_l1  inx
        bne utf_low
utf_high
        lda FLOOR_GRID+$100,x
        and #F_FLAG+F_NFLAG
        beq utf_h1
        lda FLOOR_GRID+$100,x
        and #$f3
        ora floor_temp
        sta FLOOR_GRID+$100,x
utf_h1  inx
        cpx #CELL_COUNT-256
        bne utf_high
ut_done rts

CheckWin
        jsr FindPlayer
        bcc ckw_no
        ldx player_x
        ldy player_y
        jsr GetFloor
        and #F_FLAG
        beq ckw_no
        lda #1
        sta level_won           ; MainLoop goes on from there
ckw_no
        rts

LevelWon
        jsr VictorySound
        ldx #60                 ; he dances
lw_wait jsr WaitFrame
        dex
        bne lw_wait
        jsr ShowClear
        jsr WaitFire
        inc level_no
        lda level_no
        cmp #LEVEL_COUNT
        bcc lw_next
        jsr ShowComplete
        jsr WaitFire
        lda #0
        sta level_no
lw_next
        jmp BeginLevel

; ---------------------------------------------------------------------------
; Level loading and undo
; ---------------------------------------------------------------------------

ResetLevel
        ldx level_no
        lda level_pack_lo,x
        sta source_ptr
        lda level_pack_hi,x
        sta source_ptr+1
        mwa #ENTITY_GRID dest_ptr
        mwa #SPAWN_GRID cell_ptr
        lda #<FLOOR_GRID
        sta floor_ptr
        lda #>FLOOR_GRID
        sta floor_ptr+1
        lda #$ff
        sta reset1_x
        sta reset1_y
        sta reset2_x
        sta reset2_y
        lda #0
        sta load_x
        sta load_y
        sta moves
        sta pushes
        sta undo_valid
        sta level_won
        sta hero_hide
        lda #1                  ; face down when a level first appears
        sta direction

rl_cell
        jsr NextLevelChar
        lda #E_NONE
        sta load_entity
        lda #S_NONE
        sta load_spawn
        lda #0
        sta load_floor
        jsr DecodeLevelChar
        ldy #0
        lda load_entity
        sta (dest_ptr),y
        lda load_spawn
        sta (cell_ptr),y
        lda load_floor
        sta (floor_ptr),y
        jsr IncrementLoadPointers
        inc load_x
        lda load_x
        cmp #BOARD_W
        bne rl_cell
        lda #0
        sta load_x
        inc load_y
        lda load_y
        cmp #BOARD_H
        bne rl_cell

        jsr FindPlayer
        jsr UpdateTargets
        jmp DrawBoard

DecodeLevelChar
        lda level_char
        cmp #'#'
        bne dlc_wall2
        lda #E_WALL1
        sta load_entity
        lda #S_WALL1
        sta load_spawn
        rts
dlc_wall2
        cmp #'z'
        bne dlc_gwall
        lda #E_WALL2
        sta load_entity
        lda #S_WALL2
        sta load_spawn
        rts
dlc_gwall
        cmp #'r'
        bne dlc_gplayer
        lda #E_GWALL
        sta load_entity
        rts
dlc_gplayer
        cmp #'g'
        bne dlc_player1a
        lda #E_GPLAYER
        sta load_entity
        rts
dlc_player1a
        cmp #'P'
        beq dlc_player1
        cmp #'p'
        bne dlc_crate1
dlc_player1
        lda #E_PLAYER1
        sta load_entity
        lda load_x
        sta reset1_x
        lda load_y
        sta reset1_y
        rts
dlc_crate1
        cmp #'*'
        bne dlc_crate2
        lda #E_CRATE1
        sta load_entity
        lda #S_CRATE1
        sta load_spawn
        rts
dlc_crate2
        cmp #'$'
        bne dlc_gcrate
        lda #E_CRATE2
        sta load_entity
        lda #S_CRATE2
        sta load_spawn
        rts
dlc_gcrate
        cmp #'h'
        bne dlc_gcrate_target
        lda #E_GCRATE
        sta load_entity
        rts
dlc_gcrate_target
        cmp #'&'
        bne dlc_target_upper
        lda #E_GCRATE
        sta load_entity
        lda #F_TARGET
        sta load_floor
        rts
dlc_target_upper
        cmp #'O'
        beq dlc_target
        cmp #'o'
        bne dlc_lock1
dlc_target
        lda #F_TARGET
        sta load_floor
        rts
dlc_lock1
        cmp #'l'
        bne dlc_lock2
        lda #E_LOCK1
        sta load_entity
        lda #S_LOCK1
        sta load_spawn
        rts
dlc_lock2
        cmp #'m'
        bne dlc_key1
        lda #E_LOCK2
        sta load_entity
        lda #S_LOCK2
        sta load_spawn
        rts
dlc_key1
        cmp #'j'
        bne dlc_key2
        lda #E_KEY1
        sta load_entity
        lda #S_KEY1
        sta load_spawn
        rts
dlc_key2
        cmp #'q'
        bne dlc_gkey
        lda #E_KEY2
        sta load_entity
        lda #S_KEY2
        sta load_spawn
        rts
dlc_gkey
        cmp #'b'
        bne dlc_glock
        lda #E_GKEY
        sta load_entity
        rts
dlc_glock
        cmp #'x'
        bne dlc_pcrate1
        lda #E_GLOCK
        sta load_entity
        rts
dlc_pcrate1
        cmp #'f'
        bne dlc_pcrate2
        lda #E_PCRATE1
        sta load_entity
        rts
dlc_pcrate2
        cmp #'n'
        bne dlc_pkey1
        lda #E_PCRATE2
        sta load_entity
        rts
dlc_pkey1
        cmp #'c'
        bne dlc_pkey2
        lda #E_PKEY1
        sta load_entity
        rts
dlc_pkey2
        cmp #'s'
        bne dlc_flag
        lda #E_PKEY2
        sta load_entity
        rts
dlc_flag
        cmp #'a'
        bne dlc_nflag
        lda #F_FLAG
        sta load_floor
        rts
dlc_nflag
        cmp #'%'
        bne dlc_death
        lda #F_NFLAG
        sta load_floor
        rts
dlc_death
        cmp #'d'
        bne dlc_dead1
        lda #F_DEATH
        sta load_floor
        rts
dlc_dead1
        cmp #'3'
        bne dlc_dead2
        lda #E_DEAD1
        sta load_entity
        lda #S_DEAD1
        sta load_spawn
        rts
dlc_dead2
        cmp #'4'
        bne dlc_gdead
        lda #E_DEAD2
        sta load_entity
        lda #S_DEAD2
        sta load_spawn
        rts
dlc_gdead
        cmp #'5'
        bne dlc_pplayer1
        lda #E_GDEAD
        sta load_entity
        rts
dlc_pplayer1
        cmp #'6'
        bne dlc_pplayer2
        lda #E_PPLAYER1
        sta load_entity
        rts
dlc_pplayer2
        cmp #'7'
        bne dlc_player2
        lda #E_PPLAYER2
        sta load_entity
        rts
dlc_player2
        cmp #'8'
        bne dlc_crate2_target
        lda #E_PLAYER2
        sta load_entity
        lda load_x
        sta reset2_x
        lda load_y
        sta reset2_y
        rts
dlc_crate2_target
        cmp #'9'
        bne dlc_crate1_target
        lda #E_CRATE2
        sta load_entity
        lda #S_CRATE2
        sta load_spawn
        lda #F_TARGET
        sta load_floor
        rts
dlc_crate1_target
        cmp #'0'
        bne dlc_done
        lda #E_CRATE1
        sta load_entity
        lda #S_CRATE1
        sta load_spawn
        lda #F_TARGET
        sta load_floor
dlc_done
        rts

; Packed maps: a byte above 127 repeats the next character (byte - 128) times.
NextLevelChar
        lda pack_count
        beq nlc_new
        dec pack_count
        rts
nlc_new jsr nlc_byte
        bpl nlc_char
        and #$7f
        sta pack_count
        dec pack_count
        jsr nlc_byte
nlc_char
        sta level_char
        rts
nlc_byte
        ldy #0
        lda (source_ptr),y
        inc source_ptr
        bne nlc_ok
        inc source_ptr+1
nlc_ok  cmp #0                  ; the sign for the caller
        rts
pack_count dta 0

IncrementLoadPointers
        inc dest_ptr
        bne ilp_spawn
        inc dest_ptr+1
ilp_spawn
        inc cell_ptr
        bne ilp_floor
        inc cell_ptr+1
ilp_floor
        inc floor_ptr
        bne ilp_done
        inc floor_ptr+1
ilp_done
        rts

SaveUndo
        ldx #0
su_page
        lda ENTITY_GRID,x
        sta UNDO_GRID,x
        inx
        bne su_page
        ldx #0
su_tail
        lda ENTITY_GRID+$100,x
        sta UNDO_GRID+$100,x
        inx
        cpx #82
        bne su_tail
        lda reset1_x
        sta undo_reset1_x
        lda reset1_y
        sta undo_reset1_y
        lda reset2_x
        sta undo_reset2_x
        lda reset2_y
        sta undo_reset2_y
        lda moves
        sta undo_moves
        lda pushes
        sta undo_pushes
        lda #1
        sta undo_valid
        rts

UndoMove
        lda undo_valid
        bne um_restore
        rts
um_restore
        ldx #0
um_page
        lda UNDO_GRID,x
        sta ENTITY_GRID,x
        inx
        bne um_page
        ldx #0
um_tail
        lda UNDO_GRID+$100,x
        sta ENTITY_GRID+$100,x
        inx
        cpx #82
        bne um_tail
        lda undo_reset1_x
        sta reset1_x
        lda undo_reset1_y
        sta reset1_y
        lda undo_reset2_x
        sta reset2_x
        lda undo_reset2_y
        sta reset2_y
        lda undo_moves
        sta moves
        lda undo_pushes
        sta pushes
        lda #0
        sta undo_valid
        jsr FindPlayer
        jsr UpdateTargets
        jmp SyncView

; ---------------------------------------------------------------------------
; Grid helpers
; ---------------------------------------------------------------------------

CalcIndex
        stx calc_x
        lda row_offset_lo,y
        clc
        adc calc_x
        sta grid_index
        lda row_offset_hi,y
        adc #0
        sta grid_index+1
        rts

PointEntity
        jsr CalcIndex
        lda #<ENTITY_GRID
        clc
        adc grid_index
        sta cell_ptr
        lda #>ENTITY_GRID
        adc grid_index+1
        sta cell_ptr+1
        rts

GetEntity
        jsr PointEntity
        ldy #0
        lda (cell_ptr),y
        rts

SetEntity
        pha
        jsr PointEntity
        pla
        ldy #0
        sta (cell_ptr),y
        rts

PointSpawn
        jsr CalcIndex
        lda #<SPAWN_GRID
        clc
        adc grid_index
        sta cell_ptr
        lda #>SPAWN_GRID
        adc grid_index+1
        sta cell_ptr+1
        rts

GetSpawn
        jsr PointSpawn
        ldy #0
        lda (cell_ptr),y
        rts

PointUndo
        jsr CalcIndex
        lda #<UNDO_GRID
        clc
        adc grid_index
        sta cell_ptr
        lda #>UNDO_GRID
        adc grid_index+1
        sta cell_ptr+1
        rts

GetUndoEntity
        jsr PointUndo
        ldy #0
        lda (cell_ptr),y
        rts

PointFloor
        jsr CalcIndex
        lda #<FLOOR_GRID
        clc
        adc grid_index
        sta cell_ptr
        lda #>FLOOR_GRID
        adc grid_index+1
        sta cell_ptr+1
        rts

GetFloor
        jsr PointFloor
        ldy #0
        lda (cell_ptr),y
        rts

SetFloor
        pha
        jsr PointFloor
        pla
        ldy #0
        sta (cell_ptr),y
        rts

FindPlayer
        ldx #0
fp_low  lda ENTITY_GRID,x
        sec
        sbc #E_PLAYER1
        cmp #E_PPLAYER2-E_PLAYER1+1
        bcc fp_in_low
        inx
        bne fp_low
fp_high lda ENTITY_GRID+$100,x
        sec
        sbc #E_PLAYER1
        cmp #E_PPLAYER2-E_PLAYER1+1
        bcc fp_in_high
        inx
        cpx #CELL_COUNT-256
        bne fp_high
        lda #E_NONE             ; nobody left: TryMove must not bring him back
        sta player_type
        clc
        rts
fp_in_high
        adc #E_PLAYER1
        sta player_type
        txa
        clc
        adc #22                 ; 256 = 9 rows and 22 cells
        ldy #9
        bne fp_row
fp_in_low
        adc #E_PLAYER1
        sta player_type
        txa
        ldy #0
fp_row  cmp #BOARD_W
        bcc fp_found
        sbc #BOARD_W
        iny
        bne fp_row
fp_found
        sta player_x
        sty player_y
        sec
        rts

FindTypeRoom1
        sta find_type
        lda #0
        sta find_start_x
        lda #ROOM_W
        sta find_end_x
        jmp FindTypeRange

FindTypeRoom2
        sta find_type
        lda #ROOM_W
        sta find_start_x
        lda #BOARD_W
        sta find_end_x
        jmp FindTypeRange

FindTypeAll
        sta find_type
        lda #0
        sta find_start_x
        lda #BOARD_W
        sta find_end_x

FindTypeRange
        lda #0
        sta find_y
ftr_row
        lda find_start_x
        sta find_x
ftr_col
        ldx find_x
        ldy find_y
        jsr GetEntity
        cmp find_type
        beq ftr_found
        inc find_x
        lda find_x
        cmp find_end_x
        bne ftr_col
        inc find_y
        lda find_y
        cmp #BOARD_H
        bne ftr_row
        clc
        rts
ftr_found
        lda find_x
        sta found_x
        lda find_y
        sta found_y
        sec
        rts

; ---------------------------------------------------------------------------
; Drawing and screens
; ---------------------------------------------------------------------------

        icl 'engine.asm'
ClearGameBitmap
        mwa #GAME_SCREEN1 dest_ptr
        ldx #10
        jsr ClearGamePages
        mwa #GAME_SCREEN2 dest_ptr
        ldx #10
        jsr ClearGamePages
        mwa #GAME_SCREEN3 dest_ptr
        ldx #10
ClearGamePages
cgb_page
        ldy #0
        lda #$00
cgb_byte
        sta (dest_ptr),y
        iny
        bne cgb_byte
        inc dest_ptr+1
        dex
        bne cgb_page
        rts

ClearTextScreen
        lda #0
        ldx #0
cts_loop
        sta SCREEN,x
        sta SCREEN+$100,x
        inx
        bne cts_loop
        rts

SetTextDisplay
        jsr HideHero
        lda #0
        sta GPRIOR
        sta PRIOR
        mwa #DLIST_TEXT SDLSTL
        lda #$26
        sta COLOR0
        lda #$86
        sta COLOR1
        lda #$c6
        sta COLOR2
        lda #$0e
        sta COLOR3
        lda #$02
        sta COLBK
        rts

InitCharset
        ldx #0
ic_os_loop
        lda $e000,x
        sta CHARSET,x
        lda $e100,x
        sta CHARSET+$100,x
        lda $e200,x
        sta CHARSET+$200,x
        lda $e300,x
        sta CHARSET+$300,x
        inx
        bne ic_os_loop
        rts

PrintAt
        sta print_col
        sty text_color
        lda screen_row_lo,x
        clc
        adc print_col
        sta dest_ptr
        lda screen_row_hi,x
        adc #0
        sta dest_ptr+1
        ldy #0
pa_loop
        lda (str_ptr),y
        beq pa_done
        sec
        sbc #32
        and #$3f
        ora text_color
        sta (dest_ptr),y
        iny
        bne pa_loop
pa_done
        rts

ShowTitle
        jsr SetTitleDisplay
        jsr ClearTextScreen
        mwa #title_tagline_1 str_ptr
        lda #0
        ldx #6
        ldy #$c0
        jsr PrintAt
        mwa #title_tagline_2 str_ptr
        lda #3
        ldx #7
        ldy #$c0
        jsr PrintAt
        jsr DrawTitleMenu
        rts

SetTitleDisplay
        lda #0
        sta GPRIOR
        sta PRIOR
        mwa #DLIST_TITLE SDLSTL
        lda #$26                ; amber bricks
        sta COLOR0
        lda #$86                ; cool blue room
        sta COLOR1
        lda #$ca                ; portal glow
        sta COLOR2
        lda #$0e                ; white title
        sta COLOR3
        lda #$02
        sta COLBK
        rts

DrawTitleMenu
        lda title_choice
        bne dtm_description
        mwa #menu_start_selected str_ptr
        lda #5
        ldx #2
        ldy #$80
        jsr PrintAt
        mwa #menu_description str_ptr
        lda #5
        ldx #3
        ldy #$40
        jsr PrintAt
        rts
dtm_description
        mwa #menu_start str_ptr
        lda #5
        ldx #2
        ldy #$40
        jsr PrintAt
        mwa #menu_description_selected str_ptr
        lda #5
        ldx #3
        ldy #$80
        jsr PrintAt
        rts

RunTitleMenu
        lda #0
        sta title_choice
        jsr WaitRelease         ; discard loader/boot key state before menu input
rtm_redraw
        jsr ShowTitle
rtm_loop
        jsr WaitFrame
        lda #0
        sta ATRACT
        jsr AnimateTitle

        lda CH
        cmp #$ff
        beq rtm_joystick
        pha
        lda #$ff
        sta CH
        pla
        and #$3f
        cmp #$0e                ; cursor up
        beq rtm_move
        cmp #$0f                ; cursor down
        beq rtm_move
        cmp #$21                ; space
        beq rtm_accept
        jmp rtm_loop

rtm_joystick
        lda STICK0
        cmp #14
        beq rtm_move
        cmp #13
        beq rtm_move
        lda CONSOL
        and #2                  ; SELECT changes the menu item
        beq rtm_move
        lda STRIG0
        beq rtm_accept
        lda CONSOL
        and #1                  ; START confirms
        bne rtm_loop

rtm_accept
        lda #$80
        ldx #2
        jsr Tone
        lda title_choice
        beq rtm_start
        jsr ShowDescription
        jmp rtm_redraw
rtm_start
        jsr WaitRelease
        rts

rtm_move
        lda title_choice
        eor #1
        sta title_choice
        jsr DrawTitleMenu
        lda #$b0
        ldx #1
        jsr Tone
rtm_wait_direction
        jsr WaitFrame
        lda #0
        sta ATRACT
        lda STICK0
        cmp #15
        bne rtm_wait_direction
        lda CONSOL
        and #2
        beq rtm_wait_direction
        lda SKSTAT
        and #4                  ; wait for a keyboard cursor key to be released
        beq rtm_wait_direction
        lda #$ff                ; discard any OS keyboard autorepeat event
        sta CH
        jmp rtm_loop

AnimateTitle
        lda RTCLOK2
        lsr
        lsr
        lsr
        and #7
        tax
        lda title_glow,x
        sta COLOR2
        rts

ShowDescription
        lda #0
        sta description_page
sd_page
        jsr SetTextDisplay
        jsr ClearTextScreen
        mwa #description_title str_ptr
        lda #3
        ldx #0
        ldy #$00
        jsr PrintAt

        ldx description_page
        lda description_page_lo,x
        sta str_ptr
        lda description_page_hi,x
        sta str_ptr+1
        lda #2
        sta description_row
        jsr PrintDescriptionLines

        ldx description_page
        cpx #DESCRIPTION_PAGE_COUNT-1
        beq sd_menu_prompt
        mwa #description_next str_ptr
        lda #4
        bne sd_print_prompt
sd_menu_prompt
        mwa #description_menu str_ptr
        lda #4
sd_print_prompt
        ldx #22
        ldy #$c0
        jsr PrintAt
        jsr WaitFire
        inc description_page
        lda description_page
        cmp #DESCRIPTION_PAGE_COUNT
        bcc sd_page
        rts

PrintDescriptionLines
pdl_next
        ldy #0
        lda (str_ptr),y
        cmp #$ff
        beq pdl_done
        lda description_row
        and #3                  ; cycle through all four text colors
        :6 asl
        tay
        lda #0
        ldx description_row
        jsr PrintAt
        iny
        tya
        clc
        adc str_ptr
        sta str_ptr
        bcc pdl_advance_row
        inc str_ptr+1
pdl_advance_row
        inc description_row
        jmp pdl_next
pdl_done
        rts

ShowIntro
        jsr SetTextDisplay
        jsr ClearTextScreen
        mwa #level_text str_ptr
        lda #6
        ldx #5
        ldy #$00
        jsr PrintAt
        lda level_no
        clc
        adc #1
        jsr PutLevelNumber
        ldx level_no
        lda level_title_lo,x
        sta str_ptr
        lda level_title_hi,x
        sta str_ptr+1
        ldy #$ff                ; in the middle of the 20 columns
si_length
        iny
        lda (str_ptr),y
        bne si_length
        sty print_col
        lda #20
        sec
        sbc print_col
        lsr @
        ldx #9
        ldy #$40
        jsr PrintAt
        mwa #controls_text str_ptr
        lda #1
        ldx #14
        ldy #$c0
        jsr PrintAt
        mwa #undo_text str_ptr
        lda #1
        ldx #16
        ldy #$c0
        jsr PrintAt
        mwa #fire_text str_ptr
        lda #3
        ldx #20
        ldy #$80
        jsr PrintAt
        rts

PutLevelNumber
        cmp #10
        bcc pln_one
        ldx #1
pln_tens
        sec
        sbc #10
        cmp #10
        bcc pln_store
        inx
        bne pln_tens
pln_store
        pha
        txa
        ora #16
        sta SCREEN+5*20+12
        pla
        ora #16
        sta SCREEN+5*20+13
        rts
pln_one
        ora #16
        sta SCREEN+5*20+12
        rts

ShowClear
        jsr SetTextDisplay
        jsr ClearTextScreen
        mwa #clear_text str_ptr
        lda #3
        ldx #8
        ldy #$00
        jsr PrintAt
        mwa #continue_text str_ptr
        lda #2
        ldx #17
        ldy #$40
        jsr PrintAt
        rts

ShowComplete
        jsr SetTextDisplay
        jsr ClearTextScreen
        mwa #complete1 str_ptr
        lda #2
        ldx #7
        ldy #$00
        jsr PrintAt
        mwa #complete2 str_ptr
        lda #1
        ldx #11
        ldy #$80
        jsr PrintAt
        mwa #complete3 str_ptr
        lda #1
        ldx #17
        ldy #$40
        jsr PrintAt
        rts

; ---------------------------------------------------------------------------
; Timing and sound
; ---------------------------------------------------------------------------

WaitFrame
        lda RTCLOK2
wf_loop
        cmp RTCLOK2
        beq wf_loop
        rts

WaitFire
        jsr WaitRelease
wf_press
        lda #0
        sta ATRACT
        lda CH
        cmp #$ff
        beq wf_joystick
        pha
        lda #$ff
        sta CH
        pla
        and #$3f
        cmp #$21
        beq wf_got
wf_joystick
        lda STRIG0
        beq wf_got
        lda CONSOL
        and #1
        bne wf_press
wf_got
        lda #$80
        ldx #2
        jsr Tone
        jsr WaitRelease
        rts

WaitRelease
        lda STRIG0
        beq WaitRelease
        lda CONSOL
        and #1
        beq WaitRelease
        lda SKSTAT
        and #4
        beq WaitRelease
        lda #$ff
        sta CH
        rts

Tone
        sta AUDF4
        lda #$a6
        sta AUDC4
        sta mus_sfx
tone_wait
        jsr WaitFrame
        dex
        bne tone_wait
        lda #0
        sta AUDC4
        sta mus_sfx
        rts

; A=pitch, X=frames.  Does not wait; GameVbi ends it.
Sfx
        sta AUDF4
        lda #$a6
        sta AUDC4
        sta mus_sfx
        stx move_sound_timer
        rts

VictorySound
        lda #$a0
        ldx #3
        jsr Tone
        lda #$78
        ldx #3
        jsr Tone
        lda #$58
        ldx #3
        jsr Tone
        lda #$38
        ldx #6
        jsr Tone
        rts

; ---------------------------------------------------------------------------
dx_table dta 0,0,$ff,1
dy_table dta $ff,1,0,0
row_offset_lo
        dta l(0),l(26),l(52),l(78),l(104),l(130),l(156)
        dta l(182),l(208),l(234),l(260),l(286),l(312)
row_offset_hi
        dta h(0),h(26),h(52),h(78),h(104),h(130),h(156)
        dta h(182),h(208),h(234),h(260),h(286),h(312)

title_tagline_1 dta c'KLON GRY TRANSITION',0
title_tagline_2 dta c'Z PUZZLESCRIPT',0
menu_start_selected dta c'> NOWA GRA',0
menu_start          dta c'  NOWA GRA',0
menu_description_selected dta c'> OPIS GRY',0
menu_description          dta c'  OPIS GRY',0
description_title dta c'HISTORIA ROMKA',0
description_next  dta c'FIRE - DALEJ',0
description_menu  dta c'FIRE - MENU',0

description_page_lo
        dta l(description_page_1),l(description_page_2)
        dta l(description_page_3),l(description_page_4)
        dta l(description_page_5)
description_page_hi
        dta h(description_page_1),h(description_page_2)
        dta h(description_page_3),h(description_page_4)
        dta h(description_page_5)

fire_text     dta c'FIRE OR START',0
level_text    dta c'LEVEL',0
controls_text dta c'JOYSTICK: MOVE',0
undo_text     dta c'Z UNDO  R RESTART',0
clear_text    dta c'LEVEL CLEAR!',0
continue_text dta c'FIRE TO CONTINUE',0
complete1     dta c'ROMEK COMPLETE',0
complete2     dta c'ALL ROOMS RESTORED',0
complete3     dta c'FIRE TO PLAY AGAIN',0
title_glow    dta $c4,$c6,$c8,$ca,$cc,$ce,$cc,$c8

level_title_lo
        dta l(level_title_00),l(level_title_01),l(level_title_02)
        dta l(level_title_03),l(level_title_04),l(level_title_05)
        dta l(level_title_06),l(level_title_07),l(level_title_08)
        dta l(level_title_09),l(level_title_10),l(level_title_11)
        dta l(level_title_12),l(level_title_13),l(level_title_14)
        dta l(level_title_15),l(level_title_16),l(level_title_17)
        dta l(level_title_18),l(level_title_19),l(level_title_20)
level_title_hi
        dta h(level_title_00),h(level_title_01),h(level_title_02)
        dta h(level_title_03),h(level_title_04),h(level_title_05)
        dta h(level_title_06),h(level_title_07),h(level_title_08)
        dta h(level_title_09),h(level_title_10),h(level_title_11)
        dta h(level_title_12),h(level_title_13),h(level_title_14)
        dta h(level_title_15),h(level_title_16),h(level_title_17)
        dta h(level_title_18),h(level_title_19),h(level_title_20)
level_title_00 dta c'ROOM',0
level_title_01 dta c'DOOR AND KEY',0
level_title_02 dta c'RESET',0
level_title_03 dta c'NOT ALLOWED',0
level_title_04 dta c'IMMUNE',0
level_title_05 dta c'ENTANGLEMENT',0
level_title_06 dta c'LUGGAGE',0
level_title_07 dta c'ONE KEY',0
level_title_08 dta c'DOORLEMMA',0
level_title_09 dta c'TWO KEYS',0
level_title_10 dta c'DEADLY',0
level_title_11 dta c'SWAP',0
level_title_12 dta c'ACCESS',0
level_title_13 dta c'WARP',0
level_title_14 dta c'NO ESCAPE',0
level_title_15 dta c'BLOCKADE',0
level_title_16 dta c'WHERE IS THE FLAG?',0
level_title_17 dta c'OVER THERE',0
level_title_18 dta c'SPAWNPOINT',0
level_title_19 dta c'WHERE IS THE TARGET?',0
level_title_20 dta c'THANKS FOR PLAYING',0

screen_row_lo
        :24 dta l(SCREEN+#*20)
screen_row_hi
        :24 dta h(SCREEN+#*20)

title_choice dta 0
description_page dta 0
description_row dta 0
level_no dta 0
player_x dta 0
player_y dta 0
player_type dta 0
reset1_x dta $ff
reset1_y dta $ff
reset2_x dta $ff
reset2_y dta $ff
moves dta 0
pushes dta 0
direction dta 0
next_x dta 0
next_y dta 0
scan_x dta 0
scan_y dta 0
scan_entity dta 0
shift_x dta 0
shift_y dta 0
chain_len dta 0
chain_index dta 0
chain_x :13 dta 0
chain_y :13 dta 0
chain_entity :13 dta 0
input_delay dta 0
move_sound_timer dta 0
console_latch dta 0
undo_valid dta 0
undo_reset1_x dta 0
undo_reset1_y dta 0
undo_reset2_x dta 0
undo_reset2_y dta 0
undo_moves dta 0
undo_pushes dta 0
load_x dta 0
load_y dta 0
level_char dta 0
load_entity dta 0
load_spawn dta 0
load_floor dta 0
grid_index dta a(0)
calc_x dta 0
find_x dta 0
find_y dta 0
find_type dta 0
find_start_x dta 0
find_end_x dta 0
found_x dta 0
found_y dta 0
transfer_type dta 0
dead_player_type dta 0
reset_family dta 0
has_target dta 0
open_target dta 0
floor_temp dta 0
room_start dta 0
drawn_room_start dta 0
visible_index dta 0
board_pos_x dta 0
board_pos_y dta 0
wall_edges dta 0
math_temp dta 0
print_col dta 0
text_color dta 0

MusicVbi
        cld
        jsr mus_frame
        jsr GameVbi
        jmp XITVBV

        icl '../../../makeatarimusic/player/player.asm'

        .if * > GAME_SCREEN1
        .error "the program runs into the picture"
        .endif

; Music (../music/romek.py) in the free memory between the pictures and tables.
        icl '../music/romek.asm'

; Original Romek title artwork, packed four pixels per byte for ANTIC mode D.
        org TITLE_BITMAP
        ins 'assets/romek-title.2bpp'

; Description pages live in the unused tail of the title bitmap bank. Keeping
; this large block out of the main code segment prevents it from crossing into
; GAME_SCREEN1 at $4000.
        org DESCRIPTION_TEXT
description_page_1
        dta c'PAN ROMEK WROCIL Z',0
        dta c'DELEGACJI WCZESNIEJ,',0
        dta c'NIZ KTOKOLWIEK SIE',0
        dta c'SPODZIEWAL.',0
        dta c'GDY OTWORZYL DRZWI,',0
        dta c'ZAMARL - WIDOK',0
        dta c'PRZYPOMINAL SCENE Z',0
        dta c'TANIEGO FILMU',0
        dta c'EROTYCZNEGO.',0
        dta c'UBRANIA POROZRZUCANE',0
        dta c'PO KATACH, ZONA W',0
        dta c'LOZKU Z ROSLYM',0
        dta c'CZARNOSKORYM',0
        dta c'MIESNIAKIEM, A NA',0
        dta c'ZIEMI...',0
        dta $ff

description_page_2
        dta c'JEGO UKOCHANE ATARI',0
        dta c'LEZALO PORZUCONE NA',0
        dta c'PODLODZE W RESZTKACH',0
        dta c'JEDZENIA. JOYSTICKI',0
        dta c'POLAMANE, STAN',0
        dta c'SPRZETU - NIEZNANY.',0
        dta c'- CO TU SIE, DO',0
        dta c'DIABLA, WYRABIA?!',0
        dta c'- WYRYCZAL WSCIEKLY',0
        dta c'ROMEK.',0
        dta c'JEDNAK WRZASK NIE',0
        dta c'ZROBIL NA PARZE',0
        dta c'WIEKSZEGO WRAZENIA.',0
        dta $ff

description_page_3
        dta c'SPOCONY NIEZNAJOMY',0
        dta c'WCIAZ MOCNO',0
        dta c'PONIEWIERAL JEGO',0
        dta c'ZONE, CZEMU',0
        dta c'TOWARZYSZYL ODGLOS',0
        dta c'MIAROWEGO, GLOSNEGO',0
        dta c'KLASKANIA.',0
        dta c'- DOSYC TEGO! -',0
        dta c'WRZASNAL ROMEK. -',0
        dta c'IDE DO LAZIENKI. I',0
        dta c'BIADA WAM, JESLI PO',0
        dta c'MOIM POWROCIE',0
        dta c'ZOSTANIE TU TEN',0
        dta c'BURDEL!',0
        dta $ff

description_page_4
        dta c'GDY PO PARU MINUTACH',0
        dta c'ROMEK OSTROZNIE',0
        dta c'UCHYLIL DRZWI, POKOJ',0
        dta c'LSNIL CZYSTOSCIA.',0
        dta c'LOZKO BYLO',0
        dta c'NIENAGANNIE ZASLANE,',0
        dta c'ATARI SPOCZYWALO',0
        dta c'BEZPIECZNIE NA',0
        dta c'BLACIE, A Z KUCHNI',0
        dta c'WYLONILA SIE ZONA Z',0
        dta c'TACA PELNA',0
        dta c'PARUJACYCH',0
        dta c'PYSZNOSCI,',0
        dta c'POSYLAJAC MU',0
        dta c'NIEWINNY USMIECH.',0
        dta $ff

description_page_5
        dta c'ROMEK BYL TAK',0
        dta c'ZACHWYCONY SWOIM',0
        dta c'GENIALNYM SPOSOBEM',0
        dta c'NA GASZENIE',0
        dta c'KRYZYSOW',0
        dta c'MALZENSKICH, ZE',0
        dta c'NATYCHMIAST',0
        dta c'ZAPROGRAMOWAL O TYM',0
        dta c'GRE NA SWOJ UKOCHANY',0
        dta c'KOMPUTER.',0
        dta c'OTO I ONA, DROGI',0
        dta c'GRACZU!',0
        dta $ff

; Level data occupies its own high-memory XEX segment.
        icl 'gfxdata.inc'

; ---------------------------------------------------------------------------
; Display lists
; ---------------------------------------------------------------------------

        org DLIST_TEXT
        dta $70,$70,$70
        dta $46,a(SCREEN)
        :23 dta $06
        dta $41,a(DLIST_TEXT)

        org DLIST_GAME
        dta $70,$70,$70
        dta $4f,a(GAME_SCREEN1)
        :63 dta $0f
        dta $4f,a(GAME_SCREEN2)
        :63 dta $0f
        dta $4f,a(GAME_SCREEN3)
        :63 dta $0f
        dta $41,a(DLIST_GAME)

        org DLIST_TITLE
        dta $70,$70,$70
        dta $4d,a(TITLE_BITMAP)
        :63 dta $0d
        dta $46,a(SCREEN)
        :7 dta $06
        dta $41,a(DLIST_TITLE)

; DOS RUN address
        org $02e0
        dta a(Start)

        opt h-
