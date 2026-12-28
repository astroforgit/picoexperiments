; ---------------------------------------------------------------------------
; Picture of the game: tiles in GTIA mode 10, Romek as four hardware players.
; The player sprite moves in the vertical blank; the rules run in the meantime.
; ---------------------------------------------------------------------------

; zero page
dp   = $8c              ; bitmap line
ts   = $8e              ; tile data
erow = $90
frow = $92
hd   = $94              ; vertical blank: sprite frame
hs   = $96              ;   one plane of it
hp   = $98              ;   player memory
hq   = $9a

PM_BASE   = $5800       ; players at $5c00-$5fff
HERO_X0   = 50          ; HPOS of the first column
HERO_Y0   = 30          ; first sprite line of row 0
SLIDE     = 6           ; frames for one step
CELL_ANIM = $9154       ; 169 bytes: not 0 = the tile is animated

DrawBoard                       ; new level: everything
        lda #0
        sta hero_show
        jsr WaitFrame
        jsr SetGameDisplay
        jsr ClearGameBitmap
        lda #$ff
        sta drawn_room_start
SyncView                        ; show the present state of the grids
        jsr FindPlayer
        ldx #0
        lda player_type
        beq sv_dead
        cmp #E_GPLAYER
        bne sv_mode
        inx
sv_mode cpx tile_mode
        beq sv_same_mode
        stx tile_mode           ; green and brown Romek need other colour registers
        lda #0
        sta SDMCTL
        sta hero_show
        jsr WaitFrame
        jsr RemapTiles
        jsr SetPalette
        lda #$ff
        sta drawn_room_start
sv_same_mode
        lda #0
        ldx player_x
        cpx #ROOM_W
        bcc sv_room
        lda #ROOM_W
sv_room cmp drawn_room_start
        beq sv_changes
        sta drawn_room_start
        sta room_start
        lda #0
        sta hero_show
        jsr DrawAllCells
        jmp sv_place
sv_dead lda #0
        sta hero_show
        jsr DrawChanges
        jmp sv_end
sv_changes
        jsr DrawChanges
sv_place
        jsr PlaceHero
        lda hero_hide
        beq sv_end
sv_rise jsr WaitFrame           ; he wakes up: colour rises from the shoes
        dec hero_hide
        bne sv_rise
sv_end  lda #$3a
        sta SDMCTL
        rts

PlaceHero
        inc hero_lock
        lda player_x
        sec
        sbc drawn_room_start
        sta math_temp
        asl
        adc math_temp
        asl
        asl
        adc #HERO_X0
        sta hero_x
        ldx player_y
        lda cell_line,x
        clc
        adc #HERO_Y0-BOARD_Y
        cmp hero_line
        beq ph_line
        sta hero_line
        sta hero_clear
ph_line lda direction
        sta hero_dir
        lda tile_mode
        sta hero_type
        lda #1
        sta hero_show
        dec hero_lock
        rts

; ---- one step -------------------------------------------------------------
StartSlide
        inc hero_lock
        lda direction
        sta hero_dir
        lda chain_len
        sta hero_push
        lda #0
        sta idle_lo
        sta idle_hi
        sta hero_bump
        inc hero_steps
        lda #SLIDE
        sta slide_left
        lda #4
        sta hero_walk
        dec hero_lock
        lda #1
        jmp SlideTiles

FinishSlide
        lda slide_count
        beq fs_wait
fs_half lda slide_left
        cmp #SLIDE/2+1
        bcc fs_second
        jsr WaitFrame
        jmp fs_half
fs_second
        lda #2
        jsr SlideTiles
fs_wait lda slide_left
        beq fs_there
        jsr WaitFrame
        lda slide_count
        bne fs_wait
        jsr AnimateCells
        jmp fs_wait
