; ------------------------------------------------------------------
; Double Dragon for the stock Atari XL/XE: memory map.
;
; $0000-$09FF NES RAM            $0A00-$0FFF our variables
; $1000-$17FF vectors, code      $1800-$1FFF nametable shadows
; $2000-$2FFF two screens' display lists, 25th rows, players
; $3000-$386E block of NES bank 7 moved out of the I/O area
; $3870-$3FFF code, character set, colour tables
; $4000-$7FFF two screens of 24 rows (40 bytes a line, 12 rows per 4K)
; $8000-$9FFF NES bank 6, low half
; $A000-$BFFF cartridge window   $C000-$FFFF NES bank 7, code
; ------------------------------------------------------------------
HPOSP0  = $D000
SIZEP0  = $D008
SIZEM   = $D00C
GRAFP0  = $D00D
GRAFM   = $D011
TRIG0   = $D010
TRIG1   = $D011
COLPM0  = $D012
COLPF0  = $D016
COLPF3  = $D019
COLBK   = $D01A
PRIOR   = $D01B
GRACTL  = $D01D
CONSOL  = $D01F
AUDF1   = $D200
AUDC1   = $D201
AUDCTL  = $D208
POT0    = $D200
KBCODE  = $D209
POTGO   = $D20B
IRQEN   = $D20E
IRQST   = $D20E
SKCTL   = $D20F
SKSTAT  = $D20F
PORTA   = $D300
PORTB   = $D301
DMACTL  = $D400
DLISTL  = $D402
DLISTH  = $D403
HSCROL  = $D404
PMBASE  = $D407
CHBASE  = $D409
WSYNC   = $D40A
NMIEN   = $D40E
NMIST   = $D40F
CART    = $D500                 ; any access to $D500+n selects bank n

        icl '../../atari-full/gen/vectors.asm'
        icl '../gen/banks.asm'
PPU_CONTROL_STATE = $FF
PPU_MASK_STATE    = $FE
ACTIVE_NES_BANK   = $0104
BANK_SWITCH_CTRL_REGS = $0108
PALETTE_ENTRY_CNT = $08A6
PALETTE_OFFSET    = $08A7
NES_NMI   = $FF16
NES_RESET = $FF3D
TITLE_BANK = 27

MUS_ZP  = $F2                   ; the game never uses $F2-$F4

; ---- the renderer's zero page; the game's values are kept meanwhile
ZSAVE   = 40
lp      = $00                   ; 8 pointers: the lines of a tile row
src     = $10                   ; 8 bytes of a sprite tile
ntp     = $18
sp1     = $1A                   ; sprite: screen lines 0-5, 6-7
sp2     = $1C
pmp     = $1E
t0      = $20                   ; 4 dirty bytes of a row
bits    = $24
colm    = $25
kb      = $26
zt      = $27

; ---- variables
        org $0A48
