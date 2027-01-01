; ------------------------------------------------------------ memory of this version
; $0200 base   static picture of each field in sight (slot * 2), 21 x 12 fields
; $0300 ovx    its entry in the list of fields with something on them + 1
; $0400 particles, floaters          $0800 map 128x32
; $1800 screen 0, message and status lines, display lists
; $1bd0 variables of the floor and scratch of the modules (src/equ.asm)
; $2000 code, tables, strings        ENTS entities
; TXT   lines of the open window     PICSCR lines with its picture
; $8800 two character sets with the fields (upper and lower halves), $9000 set of the
;       picture and the ornaments, $9400 letters, $9800 screen 1, $9b00 players
; $a000 cartridge; under it the floor left last (src/floor.asm)
; $c000 windows, backpack, rooms, globals, sounds    $d800 fog   $e800 who stands where
; $f800 keys of the fields' pictures, squares, sounds
GW      = 21                ; fields across and down
GH      = 12
GN      = GW*GH
SLOTS   = 64
STRIDE  = 50
base    = $0200
ovx     = $0300
SCR0    = $1800
LINES   = SCR0+STRIDE*GH    ; $1a58: two message lines and the status line
DL0     = LINES+120         ; $1ad0
DL1     = DL0+96            ; $1b30
ENTS    = $6660
TXT     = ENTS+34*224       ; $8420: 13 rows of 40
PICSCR  = TXT+13*40         ; $8628: 8 rows of 40
ORNSCR  = PICSCR+8*40       ; $8768: one row
PCSBUF  = ORNSCR+40         ; $8790..$87ff
SETU    = $8800
SETL    = $8c00
SETP    = $9000
SETF    = $9400
SCR1    = $9800
SPARE1  = SCR1+STRIDE*GH    ; $9a58: 168 bytes
PMG     = $9800
PM0     = PMG+$400
PM1     = PMG+$500
PM2     = PMG+$600
PM3     = PMG+$700
hint    = $f800             ; slot that a busy field showed last
stat_slot = $f900           ; map code | 128 when only remembered -> slot, $ff none
SLP     = $fa00             ; per slot: 4 arrays of 64
sl_ty   = SLP               ; 0 free, 1 a field of the map, 2 composed
sl_k0   = SLP+64
sl_k1   = SLP+128
sl_kb   = SLP+192
sl_k2   = $fb80             ; (behind the squares)
sl_k3   = $fbc0
same_as = $fc80             ; field 0-63, and 64 on remembered -> first one that looks like it
; zero page of the drawing code
cx      = $00               ; first field in sight
cy      = $01
fx      = $02               ; and how far it is scrolled away
fy      = $03
zt      = $04               ; scratch 4
tp      = $08               ; pointers
fp      = $0a
dp      = $0c
ip      = $0e
op      = $10
acol    = $12
arow    = $13
adx     = $14
ady     = $15
sb      = $16               ; picture: bank, number, flags
si      = $17
sf      = $18
scell   = $19
ovi     = $1a
slot    = $1b
tick    = $1c               ; number of the drawing
back    = $1d               ; the screen being drawn: 0, 1
dl_ch   = $1e               ; what the display interrupt writes next: letters,
dl_c0   = $1f               ; colours
cb      = $20               ; field being composed: 16 left, 16 right bytes
fa      = $40               ; far calls
fxr     = $41
fyr     = $42
fpt     = $43
fj      = $45
fps     = $47
hwb     = $ea               ; the bank that is really there (the drawing takes its pictures by itself)
MUSBANK = $a000             ; in BANK_MUS
MUSRAM  = $ff00             ; behind the sounds
lent    = $fef8             ; per voice: a sound effect has it
bank    = $48               ; cartridge bank of the running code, CARTOFF none
dl_i    = $49               ; next line of the display interrupt
ox2     = $4a
oy2     = $4b
btx     = $4c
bty     = $4d
bkey    = $4e
bi      = $4f
dl_c1   = $50
pcs     = $51
dl_c2   = $52
dl_c3   = $53
vag     = $54
gpx     = $55
gpy     = $57
gk      = $59
hsrc    = $5a
zw      = $5c               ; window drawing