fs_there
        jsr FindPlayer
        lda player_type
        beq fs_gone
        lda player_x
        cmp next_x
        bne fs_gone
        lda player_y
        cmp next_y
        bne fs_gone
        ldx #0
        lda player_type
        cmp #E_GPLAYER
        bne fs_type
        inx
fs_type cpx hero_type
        bne fs_gone
        jmp SyncView
fs_gone jsr WaitFrame           ; dead or sent back: he crumbles from the head down
        inc hero_hide
        lda hero_hide
        cmp #20
        bne fs_gone
        jsr SyncView
        lda #0
        sta hero_hide
        rts

; Pushed things on their way, A = 1 or 2 thirds of a cell.
SlideTiles
        sta slide_step
        asl
        asl
        adc slide_step
        sta slide_lines         ; 5 or 10
        lda slide_count
        sta slide_index
st_next dec slide_index
        bpl st_thing
        rts
st_thing
        ldx slide_index
        lda chain_x,x
        sec
        sbc drawn_room_start
        cmp #ROOM_W
        bcs st_next
        sta slide_x
        ldy direction
        clc
        adc dx_table,y
        cmp #ROOM_W             ; the next cell lies in the other room
        bcs st_next
        ldy chain_y,x
        lda cell_line,y
        sta slide_y
        ldy chain_entity,x
        lda ent_tile,y
        jsr LoadTile
        ldx slide_x
        lda cell_byte,x
        sta slide_x
        lda direction
        cmp #2
        bcs st_side
        lsr                     ; 0 up, 1 down
        lda slide_lines
        bcs st_down
        eor #$ff
        adc #1
st_down clc
        adc slide_y
        ldx slide_x
        jsr BlitTile
        lda #3
        sta fill_w
        lda slide_lines
        sta fill_h
        ldx slide_x
        lda direction
        bne st_top
        lda #14                 ; upwards: the lowest lines become free
        sec
        sbc slide_lines
        clc
        adc slide_y
        jsr FillRect
        jmp st_next
st_top  lda slide_y
        jsr FillRect
        jmp st_next
st_side lsr                     ; 2 left, 3 right
        lda slide_step
        sta fill_w
        bcs st_right
        eor #$ff
        adc #1
st_right
        clc
        adc slide_x
        tax
        lda slide_y
        jsr BlitTile
        lda #14
        sta fill_h
        lda slide_x
        ldx direction
        cpx #3
        beq st_strip
        clc
        adc #3
        sec
        sbc slide_step
st_strip
        tax
        lda slide_y
        jsr FillRect
        jmp st_next

; ---- cells ----------------------------------------------------------------
DrawAllCells                    ; column by column, in the direction of the walk
        ldx #0
        lda room_start
        bne da_first
        ldx #ROOM_W-1
da_first
        stx board_pos_x
da_col  lda #0
        sta board_pos_y
da_cell jsr DrawCell
        inc board_pos_y
        lda board_pos_y
        cmp #BOARD_H
        bne da_cell
        lda room_start
        beq da_left
        inc board_pos_x
        lda board_pos_x
        cmp #ROOM_W
        bne da_col
        rts
da_left dec board_pos_x
        bpl da_col
        rts

; Compare the grids with what is on the screen and draw the difference.
DrawChanges
        lda drawn_room_start
        sta room_start
        clc
        adc #<ENTITY_GRID
        sta erow
        lda #>ENTITY_GRID
        sta erow+1
        lda drawn_room_start
        sta frow
        lda #>FLOOR_GRID
        sta frow+1
        ldx #168
        lda #0
dh_zero sta VISIBLE_DIRTY,x
        dex
        cpx #$ff
        bne dh_zero
        inx
dh_row  ldy #0
dh_cell lda (erow),y
        cmp #E_PLAYER1
        bcc dh_ent
        cmp #E_PPLAYER2+1
        bcs dh_ent
        lda #0
