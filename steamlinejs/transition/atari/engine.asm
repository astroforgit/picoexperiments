; ---------------------------------------------------------------------------
; Picture of the game.  ANTIC mode 4 with a character set for each of the 13 rows of the board, so that every
; field has six characters of its own: a bitmap of 156x208 with 12x16 pixels for a field and five colours.
; Characters are numbered downwards, so a field is 48 bytes in one piece: three strips of 16 lines.
; Pixel 0 floor, 1 yellow, 2 green, 3 dark; in characters with bit 7 pixel 3 is blue or orange, one per row.
; Romek is made of four hardware players and moves in the vertical blank; the rules run in the meantime.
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

PM_BASE   = $7800       ; players at $7c00-$7fff
HERO_X0   = 49          ; HPOS of the first column
HERO_Y0   = 15          ; first sprite line of row 0
CHARSETS  = $4000       ; one KB per row; $280-$3ff of the first nine hold the tiles
TILE_HOME = $c000       ; the tiles under the ROM
GAME_MAP  = $8000       ; 26 lines of 40 characters: 39 for the board, one empty
SLIDE     = 6           ; frames for one step
CELL_ANIM = $9154       ; 169 bytes: not 0 = the tile is animated

DrawBoard                       ; new level: everything
        lda #0
        sta hero_show
        jsr WaitFrame
        jsr SetGameDisplay
        jsr PrepareBoard
        lda #0
        sta anim_pos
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
        jsr SetPalette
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
        adc #HERO_Y0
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
        tax
        lda slide_part-1,x
        sta slide_lines         ; 5 or 11
        lda slide_count
        sta slide_index
st_next dec slide_index
        bpl st_thing
        rts
slide_part dta 5,11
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
        lda chain_y,x
        sta slide_y
        ldy chain_entity,x
        lda ent_tile,y
        jsr LoadTile
        lda direction
        cmp #2
        bcc st_vertical
        jsr SlideSide
        jmp st_next
st_vertical
        jsr SlideUpDown
        jmp st_next

; To the side by whole characters
SlideSide
        lda slide_x
        asl
        adc slide_x
        sta strip               ; its first strip
        ldy direction
        cpy #3
        beq ss_right
        sec
        sbc slide_step
        jsr ss_tile
        lda strip               ; the strips behind it become floor
        clc
        adc #3
        sec
        sbc slide_step
        jmp ss_floor
ss_right
        clc
        adc slide_step
        jsr ss_tile
        lda strip
ss_floor
        sta strip
        lda slide_step
        sta strips
ss_f1   ldx strip
        ldy slide_y
        jsr StripPtr
        lda #0
        ldy #15
ss_f2   sta (dp),y
        dey
        bpl ss_f2
        inc strip
        dec strips
        bne ss_f1
        rts
ss_tile pha
        tax
        ldy slide_y
        jsr StripPtr
        ldy #47
ss_t1   lda TileBuf,y
        sta (dp),y
        dey
        bpl ss_t1
        pla
        tax
        lda #3
        sta strips
ss_t2   ldy slide_y
        jsr PlainStrip
        inx
        dec strips
        bne ss_t2
        rts

; Up or down by lines.  The thing in front of all others also clears the rest of the next cell.
SlideUpDown
        ldx slide_y
        lda direction
        bne sd_low
        dex
sd_low  stx upper_row           ; the upper one of the two cells
        lda slide_lines
        ldy direction
        bne sd_down
        lda #16                 ; upwards: from below
        sec
        sbc slide_lines
sd_down sta slide_from          ; first line of the thing in the pair of cells
        lda #0
        sta strips
        sta sd_first
        lda #32
        sta sd_last
        ldx slide_index         ; the next one in the chain has already been drawn
        inx
        cpx slide_count
        beq sd_strip
        lda direction
        beq sd_up_part
        lda #16
        clc
        adc slide_lines
        sta sd_last
        bne sd_strip
sd_up_part
        lda slide_from
        sta sd_first
sd_strip
        ldx #15                 ; strip with empty lines around it
        lda strips
        asl
        asl
        asl
        asl
        ora #15
        tay
