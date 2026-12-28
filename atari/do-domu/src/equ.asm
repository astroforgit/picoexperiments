; Nawalony to do domu! - hardware equates, video memory map and zero page

PORTA   = $d300
TRIG0   = $d010
PALFLAG = $d014
CONSOL  = $d01f
AUDF1   = $d200
AUDC1   = $d201
AUDCTL  = $d208
RANDOM  = $d20a
SKCTL   = $d20f
SDMCTL  = $022f
COLOR4  = $02c8
CH      = $02fc
FRAMES  = $14
SETVBV  = $e45c
XITVBV  = $e462
CARTSEL = $d500             ; + bank; $d580 = cartridge off

MEMW    = $9000             ; MEMAC-A window (4K)
CART    = $a000

; VBXE registers (offsets from VB)
VB_VCTL = $40
VB_XDL0 = $41
VB_XDL1 = $42
VB_XDL2 = $43
VB_CSEL = $44
VB_PSEL = $45
VB_CR   = $46
VB_CG   = $47
VB_CB   = $48
VB_BL0  = $50
VB_BL1  = $51
VB_BL2  = $52
VB_BLIT = $53
VB_MEMC = $5e
VB_BANK = $5f

; video memory (pictures are 320 x 232, one byte per pixel)
V_SCREEN0 = $00000
V_TPAL    = $12200          ; palette of the title, behind its picture
V_SCREEN1 = $13000
V_CLEAN   = $26000          ; ground, border, bar: everything that stands still
V_TEXT    = $39000          ; two lines of text, 320 x 30
                            ; $3c000: figures (tools/assets.py)
V_XDL     = $7f000
V_LIST    = $7f100          ; blitter list (182 blocks at most)
BLKMAX  = 176

BX      = 16                ; the board: cells of 24 x 24
BY      = 16
HUDY    = 208
PANX    = 80                ; panel with a scene
PANY    = 30
MAXOBJ  = 40

        org $80
VB      .ds 2               ; VBXE register page
vp      .ds 2
t0      .ds 1
t1      .ds 1
t2      .ds 1
t3      .ds 1
lp      .ds 2               ; next block of the blitter list
nblk    .ds 1
fp      .ds 2               ; frame record
fid     .ds 2               ; frame number
fx      .ds 2               ; position of the frame: x (signed)
fy      .ds 1               ; y + 24
mirror  .ds 1               ; $ff = left and right exchanged
tg0     .ds 1               ; target picture
tg1     .ds 1
tg2     .ds 1
dl      .ds 2               ; draw: left edge
dtop    .ds 1
dw      .ds 1
dh      .ds 1
sa0     .ds 1
sa1     .ds 1
sa2     .ds 1
rw      .ds 2
rh      .ds 1
back    .ds 1               ; picture being drawn (0, 1)
lastf   .ds 1               ; TV frame of the last flip
tick    .ds 2               ; game steps
tp      .ds 2               ; text pointer

lvp     .ds 2               ; level data
level   .ds 1
speed   .ds 1               ; 1 to 3
district .ds 1              ; loaded district (+1)
moves   .ds 1
nplan   .ds 1
plan    .ds 8
pc_     .ds 1
running .ds 1
home    .ds 1               ; 1 door, 0 car
rcol    .ds 1
rrow    .ds 1
rcell   .ds 1
hx      .ds 2               ; hero: top left corner of his cell on the screen
hy      .ds 1
hrow    .ds 1               ; drawn after the things of this row
hanim   .ds 1               ; animation number
hanimt  .ds 1               ; steps since its start
hmir    .ds 1
hshow   .ds 1
mdir    .ds 1
mt      .ds 1
tcol    .ds 1
trow    .ds 1
tcell   .ds 1
tkind   .ds 1
haskeys .ds 1
react   .ds 1               ; thing that reacts ($ff none)
reactt  .ds 1
hideob  .ds 1               ; thing that is not drawn ($ff none)
goalan  .ds 1               ; animation of the goal ($ff = its idle loop)
goalt   .ds 1
nobj    .ds 1
oi      .ds 1
row     .ds 1
cop     .ds 1               ; policeman: animation (0 none)
copt    .ds 1
copx    .ds 2
copy_   .ds 1
copmir  .ds 1
scene   .ds 1               ; 0 none, 1 home, 2 jail
panel   .ds 1               ; 1 = text panel is shown
menu    .ds 1
introd  .ds 1
hict    .ds 1               ; steps to the next hiccup

jdir    .ds 1
jfire   .ds 1
jopt    .ds 1
jold    .ds 1
fold    .ds 1
cold    .ds 1

muson   .ds 1
mrow    .ds 1               ; music: row of the tracks, line of the song
mline   .ds 1
mwait   .ds 1               ; frames to the next row
mp      .ds 2
mlen    .ds 1
mctl    .ds 1
mpit    .ds 1
sfxp    .ds 2
sfxt    .ds 1
sfxi    .ds 1
        .if * > $100
        .error "zero page full"
        .endif