dh_ent  cmp VISIBLE_ENTITY,x
        beq dh_floor
        cmp #E_GLOCK+1          ; walls and doors join their neighbours
        bcs dh_old
        cmp #E_WALL1
        bcs dh_join
dh_old  lda VISIBLE_ENTITY,x
        cmp #E_GLOCK+1
        bcs dh_mark
        cmp #E_WALL1
        bcc dh_mark
dh_join lda #1
        cpx #13
        bcc dh_j1
        sta VISIBLE_DIRTY-13,x
dh_j1   sta VISIBLE_DIRTY+13,x
        sta VISIBLE_DIRTY+1,x
        cpx #0
        beq dh_mark
        sta VISIBLE_DIRTY-1,x
        jmp dh_mark
dh_floor
        lda (frow),y
        cmp VISIBLE_FLOOR,x
        beq dh_next
dh_mark lda #1
        sta VISIBLE_DIRTY,x
dh_next inx
        iny
        cpy #ROOM_W
        bne dh_cell
        lda erow
        clc
        adc #BOARD_W
        sta erow
        bcc dh_c1
        inc erow+1
dh_c1   lda frow
        clc
        adc #BOARD_W
        sta frow
        bcc dh_c2
        inc frow+1
dh_c2   cpx #169
        bne dh_row

        lda #0
        sta board_pos_y
        sta visible_index
dd_row  lda #0
        sta board_pos_x
dd_cell ldx visible_index
        lda VISIBLE_DIRTY,x
        beq dd_next
        jsr DrawCell
dd_next inc visible_index
        inc board_pos_x
        lda board_pos_x
        cmp #ROOM_W
        bne dd_cell
        inc board_pos_y
        lda board_pos_y
        cmp #BOARD_H
        bne dd_row
        rts

DrawCell
        jsr ComposeCell
        ldy board_pos_y
        lda cell_index,y
        clc
        adc board_pos_x
        tax
        lda c_ent
        sta VISIBLE_ENTITY,x
        lda c_floor
        sta VISIBLE_FLOOR,x
        lda c_anim
        sta CELL_ANIM,x
        ldx board_pos_x
        lda cell_byte,x
        tax
        lda cell_line,y         ; goes on into BlitTile

; TileBuf to the screen: A = line, X = byte
BlitTile
        stx blit_x
        jsr SetLine
        ldx #0
bt_row  ldy #0
        lda TileBuf,x
        sta (dp),y
        iny
        inx
        lda TileBuf,x
        sta (dp),y
        iny
        inx
        lda TileBuf,x
        sta (dp),y
        inx
        jsr NextLine
        cpx #42
        bne bt_row
        rts

FillRect                        ; the same place rules, fill_w bytes and fill_h lines of floor
        stx blit_x
        jsr SetLine
        ldx fill_h
fr_row  ldy fill_w
        dey
        lda #$88
fr_byte sta (dp),y
        dey
        bpl fr_byte
        jsr NextLine
        dex
        bne fr_row
        rts

NextLine
        inc blit_line
        lda blit_line
        and #63
        beq nl_bank
        lda dp
        clc
        adc #GAME_ROW_BYTES
        sta dp
        bcc nl_done
        inc dp+1
nl_done rts
nl_bank lda blit_line
SetLine                         ; keeps X
        sta blit_line
        and #63
        tay
        lda blit_line
        lsr
        lsr
        and #$30
        ora #$40
        clc
        adc line_hi,y
        sta dp+1
        lda line_lo,y
        clc
        adc blit_x
        sta dp
        bcc sl_done
        inc dp+1
sl_done rts

; Romek is no tile.  Result in TileBuf, c_ent, c_floor, c_anim.
ComposeCell
        lda #0
        sta c_anim
        lda board_pos_x
        clc
        adc room_start
        sta c_x
        tax
        ldy board_pos_y
        jsr GetFloor
        sta c_floor
        ldx c_x
        ldy board_pos_y
        jsr GetEntity
        cmp #E_PLAYER1
        bcc cc_ent
        cmp #E_PPLAYER2+1
        bcs cc_ent
        lda #0
