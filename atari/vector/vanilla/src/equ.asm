; Hardware, memory map and zero page.  MADS ignores case: names must differ in more than that.
;
;   $0200 $0400 $1000  display lists of the pictures        $1800  tables of products
;   $0600        variables                                  $2000  program
;   $0700        text lines                                 $4000-$9fff  the pictures: every row has a page of its own,
;   $0800        order of the waves                                      bytes 0-31 picture 0, 32-63 picture 1, 64-95 picture 2, then small tables
;   $0c00        letters                                    $a000  cartridge: course, circles, ...
;   $1300        ship (players, missiles)                   $c000, $d800  program and tables in the RAM under the OS

HPOSP0  = $d000
HPOSM0  = $d004
SIZEP0  = $d008
SIZEM   = $d00c
TRIG0   = $d010
COLPM0  = $d012
PALNTS  = $d014
COLPF0  = $d016
COLPF1  = $d017
COLPF2  = $d018
COLPF3  = $d019
COLBK   = $d01a
PRIOR   = $d01b
GRACTL  = $d01d
AUDF4   = $d206
AUDC4   = $d207
KBCODE  = $d209
RANDOM  = $d20a
IRQEN   = $d20e
SKSTAT  = $d20f
SKCTL   = $d20f
PORTA   = $d300
PORTB   = $d301
DMACTL  = $d400
DLISTL  = $d402
DLISTH  = $d403
PMBASE  = $d407
CHBASE  = $d409
WSYNC   = $d40a
VCOUNT  = $d40b
NMIEN   = $d40e
NMIST   = $d40f
BANKSW  = $d500
EASY_BANK = 7                   ; the course of the easy level, like bank 1

; kinds and styles of obstacles (../vbxe)
K_FAN = 0
K_SPLIT = 6
K_MAZE = 8
K_HOLE = 13
K_CLAW = 14                     ; this and all after it: walls of the waves, closed in the middle
EYE_K = 143                     ; radius of the open middle of an arch, 1/256 of the tunnel
HUB = 84                        ; radius of their middle, 1/256 of the tunnel
S_BLADE = 0
S_WALL = 1
S_TOOTH = 2
S_GATE = 4
S_NONE = 5

        org $84                 ; ($80-$83: pt, pb)
p       .ds 2                   ; row that is drawn; low byte = picture
sp      .ds 2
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
slo     .ds 1                   ; line: slope, points left, where the loop starts
cnt     .ds 1
jv      .ds 2
xl      .ds 1                   ; span, both ends belong to it
xe      .ds 1
ye      .ds 1
dwp     .ds 2                   ; half widths of a disc
hwp     .ds 2                   ; ... of a hole
zidx    .ds 2                   ; depth / 4 units
bendx   .ds 1                   ; bends of the tunnel, signed: first as in ../vbxe, then in pixels
bendy   .ds 1
wild    .ds 1
p0      .ds 2
p1      .ds 2
part    .ds 1
base    .ds 2
half    .ds 2
ring    .ds 1
row_    .ds 1                   ; sector, plate: row, distance from the middle, step
dy      .ds 1
hstep   .ds 1
ul      .ds 2                   ; sector: both edges in this row (1/256 pixel, 64 = middle)
uh      .ds 2
rs_l    .ds 2                   ; ... and their change from row to row
rs_h    .ds 2
dlim    .ds 1                   ; ... rows of this half
rt_l    .ds 2                   ; ... from glass row to glass row
rt_h    .ds 2
rd      .ds 2                   ; ... rows until they end
rlim    .ds 2                   ; ... and then
use1    .ds 1
use2    .ds 1
twice   .ds 1
eye     .ds 1                   ; radius of the open middle of an arch (0: none)
side    .ds 1
MUS_ZP  .ds 2
        .if * > $100
        .error "zero page full"
        .endif

        org $0600
buffer  .ds 1                   ; picture that is drawn: 0, 1, 2
flip    .ds 1                   ; finished picture + 1 that is shown from the next frame on, 0 none
clock50 .ds 1                   ; frames since the rules ran last (50 a second on NTSC too)
ntsc    .ds 1
nacc    .ds 1
okgate  .ds 1
rh      .ds 2                   ; sector: edge is in the lower (0) or upper half
ex      .ds 2                   ; ... its end
ey      .ds 2
an_l    .ds 2
an_h    .ds 2
hx      .ds 1                   ; hole
hy      .ds 1
hr      .ds 1
glow    .ds 1                   ; colours now: line, edge, glass
edgec   .ds 1
glassc  .ds 1
shape   .ds 1                   ; ship that lies in the players, and its line
shapey  .ds 1
skind   .ds 1
bankn   .ds 1
dlnew   .ds 1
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
idle    .ds 1                   ; kosmotronik-demo.xex: pictures since somebody did something
jumpto  .ds 1                   ; for tests: 1 = start, 2 = start and fly itself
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
menurow .ds 1                   ; line of the title that left and right change
tmpx    .ds 1
tmpy    .ds 1
dirn    .ds 1
spin    .ds 2                   ; how far the world (lines, stars, sky) has turned by itself
spinv   .ds 1                   ; its speed, signed
worlda  .ds 2                   ; angle + spin
level   .ds 1                   ; chosen on the title: 0 medium, 1 easy
levnow  .ds 1                   ; bank with its course
noenergy .ds 1                  ; chosen on the title: 1 = the first crash is the end
energy  .ds 1                   ; parts that are left
safe    .ds 1                   ; ticks in which nothing can hit the ship, after a crash
clean   .ds 1                   ; obstacles passed since then
contin  .ds 1                   ; chosen on the title: 1 = after the end fire goes on from the last obstacle
contd   .ds 1                   ; 1: this flight went on after its end
        .if * > $700
        .error "page 6 full"
        .endif
DL0     = $0200
DL1     = $0400
DL2     = $1000
textt   = $0700                 ; line above the picture, two below it
textb   = $0720                 ; (title: seven lines, over the points of the spokes)
ringx   = $0780                 ; points of the spokes
ringy   = $07c0
nxt     = $0800                 ; the obstacle after every obstacle (rules.asm, shuffle)
wave    = $0900
FONT    = $0c00
PM      = $1000
sq1l    = $1800                 ; i * i / 4 for i < 512, made at the start
sq1h    = $1a00
sq2l    = $1c00                 ; (i - 255)^2 / 4
sq2h    = $1e00
