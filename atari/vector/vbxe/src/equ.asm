; Hardware, memory map and zero page.  MADS ignores case: names must differ in more than that.

PORTA   = $d300
PORTB   = $d301
TRIG0   = $d010
CONSOL  = $d01f
AUDF4   = $d206
AUDC4   = $d207
RANDOM  = $d20a
KBCODE  = $d209
SKSTAT  = $d20f
SDMCTL  = $022f
COLOR4  = $02c8
CH      = $02fc
FRAMES  = $14
SETVBV  = $e45c
XITVBV  = $e462
CIOV    = $e456
ROMFONT = $e000

WINDOW  = $9000                 ; 4 KB of video memory; bank PARBANK (parameters of the engine) except for texts
LOADAT  = $3000                 ; while loading: pieces of the video memory, later overwritten by the program
PARBANK = V_PAR >> 12

VB_VCTL = $40
VB_XDL0 = $41
VB_CSEL = $44
VB_PSEL = $45
VB_CR   = $46
VB_CG   = $47
VB_CB   = $48
VB_BL0  = $50
VB_BLIT = $53
VB_MEMC = $5e
VB_BANK = $5f

; kinds (order of KINDS in tools/gen.py) and styles
K_FAN = 0
K_SPLIT = 6
K_MAZE = 8
K_HOLE = 13
K_CLAW = 14                     ; this and all after it: walls of the waves, closed in the middle
HUB = 84                       ; radius of their middle, 1/256 of the tunnel (tools/balance.cjs: hub)
S_BLADE = 0
S_WALL = 1
S_TOOTH = 2
S_GATE = 4
S_NONE = 5

C_SKY   = 1                     ; tunnel colours: 4 shades of space, 5 depths of lines, 4 of their light, white
C_RIM   = 5
C_LIGHT = 10
C_WHITE = 14
COL_O   = $40                   ; colour bits: near obstacle, its light, far obstacle
COL_D   = $10
COL_F   = $20

        org $80
VB      .ds 2                   ; VBXE registers
; products: value a in the pointers, b in Y:  a * b = (ma),y - (mc),y and high byte (mb),y - (md),y
ma      .ds 2
mb      .ds 2
mc      .ds 2
md      .ds 2
ang     .ds 2                   ; angle, 65536 = a turn, 0 = down, clockwise on the screen
cenx    .ds 1                   ; centre and radius of the tunnel in the plane that is drawn
ceny    .ds 1
rad     .ds 1
xr      .ds 1
yr      .ds 1
xa      .ds 1
ya      .ds 1
xb      .ds 1
yb      .ds 1
t0      .ds 1
t1      .ds 1
t2      .ds 1
t3      .ds 1
t4      .ds 1
sgn     .ds 1
slk     .ds 1                   ; slope: whole and fraction
slf     .ds 1
ecount  .ds 1                   ; next edge, polygon, line of blocks (address in the line arrays)
pcount  .ds 1
rowp    .ds 2
eend    .ds 1
pend    .ds 1
rowend  .ds 2
batch   .ds 1
ytop    .ds 1
pcol    .ds 1
nv      .ds 1
vx      .ds 13
vy      .ds 13
lcount  .ds 1                   ; lines
lrow    .ds 2
zidx    .ds 2                   ; depth / 4 units
bendx   .ds 1                   ; bends of the tunnel in pixels, signed
bendy   .ds 1
wild    .ds 1
p0      .ds 2
p1      .ds 2
part    .ds 1
base    .ds 2
half    .ds 2
stepa   .ds 2
ring    .ds 1
MUS_ZP  .ds 2
        .if * > $100
        .error "zero page full"
        .endif

        org $0600