cc_ent  sta c_ent
        cmp #E_WALL1
        bcc cc_open
        cmp #E_GWALL+1
        bcs cc_open
        jmp ComposeWall
cc_open lda c_floor
        and #F_TARGET
        beq cc_death
        inc c_anim
        lda c_ent
        jsr IsCrate
        bcc cc_plate
        ldx #T_CRATE_YELLOW_ON
        cmp #E_GCRATE
        bne cc_on
        inx
cc_on   txa
        jmp LoadTile
cc_plate
        lda anim_phase
        lsr
        lsr
        lda #T_TARGET
        adc #0
        jmp cc_base
cc_death
        lda c_floor
        and #F_DEATH
        beq cc_flag
        lda #T_HAZARD
        bne cc_four
cc_flag lda c_floor
        and #F_FLAG
        beq cc_nflag
        lda #T_FLAG_OPEN
        bne cc_four
cc_nflag
        lda c_floor
        and #F_NFLAG
        beq cc_gate
        inc c_anim
        lda anim_phase
        lsr
        lsr
        lda #T_FLAG_CLOSED
        adc #0
        jmp cc_base
cc_gate lda c_x                 ; the gap between the rooms
        cmp #12
        beq cc_gap
        cmp #13
        bne cc_floor
cc_gap  ldx #12
        ldy board_pos_y
        jsr GetSpawn
        cmp #S_WALL1
        beq cc_floor
        ldx #13
        ldy board_pos_y
        jsr GetSpawn
        cmp #S_WALL2
        beq cc_floor
        lda #T_GATE
cc_four sta c_tile
        inc c_anim
        lda anim_phase
        clc
        adc c_x
        and #3
        clc
        adc c_tile
        jmp cc_base
cc_floor
        lda board_pos_y
        asl
        adc board_pos_y
        adc c_x
        asl
        adc c_x
        and #31                 ; a floor tile with a mark is rare
        cmp #3
        bcc cc_mark
        lda #$ff
cc_mark clc
        adc #1+T_FLOOR
cc_base jsr LoadTile
        ldy c_ent
        lda ent_tile,y
        bmi cc_done
        sta c_tile
        lda ent_frames,y
        beq cc_still
        inc c_anim
        cmp #1
        bne cc_turn
        lda anim_phase          ; two frames change slowly
        lsr
        lsr
        and #1
        bpl cc_still
cc_turn lda anim_phase
        and #3
cc_still
        clc
        adc c_tile
        jmp OverlayTile
cc_done rts

ComposeWall
        lda cell_ptr            ; from GetEntity: the four neighbours
        sec
        sbc #BOARD_W
        sta cell_ptr
        bcs cw_ptr
        dec cell_ptr+1
cw_ptr  lda #0
        sta wall_edges
        lda board_pos_y
        beq cw_up
        ldy #0
        jsr cw_solid
        bcc cw_left
cw_up   lda #1
        sta wall_edges
cw_left lda c_x
        beq cw_l
        ldy #BOARD_W-1
        jsr cw_solid
        bcc cw_right
cw_l    lda wall_edges
        ora #2
        sta wall_edges
cw_right
        lda c_x
        cmp #BOARD_W-1
        beq cw_r
        ldy #BOARD_W+1
        jsr cw_solid
        bcc cw_down
cw_r    lda wall_edges
        ora #4
        sta wall_edges
cw_down lda board_pos_y
        cmp #BOARD_H-1
        beq cw_d
        ldy #BOARD_W*2
        jsr cw_solid
        bcc cw_tile
cw_d    lda wall_edges
        ora #8
        sta wall_edges