sd_copy lda TileBuf,y
        sta SlideBuf+32,x
        dey
        dex
        bpl sd_copy
        lda slide_x
        asl
        adc slide_x
        adc strips
        sta strip
        tax
        ldy upper_row
        jsr PlainStrip
        iny
        jsr PlainStrip
        ldx strip
        ldy upper_row
        jsr StripPtr
        lda #32
        sec
        sbc slide_from
        clc
        adc sd_first
        tax
        ldy sd_first
sd_line cpy #16
        bne sd_same
        lda dp                  ; the lower cell: next character set, 16 lines are counted already
        sec
        sbc #16
        sta dp
        lda dp+1
        sbc #0
        clc
        adc #4
        sta dp+1
sd_same lda SlideBuf,x
        sta (dp),y
        inx
        iny
        cpy sd_last
        bne sd_line
        inc strips
        lda strips
        cmp #3
        bne sd_strip
        rts

StripPtr                        ; X = strip 0-38, Y = row -> dp; keeps X, Y
        txa
        asl
        asl
        asl
        asl
        sta dp
        txa
        lsr
        lsr
        lsr
        lsr
        clc
        adc cell_set,y
        sta dp+1
        rts

PlainStrip                      ; pixel 3 of this strip is dark; keeps X, Y
        sty math_temp
        jsr MapPtr
        txa
        clc
        adc dp
        sta dp
        bcc ps_1
        inc dp+1
ps_1    ldy #0
        lda (dp),y
        and #$7f
        sta (dp),y
        ldy #40
        lda (dp),y
        and #$7f
        sta (dp),y
        ldy math_temp
        rts

MapPtr  lda map_lo,y            ; first character of row Y; keeps X, Y
        sta dp
        lda map_hi,y
        sta dp+1
        rts

; ---- cells ----------------------------------------------------------------
DrawAllCells                    ; column by column, in the direction of the walk
        ldx #0
        jsr RowColours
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
        lda board_pos_x         ; TileBuf to the character set
        asl
        adc board_pos_x
        tax
        jsr StripPtr
        ldy #47
dc_byte lda TileBuf,y
        sta (dp),y
        dey
        bpl dc_byte
        ldy board_pos_y         ; and the six characters to the map
        jsr MapPtr
        txa
        clc
        adc dp
        sta dp
        bcc dc_map
        inc dp+1
dc_map  txa
        asl
        sta c_tile              ; number of the first character
        ldx #0
dc_char lsr c_attr
        lda c_tile
        bcc dc_dark
        ora #$80
dc_dark ldy char_place,x
        sta (dp),y
        inc c_tile
        inx
        cpx #6
        bne dc_char
        rts
char_place dta 0,40,1,41,2,42

; Which fourth colour does each row of the room need?
RowColours
        lda room_start
        sta frow
        lda #>FLOOR_GRID
        sta frow+1
        ldx #0
rc_row  lda #0
        sta row_mix,x
        sta math_temp
        ldy #ROOM_W-1
rc_cell lda (frow),y
        ora math_temp
        sta math_temp
        dey
        bpl rc_cell
        lda tile_blue
        sta row_colour,x
        lda math_temp
        and #F_DEATH
        beq rc_next
        lda tile_orange
        sta row_colour,x
        lda math_temp
        and #F_TARGET
        beq rc_next
        inc row_mix,x           ; both: the colours change from line to line
rc_next lda frow
        clc
        adc #BOARD_W
        sta frow
        bcc rc_same
        inc frow+1
rc_same inx
        cpx #BOARD_H
        bne rc_row
        rts

; The row has targets and deadly tiles: A = 0 keeps the even lines of pixel 3, A = 1 the odd ones
MixLines
        sta math_temp
        ldx board_pos_y
        lda row_mix,x
        beq ml_done
        ldy #47
ml_line tya
        eor math_temp
        and #1
        beq ml_next
        lda TileBuf,y           ; removes the pixels with the value 3
        lsr
        and TileBuf,y
        and #$55
        sta c_tile
        asl
        ora c_tile
        eor #$ff
        and TileBuf,y
        sta TileBuf,y
ml_next dey
        bpl ml_line
ml_done rts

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
        ldx #T_CRATE_GREEN_ON
cc_on   stx c_tile
        lda anim_phase
        lsr
        lsr
        and #1
        clc
        adc c_tile
        jsr LoadTile
        lda #1
        jmp MixLines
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
        lda c_floor
        and #F_DEATH
        beq cc_no_death
        lda #0
        beq cc_mix