pw_val  .ds 1
pw_a    .ds 1
pw_x    .ds 1
pw_y    .ds 1
pw_t    .ds 1
pw_phys .ds 1
pw_mask .ds 1
pw_row  .ds 1
pw_col  .ds 1
ppu_inc .ds 1
inc_bit .ds 1
mirror  .ds 1
any_dirty .ds 1                 ; bit per screen: tiles to draw
pal_dirty .ds 1
band_dirty .ds 1
nmi_on  .ds 1
nes_buttons .ds 1
nes_buttons2 .ds 1
obj_bank .ds 1
bg_bank .ds 1
chars_bank .ds 1                ; whose character set is in RAM
lat_x   .ds 1
lat_y   .ds 1
lat_ctrl .ds 1
hud_nt  .ds 1
hud_age .ds 1
hwb     .ds 1                   ; cartridge bank of the main program
fx      .ds 1
nt_page4 .ds 4                  ; PPU nametable 0-3 -> shadow page
nt_phys4 .ds 4                  ;               -> 0/1
draw_ok .ds 1                   ; 1: this tick's sprites will be drawn
built   .ds 1                   ; the sprite table is new
olow    .ds 1                   ; lowest sprite index in use at the last build
since   .ds 1                   ; ticks since the last picture
owed    .ds 1                   ; ticks the television is ahead of the game
tick_ph .ds 1
col_set .ds 1                   ; 0 or 64: half of nes_colour for PAL, NTSC
ntsc    .ds 1
wv_x    .ds 1
wv_y    .ds 1
dl_acc  .ds 1
vframe  .ds 2
pending .ds 1                   ; a finished picture waits for the blank
back    .ds 1                   ; screen being drawn: 0/1
stale   .ds 1                   ; no picture since the screen was off
dlik    .ds 1
hpos    .ds 8                   ; per screen: 4 players
hscr    .ds 2
ol_n    .ds 1                   ; objects of this build
ol_id   .ds 8
ob_w1   .ds 8                   ; their two windows (NES x); ob_f2: second in use
ob_w2   .ds 8
ob_h1   .ds 8                   ; (their high bytes)
ob_h2   .ds 8
ob_f2   .ds 8
ms_pose .ds 1                   ; the pose to build
shown_p .ds 8                   ; per object: the pose of the last picture,
miss_p  .ds 8                   ; the first one after it, its figure + 1
miss_g  .ds 8                   ; (0: none)
ply     .ds 16                  ; object * 2 + window -> player, $FF none
sfx_p   .ds 2                   ; effect stream, 0 = silent
sfx_prio .ds 1
sfx_own .ds 1                   ; channels of the effect
sfx_rep .ds 1
mus_cmd .ds 1                   ; music command to start, $FF none
mus_bk  .ds 1                   ; bank of the song
paused  .ds 1
music_off .ds 1
music_due .ds 1
ri_b    .ds 1
ri_b2   .ds 1
pot_val .ds 4
pot_rest .ds 4
src_armed .ds 1
ti_fire .ds 1
ti_ud   .ds 1
ti_pulse_f .ds 1
ti_pulse_s .ds 1
kb_head .ds 1
kb_tail .ds 1
kb_ring .ds 8
kdir    .ds 1
kpulse  .ds 1
kpulse_t .ds 1
drawn   .ds 1                   ; pictures drawn (for tests)
slips   .ds 1                   ; ticks lost
; the picture being drawn
r_mode  .ds 1                   ; 0 game with the status lines, 1 full screen
r_rows  .ds 1                   ; rows on the screen: 24/25
r_top   .ds 1                   ; top tile row 0-59
r_fy    .ds 1                   ; lines of it above the picture
r_fx    .ds 1                   ; NES pixels left of column 0
r_x     .ds 1                   ; position of screen column 0 in the ring
r_wc    .ds 1                   ; world column of screen column 0
t_top   .ds 1                   ; the row tables were made for this
t_x     .ds 1
t_rows  .ds 1
t_back  .ds 1
t_24    .ds 1
dr_end  .ds 1
r_mask  .ds 1                   ; 31, or 63 for two nametables side by side
col_dirty .ds 1                ; bit per screen: colour tables
r_redo  .ds 1                   ; the display list must be made anew
b_mode  .ds 2
b_top   .ds 2
b_fy    .ds 2
b_x     .ds 2
b_ok    .ds 2
dl_dirty .ds 1                  ; bit per screen: the bands have other palettes
colk    .ds 1                   ; for bg.asm
band_p  .ds 1                   ; palette of the band, in and out
row_i   .ds 1
bandn   .ds 1
spr_yk  .ds 1                   ; for spr.asm
spr_max .ds 1
spr_pk  .ds 1
spr_end .ds 1
spr_i   .ds 1
spr_bk  .ds 1                   ; first of the four banks of the sheet
spr_txt .ds 1
spr_ob  .ds 1                   ; object * 32, for meta.asm
spr_b1  .ds 1
spr_b2  .ds 1
spr_cm  .ds 1
spr_cb  .ds 1
spr_q   .ds 1
pmlo    .ds 8                   ; per screen and player: lines in use
pmhi    .ds 8
pmhead  .ds 4                   ; page of the player in the screen being drawn
clothes .ds 4                   ; colour 2 of the four sprite palettes
band_new .ds 33                 ; bands whose attributes have changed [like BPAL]
votes   .ds 12                  ; for the colours of a band
HUDTXT3 .ds 32                  ; the third status line, in mode B's arena
rend_zp .ds ZSAVE
        .print 'variables end ', *
        ert * > $0C00

DIRTY0  = $0C00                 ; [phys*128 + row*4 + col/8] for screen 0
DIRTY1  = $0D00
SPOBJ   = $0E00                 ; object of a sprite (every 4th byte)
ROWD0   = $0F00                 ; [phys*32 + row]
ROWD1   = $0F40
PALSH   = $0F80                 ; the NES palette
BPAL    = $0FA0                 ; palettes of every second row [phys*16 + row/2]: 2 bits for
                                ; light, middle and dark
HUDTXT  = $0FC0                 ; two lines of 32 characters
NT_A    = $1800
NT_B    = $1C00
DL0     = $2000                 ; screen 1: +$800
ROW24   = $2140
PM0     = $2000
RELOC   = $3000
RELOC_END = $386F
CHARS   = $3C00
CPM     = $3E00                 ; colours after interrupt n: player*64 + screen*32 + n
CPF     = $3F00                 ; PF0-2 likewise
MUSRAM  = $3FC0
; free 4-byte groups next to SPOBJ: tables of the picture being drawn
ROWLO   = $0E01                 ; row i: address of column 0 [i*4]
ROWHI   = $0E02
ROWBAND = $0E03                 ; the interrupt that colours it
ROWD    = $0E81                 ; DIRTY index of the row [i*4]
ROWR    = $0E82                 ; ROWD index
ROWT    = $0E83                 ; 0 picture, 1 text
SLOTROW = $2124                 ; tile row kept in each of the 25 slots; screen 1: +$800