cw_tile lda c_ent
        cmp #E_WALL2
        beq cw_two
        lda wall_edges
        cmp #6
        bne cw_one
        lda board_pos_y         ; lamps, only on the back wall
        bne cw_one
        lda board_pos_x
        cmp #3
        beq cw_lamp
        cmp #9
        bne cw_one
cw_lamp inc c_anim
        lda anim_phase
        and #3
        cmp #3
        bne cw_flame
        lda #1
cw_flame
        clc
        adc #T_TORCH
        jmp LoadTile
cw_one  lda wall_edges
        clc
        adc #T_WALL1
        jmp LoadTile
cw_two  lda wall_edges
        clc
        adc #T_WALL2
        jmp LoadTile

cw_solid                        ; carry set: wall or door
        lda (cell_ptr),y
        beq cw_no
        cmp #E_GLOCK+1
        bcs cw_no
        sec
        rts
cw_no   clc
        rts

LoadTile
        jsr TilePtr
        ldy #41
lt_byte lda (ts),y
        sta TileBuf,y
        dey
        bpl lt_byte
        rts

TilePtr tax
        lda tile_lo,x
        sta ts
        lda tile_hi,x
        sta ts+1
        rts

OverlayTile                     ; brown pixels show what lies below
        jsr TilePtr
        ldy #41
ot_byte lda (ts),y
        cmp #$88
        beq ot_next
        sta c_tile
        and #$f0
        cmp #$80
        bne ot_left
        lda TileBuf,y
        and #$f0
ot_left sta math_temp
        lda c_tile
        and #$0f
        cmp #8
        bne ot_right
        lda TileBuf,y
        and #$0f
ot_right
        ora math_temp
        sta TileBuf,y
ot_next dey
        bpl ot_byte
        rts

; A few animated cells in every frame.
AnimateCells
        lda tick
        lsr
        lsr
        lsr
        sta anim_phase
        lda drawn_room_start
        sta room_start
        lda #3
        sta anim_left
        ldy #40
        ldx anim_pos
ac_scan inx
        cpx #169
        bcc ac_look
        ldx #0
ac_look lda CELL_ANIM,x
        bne ac_draw
ac_more dey
        bne ac_scan
        stx anim_pos
        rts
ac_draw stx anim_pos
        sty anim_scan
        txa
        ldy #$ff
        sec
ac_div  iny
        sbc #ROOM_W
        bcs ac_div
        adc #ROOM_W
        sta board_pos_x
        sty board_pos_y
        jsr DrawCell
        ldx anim_pos
        ldy anim_scan
        dec anim_left
        bne ac_more
        rts

; ---- colours --------------------------------------------------------------
; The players use colours 0-3.  Brown Romek: outline, skin, jacket, jeans.  Green Romek: outline,
; light green, white, dark green; orange, white and blue of the tiles move to other numbers.
RemapTiles
        lda #0
        sta remap_tile
rm_tile lda remap_tile
        jsr TilePtr
        ldy #41
rm_byte lda (ts),y
        pha
        jsr rm_nibble
        sta math_temp
        pla
        lsr
        lsr
        lsr
        lsr
        jsr rm_nibble
        asl
        asl
        asl
        asl
        ora math_temp
        sta (ts),y
        dey
        bpl rm_byte
        inc remap_tile
        lda remap_tile
        cmp #TILE_COUNT
        bne rm_tile
        rts
rm_nibble
        and #$0f
        ldx tile_mode
        beq rm_brown
        clc
        adc #9
rm_brown
        tax
        lda remap,x
        rts
;             0 1 2 3 4 5 6 7 8
remap   dta   0,5,6,3,4,1,3,7,8         ; to brown: white 2-6, blue 6-3, orange 5-1, green 1-5
        dta   0,5,2,6,4,1,2,7,8         ; to green: orange 1-5, blue 3-6, green 5-1, white 6-2

SetPalette
        ldx #0
        lda tile_mode
        beq sp_brown
        ldx #9