cc_no_death
        lda c_floor
        and #F_TARGET
        beq cc_thing
        lda #1
cc_mix  jsr MixLines
cc_thing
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
        tax
        lda tile_attr,x
        sta c_attr
        txa
        jsr TilePtr
        ldy #47
lt_byte lda (ts),y
        sta TileBuf,y
        dey
        bpl lt_byte
        rts

TilePtr tax                     ; eight tiles at the end of each character set
        lsr
        lsr
        lsr
        asl
        asl
        adc #>[CHARSETS+$280]
        sta ts+1
        txa
        and #7
        tax
        lda tile_offset,x
        sta ts
        cpx #3                  ; $280+3*48 is in the next page
        bcc tp_done
        inc ts+1
tp_done rts
tile_offset dta $80,$b0,$e0,$10,$40,$70,$a0,$d0

; A thing on the floor: each of the six characters comes from the thing, if it has pixels there
OverlayTile
        tax
        lda tile_attr,x
        sta thing_attr
        txa
        jsr TilePtr
        lda #1
        sta char_bit
        ldy #0
ot_char sty math_temp
        ldx #8
        lda #0
ot_any  ora (ts),y
        iny
        dex
        bne ot_any
        tax
        beq ot_next
        ldy math_temp
        ldx #8
ot_byte lda (ts),y
        sta TileBuf,y
        iny
        dex
        bne ot_byte
        lda c_attr              ; its colour, too
        eor thing_attr
        and char_bit
        eor c_attr
        sta c_attr
ot_next asl char_bit
        cpy #48
        bne ot_char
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
; Players 0-3.  Brown Romek: outline, skin, jacket, jeans.  Green Romek: outline, light green, white, dark green.
SetPalette
        ldx #3
        lda tile_mode
        beq sp_copy
        ldx #7
sp_copy ldy #3
sp_next lda palette,x
        jsr Hue
        sta PCOLR0,y
        dex
        dey
        bpl sp_next
        rts
palette dta $10,$2a,$16,$86
        dta $10,$ba,$0e,$b4
board_colours dta $ec,$ca,$00,$86,$12           ; yellow, green, dark, blue, floor and border
;                 the DLI sets blue or orange

SetGameDisplay
        ldx #4
gd_next lda board_colours,x
        jsr Hue
        sta COLOR0,x
        dex
        bpl gd_next
        lda #$86
        jsr Hue
        sta tile_blue
        lda #$28
        jsr Hue
        sta tile_orange
        jsr SetPalette
        lda #>PM_BASE
        sta $d407               ; PMBASE
        lda #2
        sta $d01d               ; GRACTL: players
        lda #1                  ; players in front
        sta GPRIOR
        mwa #GameDli VDSLST
        mwa #DLIST_GAME SDLSTL
        lda #$3a                ; not wide: ANTIC has no time for the last character of a wide line
        sta SDMCTL
        rts

; The tiles from under the ROM to the ends of the character sets, and an empty map
PrepareBoard
        jsr RomOff
        lda #0
        sta ts
        lda #>TILE_HOME
        sta ts+1
        lda #>[CHARSETS+$280]
        sta dp+1
        ldx #9
pb_set  lda #$80
        sta dp
        jsr pb_half
        jsr pb_half
        lda dp+1                ; $400 -> $680
        clc
        adc #2
        sta dp+1
        dex
        bne pb_set
        jsr RomOn
        mwa #GAME_MAP dp
        ldx #6
        lda #79                 ; character 79 is empty, the board covers all but the last column
        ldy #0
pb_map  sta (dp),y
        iny
        bne pb_map
        inc dp+1
        dex
        bne pb_map
        lda #<[CHARSETS+79*8]   ; the empty character
        sta dp
        lda #>[CHARSETS+79*8]
        sta dp+1
        ldx #BOARD_H
pb_none ldy #7
        lda #0
pb_line sta (dp),y
        dey
        bpl pb_line
        lda dp+1
        clc
        adc #4
        sta dp+1
        dex
        bne pb_none
        rts