buffer  .ds 1                   ; picture that is drawn: 0, 1
flip    .ds 1                   ; 1: show the finished picture from the next frame on
clock50 .ds 1                   ; frames since the rules ran last (50 a second on NTSC too)
ntsc    .ds 1
nacc    .ds 1
elast   .ds 3                   ; edges, polygons used last time
plast   .ds 3
llast   .ds 1
wlast   .ds 1
wcount  .ds 1                   ; wires
wrow    .ds 2
wcol    .ds 1                   ; colour of the wires along a polygon, 0 none
nx      .ds 1
hudx    .ds 1                   ; where the search for changed letters goes on
hudn    .ds 1
wskip   .ds 1                   ; the side without one
; the way of the ship (the procedures take X = 0)
run_idx .ds 1                   ; next obstacle
run_left .ds 2                  ; ticks until it is reached
run_acc .ds 2                   ; 0..65535 on the way
run_inv .ds 2
run_v0  .ds 2                   ; speeds in 1/256 unit a tick
run_dv  .ds 2                   ; change, without sign
run_neg .ds 1
run_v   .ds 2
run_rem .ds 3                   ; way to the obstacle, units (1/256)
run_dist .ds 3                  ; way so far
run_turn .ds 2                  ; added to the angles of the route (it is a loop)
angle   .ds 2                   ; of the tunnel
rk      .ds 1                   ; place of the ship: 0 = middle .. STEPS = wall
bank    .ds 1                   ; 0..4 * 8: how the ship leans
mode    .ds 1                   ; 0 title, 1 flight, 2 pause, 3 crash, 4 end
demo    .ds 1                   ; 1: it flies itself
nohit   .ds 1                   ; 1: nothing stops the ship (title)
ticks   .ds 2                   ; time of the flight in 1/50 s
secs    .ds 1
mins    .ds 1
sub50   .ds 1
practice .ds 1                  ; first stage - 1
boost   .ds 1
soft    .ds 1
stight  .ds 1
time8   .ds 2                   ; phases that go with the time
tw1     .ds 2
tw2     .ds 2
tw3     .ds 2
bend1   .ds 2                   ; phases that go with the way
bend2   .ds 2
bend3   .ds 2
theme   .ds 1
thnew   .ds 1
thpos   .ds 1
stick   .ds 1                   ; 1 up 2 down 4 left 8 right (pressed = 1)
fire    .ds 1
fireold .ds 1
keynow  .ds 1
keyold  .ds 1
boomt   .ds 1
outline .ds 1
okgate  .ds 1
comon   .ds 1
idle    .ds 1                   ; kosmotronik-demo.xex: pictures since somebody did something
jumpto  .ds 1                   ; for tests: 1 = start, 2 = start and fly itself
qlen    .ds 1
queue   .ds 6
oidx    .ds 1                   ; the obstacle that is drawn
oz      .ds 2
oticks  .ds 2
oturn   .ds 2
ostyle  .ds 1
ocount  .ds 1
oflags  .ds 1
oslot   .ds 1
okind   .ds 1
tk      .ds 2
amp     .ds 1
gatea   .ds 2
pics    .ds 2                   ; pictures drawn (for the tests)
late    .ds 1                   ; pictures that took more than two frames
sfx     .ds 1
sfxt    .ds 1
hint    .ds 1
control .ds 1                   ; chosen on the title: 1 left and right, 2 up and down are turned over
roll    .ds 1                   ; the sky turns in a loop
skyang  .ds 1
flashq  .ds 1                   ; pictures until the flash of the lines ends
stt     .ds 2
marksw  .ds 1                   ; chosen on the title: 1 = marks at the way through (0 at the start)
menurow .ds 1                   ; line of the title that left and right change
mkon    .ds 1                   ; marks at the way through: shown, place, distance, colour
mkx     .ds 1
mky     .ds 1
mkd     .ds 1
mkcol   .ds 1
pulse   .ds 1                   ; colour of a line that is lit now (255 none)
turnc   .ds 1                   ; cosine and sine of the tunnel's angle
turns   .ds 1
tmpx    .ds 1
tmpy    .ds 1
dirn    .ds 1
spin    .ds 2                   ; how far the world (lines, stars, sky) has turned by itself
spinv   .ds 1                   ; its speed, signed
worlda  .ds 2                   ; angle + spin
level   .ds 1                   ; chosen on the title: 0 medium, 1 easy
levnow  .ds 1                   ; the one whose course lies at $a000
noenergy .ds 1                  ; chosen on the title: 1 = the first crash is the end
energy  .ds 1                   ; parts that are left
safe    .ds 1                   ; ticks in which nothing can hit the ship, after a crash
clean   .ds 1                   ; obstacles passed since then
contin  .ds 1                   ; chosen on the title: 1 = after the end fire goes on from the last obstacle
contd   .ds 1                   ; 1: this flight went on after its end
        .if * > $700
        .error "page 6 full"
        .endif
COLDST  = $0244
EASY_BANK = 126                 ; cartridge: the course of the easy level
sq1l    = $1800                 ; i * i / 4 for i < 512, made at the start (where DOS was)
sq1h    = $1a00
sq2l    = $1c00                 ; (i - 255)^2 / 4
sq2h    = $1e00
nxt     = $0800                 ; the obstacle after every obstacle (rules.asm, shuffle)
wave    = $0900
ringx   = $0700                 ; points of the spokes: 6 rings of 16 (12 used)
ringy   = $0780
hudnow  = $04e0                 ; 32 characters on the screen
hudnew  = $0580                 ; 32 wanted
texbuf  = $05a0