sp_brown
        lda $d014               ; PAL flag: the hues are different on NTSC machines
        and #$0e
        beq sp_pal
        txa
        clc
        adc #18
        tax
sp_pal
        ldy #0
sp_copy lda palette,x
        sta PCOLR0,y
        inx
        iny
        cpy #9
        bne sp_copy
        rts
palette dta $10,$2a,$16,$86,$08,$ba,$0e,$ec,$12
        dta $10,$ba,$0e,$b4,$08,$28,$86,$ec,$12
        dta $20,$3a,$26,$96,$08,$ca,$0e,$1c,$22      ; NTSC
        dta $20,$ca,$0e,$c4,$08,$38,$96,$1c,$22

SetGameDisplay
        jsr SetPalette
        lda #>PM_BASE
        sta $d407               ; PMBASE
        lda #2
        sta $d01d               ; GRACTL: players
        lda #$81                ; mode 10, players in front
        sta GPRIOR
        mwa #DLIST_GAME SDLSTL
        lda #$3a
        sta SDMCTL
        rts

HideHero                        ; for the text screens
        lda #0
        sta hero_show
        jsr WaitFrame
        lda #0
        sta $d01d
        sta $d00d               ; GRAFP0-3: nothing stays behind
        sta $d00e
        sta $d00f
        sta $d010
        lda #$22
        sta SDMCTL
        rts

; ---- vertical blank -------------------------------------------------------
GameVbi
        inc tick
        lda move_sound_timer
        beq gv_hero
        dec move_sound_timer
        bne gv_hero
        lda #0
        sta AUDC4
        sta mus_sfx
gv_hero lda hero_lock
        bne gv_done
        lda hero_clear
        beq gv_show
        lda #0
        sta hero_clear
        tax
gv_wipe sta PM_BASE+$400,x
        sta PM_BASE+$500,x
        sta PM_BASE+$600,x
        sta PM_BASE+$700,x
        inx
        bne gv_wipe
gv_show lda hero_show
        bne gv_slide
        sta $d000
        sta $d001
        sta $d002
        sta $d003
gv_done rts

gv_slide
        lda slide_left
        beq gv_frame
        dec slide_left
        ldx hero_dir
        lda hero_x
        clc
        adc slide_dx,x
        sta hero_x
        cpx #2
        bcs gv_frame
        ldy slide_left
        lda slide_dy,y
        cpx #1
        beq gv_down
        eor #$ff
        clc
        adc #1
gv_down clc
        adc hero_line
        sta hero_line

gv_frame                        ; which picture?
        lda level_won
        beq gv_bump
        lda tick
        lsr
        lsr
        lsr
        and #3
        clc
        adc #H_WIN
        jmp gv_draw
gv_bump lda hero_bump
        beq gv_walk
        dec hero_bump
        cmp #6
        lda #H_BUMP+1
        bcc gv_draw0
        lda #H_BUMP
gv_draw0
        jmp gv_draw
gv_walk lda hero_walk
        beq gv_idle
        lda slide_left
        bne gv_step
        dec hero_walk           ; no idle picture between two steps
gv_step cmp #SLIDE/2            ; carry: first half
        lda #0
        adc #0
        eor #1
        sta frame_temp
        ldx hero_dir
        lda hero_push
        bne gv_push
        lda hero_steps
        and #1
        asl
        ora frame_temp
        clc
        adc walk_base,x
        jmp gv_draw
gv_push lda push_base,x
        clc
        adc frame_temp
        jmp gv_draw
gv_idle inc idle_lo
        bne gv_i1
        inc idle_hi
gv_i1   lda idle_hi
        and #3
        cmp #1                  ; after five seconds he gets impatient
        bne gv_breathe
        lda idle_lo
        cmp #192
        bcs gv_breathe
        lsr
        lsr
        lsr
        lsr
        lsr
        clc
        adc #H_WAIT
        jmp gv_draw