pb_half ldy #0
pb_byte lda (ts),y
        sta (dp),y
        iny
        cpy #192
        bne pb_byte
        lda ts
        clc
        adc #192
        sta ts
        bcc pb_1
        inc ts+1
pb_1    lda dp
        clc
        adc #192
        sta dp
        bcc pb_2
        inc dp+1
pb_2    rts

; At the last line before each row
GameDli pha                     ; 13 cycles are left before WSYNC, so the values were prepared one row before
        lda next_set
        sta WSYNC               ; the last line of the row before is complete
        sta $d409               ; CHBASE
        lda next_colour
        sta $d019
        txa
        pha
        inc dli_row
        ldx dli_row
        jsr NextRow
        dex
        lda row_mix,x
        beq gd_done
        txa                     ; every other line has blue: wait for the third line of this row
        asl
        asl
        asl
        adc #11
        ldx #3
        jsr gd_lines
        lda mix_line            ; the ninth line has no time for the processor: start again behind it
        adc #3                  ; carry is set
        ldx #2
        jsr gd_lines
gd_done pla
        tax
        pla
        rti
gd_lines
        sta mix_line
gd_wait cmp VCOUNT
        bne gd_wait
gd_line lda tile_blue
        sta WSYNC
        sta $d019
        lda tile_orange
        sta WSYNC
        sta $d019
        dex
        bne gd_line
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
NextRow lda cell_set,x          ; for the next GameDli
        sta next_set
        lda row_colour,x
        sta next_colour
        rts

GameVbi
        inc tick
        ldx #0
        stx dli_row
        jsr NextRow
        lda vbi_busy            ; the last one is still at work: not inside itself
        bne gv_done
        inc vbi_busy
        jsr gv_work
        dec vbi_busy
        rts
gv_work lda move_sound_timer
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
        lda hp                  ; the lines where he stood
        sec
        sbc #3
        tax
        ldy #26
        lda #0
gv_wipe sta PM_BASE+$400,x
        sta PM_BASE+$500,x
        sta PM_BASE+$600,x
        sta PM_BASE+$700,x
        inx
        dey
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
slide_dy  dta 3,2,3,3,2,3
walk_base dta H_UP,H_DOWN,H_SIDE_LEFT,H_SIDE
push_base dta H_PUSH_UP,H_PUSH_DOWN,H_PUSH_SIDE_LEFT,H_PUSH_SIDE

; entities 0-24 -> tile, number of frames minus one.  Purple things are in no level.
ent_tile dta $ff,$ff,$ff,$ff,T_LOCK_YELLOW,T_LOCK_YELLOW,T_LOCK_GREEN,$ff,$ff,$ff,$ff,$ff
        dta T_CRATE_YELLOW,T_CRATE_YELLOW,T_CRATE_GREEN,T_CRATE_YELLOW,T_CRATE_YELLOW
        dta T_KEY_YELLOW,T_KEY_YELLOW,T_KEY_GREEN,T_KEY_YELLOW,T_KEY_YELLOW,T_BODY,T_BODY,T_BODY_GREEN
ent_frames dta 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,3,3,3,3,3,1,1,1
cell_line  :13 dta 16*#
cell_index :13 dta 13*#
cell_set   :13 dta >[CHARSETS+$400*#]
        dta >[CHARSETS+$400*12]
map_lo     :13 dta l(GAME_MAP+80*#)
map_hi     :13 dta h(GAME_MAP+80*#)

        icl 'gfx.inc'
        icl 'screens.inc'

TileBuf    :48 dta 0
SlideBuf   :64 dta 0       ; only 32-47 are ever used, the rest is empty
row_colour :14 dta 0
row_mix    :14 dta 0
dli_row    dta 0
next_set   dta 0
next_colour dta 0
vbi_busy   dta 0
mix_line   dta 0
tile_blue  dta 0
tile_orange dta 0
c_attr     dta 0
thing_attr dta 0
char_bit   dta 0
strip      dta 0
strips     dta 0
upper_row  dta 0
slide_from dta 0
sd_first   dta 0
sd_last    dta 0
c_x        dta 0
c_ent      dta 0
c_floor    dta 0
c_anim     dta 0
c_tile     dta 0
anim_phase dta 0
anim_pos   dta 0
anim_left  dta 0
anim_scan  dta 0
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
