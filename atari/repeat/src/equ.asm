; Repeat VBXE - hardware equates, video memory map and zero page

PORTA   = $d300
TRIG0   = $d010
PALFLAG = $d014
CONSOL  = $d01f
AUDF1   = $d200
AUDC1   = $d201
AUDF2   = $d202
AUDC2   = $d203
AUDF3   = $d204
AUDC3   = $d205
AUDF4   = $d206
AUDC4   = $d207
AUDCTL  = $d208
SKCTL   = $d20f
SDMCTL  = $022f
COLOR4  = $02c8
CH      = $02fc
FRAMES  = $14
SETVBV  = $e45c
XITVBV  = $e462
CIOV    = $e456

MEMW    = $9000             ; MEMAC-A window (4K)
STAGE   = $8000             ; XEX upload staging area (load time only)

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

; video memory (pictures are 320 x 224, one byte per pixel)
V_SCREEN   = $00000         ; shown
                            ; $12000: sprites
V_TEMPLATE = $40000         ; the play screen without a level
V_CLEAN    = $52000         ; the current level without moving things
V_TITLE    = $64000
V_PAL      = $7e000
V_XDL      = $7f000
V_LIST     = $7f100         ; blitter list (182 blocks at most)

; board
GX      = 14
GY      = 32
BOXX    = 270               ; box under the arrows
BOXY    = 168
SLOTY   = 199

        org $80
VB      .ds 2               ; VBXE register page
vp      .ds 2               ; pointer into the window
va0     .ds 1               ; video address
va1     .ds 1
va2     .ds 1
vbank   .ds 1
p0      .ds 2
t0      .ds 1
t1      .ds 1
t2      .ds 1
t3      .ds 1
t4      .ds 1
t7      .ds 2
lp      .ds 2               ; next block of the blitter list
px      .ds 2               ; sprite position
py      .ds 1
tgt1    .ds 1               ; target picture: address bits 8-15, 16-18
tgt2    .ds 1
da0     .ds 1
da1     .ds 1
da2     .ds 1
rw      .ds 2               ; rectangle size
rh      .ds 1

lvp     .ds 2               ; level data
level   .ds 1               ; 0..
speed   .ds 1               ; 1, 2, 4 pixels per frame
moves   .ds 1               ; commands of this level
nplan   .ds 1               ; commands chosen
plan    .ds 8
pc_     .ds 1               ; running command
sel     .ds 1               ; 0 Start, 1 Reset program
rcell   .ds 1               ; robot
rcol    .ds 1
rrow    .ds 1
rx      .ds 1
ry      .ds 1
ox      .ds 1               ; robot position on the screen (to remove it)
oy      .ds 1
basex   .ds 1
basey   .ds 1
mdir    .ds 1
mblock  .ds 1
mt      .ds 1
hasdie  .ds 1
diex    .ds 1
diey    .ds 1
eraser  .ds 1               ; 1 = remove the die in the next frame
nsaws   .ds 1
introd  .ds 1               ; welcome text was shown
slotx   .ds 1

jdir    .ds 1               ; new direction 0 up 1 right 2 down 3 left, $ff none
jfire   .ds 1               ; new fire press
jopt    .ds 1               ; new OPTION press
jold    .ds 1
fold    .ds 1
cold    .ds 1

muson   .ds 1
macc    .ds 1
mrate   .ds 1
mpos    .ds 1
menv    .ds 3
mdiv    .ds 1
sfxp    .ds 2
sfxt    .ds 1
sfxi    .ds 1
s0      .ds 1
        .if * > $100
        .error "zero page full"
        .endif