gv_breathe
        lda idle_lo
        lsr
        lsr
        lsr
        lsr
        and #3
        clc
        adc #H_IDLE

gv_draw tax
        lda hero_data_lo,x
        sta hd
        clc
        adc #4
        sta hs
        lda hero_data_hi,x
        sta hd+1
        adc #0
        sta hs+1
        lda #0
        sta hero_plane
gv_plane
        lda hero_type
        asl
        asl
        ora hero_plane
        tax
        lda hero_player,x
        tax
        ora #>[PM_BASE+$400]
        sta hp+1
        sta hq+1
        lda hero_line
        sta hp
        sec
        sbc #3
        sta hq
        ldy hero_plane
        lda (hd),y
        clc
        adc hero_x
        sta $d000,x
        ldy #0
        tya
        sta (hq),y
        iny
        sta (hq),y
        iny
        sta (hq),y
        ldy #23
        sta (hq),y
        iny
        sta (hq),y
        iny
        sta (hq),y
        ldy #19
gv_byte lda (hs),y
        cpy hero_hide
        bcs gv_see
        lda #0
gv_see  sta (hp),y
        dey
        bpl gv_byte
        lda hs
        clc
        adc #20
        sta hs
        bcc gv_n
        inc hs+1
gv_n    inc hero_plane
        lda hero_plane
        cmp #4
        bne gv_plane
        rts

hero_player dta 0,1,2,3, 0,2,3,1        ; outline, skin, jacket, jeans -> player
slide_dx  dta 0,0,$fe,2
slide_dy  dta 3,2,2,3,2,2
walk_base dta H_UP,H_DOWN,H_SIDE_LEFT,H_SIDE
push_base dta H_PUSH_UP,H_PUSH_DOWN,H_PUSH_SIDE_LEFT,H_PUSH_SIDE

; entities 0-24 -> tile, number of frames minus one.  Purple things are in no level.
ent_tile dta $ff,$ff,$ff,$ff,T_LOCK_YELLOW,T_LOCK_YELLOW,T_LOCK_GREEN,$ff,$ff,$ff,$ff,$ff
        dta T_CRATE_YELLOW,T_CRATE_YELLOW,T_CRATE_GREEN,T_CRATE_YELLOW,T_CRATE_YELLOW
        dta T_KEY_YELLOW,T_KEY_YELLOW,T_KEY_GREEN,T_KEY_YELLOW,T_KEY_YELLOW,T_BODY,T_BODY,T_BODY_GREEN
ent_frames dta 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,3,3,3,3,3,1,1,1
cell_line  :13 dta BOARD_Y+14*#
cell_byte  :13 dta 3*#
cell_index :13 dta 13*#
line_lo    :64 dta l(GAME_ROW_BYTES*#)
line_hi    :64 dta h(GAME_ROW_BYTES*#)

        icl 'gfx.inc'

TileBuf    :42 dta 0
c_x        dta 0
c_ent      dta 0
c_floor    dta 0
c_anim     dta 0
c_tile     dta 0
blit_x     dta 0
blit_line  dta 0
fill_w     dta 0
fill_h     dta 0
anim_phase dta 0
anim_pos   dta 0
anim_left  dta 0
anim_scan  dta 0
remap_tile dta 0
tile_mode  dta 0
slide_step  dta 0
slide_lines dta 0
slide_index dta 0
slide_count dta 0
slide_x    dta 0
slide_y    dta 0
tick       dta 0
hero_lock  dta 0
hero_clear dta 0
hero_show  dta 0
hero_x     dta 0
hero_line  dta 0
hero_type  dta 0
hero_dir   dta 1
hero_push  dta 0
hero_steps dta 0
hero_walk  dta 0
hero_bump  dta 0
hero_hide  dta 0
hero_plane dta 0
frame_temp dta 0
slide_left dta 0
idle_lo    dta 0
idle_hi    dta 0
level_won  dta 0
joy_held   dta 0
