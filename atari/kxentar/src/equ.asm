; Knights of Xentar VBXE - hardware equates, memory map and zero page

; ------------------------------------------------------------ hardware
CARTSEL = $d500             ; MegaCart 4MB: bank number ($ff = cart off)
CARTWIN = $8000             ; 16K cartridge window
BANKEND = $bff0             ; data ends here in every bank (stub + vectors)

PORTA   = $d300
PORTB   = $d301
TRIG0   = $d010
COLPF1  = $d017
COLPF2  = $d018
COLBK   = $d01a
CONSOL  = $d01f
AUDF1   = $d200
AUDC1   = $d201
AUDCTL  = $d208
STIMER  = $d209
KBCODE  = $d209
RANDOM  = $d20a
IRQEN   = $d20e
SKSTAT  = $d20f
SKCTL   = $d20f
DMACTL  = $d400
CHACTL  = $d401
DLISTL  = $d402
DLISTH  = $d403
CHBASE  = $d409
WSYNC   = $d40a
VCOUNT  = $d40b
NMIEN   = $d40e
NMIST   = $d40f
NMIRES  = $d40f

MEMW    = $7000             ; MEMAC-A window (4K) - never code or data here
OVL_BANK = 31                  ; code overlays: banks 31, 30, ... (src/far.asm, tools/build.py)
MEMC_ON = $78               ; window at $7000, 4K, CPU access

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

; ------------------------------------------------------------ VRAM map
V_SCR0  = $00000            ; 640x200 HR screen (320 bytes per line)
SCRW    = 320
SCRH    = 200
V_XDL   = $7f000            ; display list
V_BCB   = $7f100            ; blitter lists

; ------------------------------------------------------------ zero page
; KZ picture decoder (src/kz.asm); in the intro XEX (src/intro.asm, the
; OS on: $60-$6B is the OS's) at $A0
        .ifdef INTRO
KZZ     = $a0
        .else
KZZ     = $60
        .endif
kz_bb   = KZZ                   ; bits left, then a 1
kz_sk   = KZZ+1                 ; <> 0: seek before writing
kzs     = KZZ+2                 ; source pointer (CPU copies)
kz_g    = KZZ+4                 ; gamma / count
kz_s    = KZZ+6                 ; piece length
kz_rem  = KZZ+8                 ; bytes left in the row
kz_off  = KZZ+10                ; offset
; map engine (src/map.asm, src/view.asm)
ap      = $70               ; actor being moved
sp2     = $72               ; other actor
mp      = $74               ; scene data
blp     = $76               ; blit list write pointer (in the window, 0: empty)
tp      = $78
sp_cp   = $7a               ; sprite cells

VB      = $80               ; VBXE register base (lo = 0)
vp      = $82               ; pointer into the MEMAC window
vbank   = $84               ; current MEMAC bank ($80|bank)
va0     = $85               ; 24-bit VRAM address
va1     = $86
va2     = $87
t0      = $88
t1      = $89
t2      = $8a
t3      = $8b
t4      = $8c
t5      = $8d
t6      = $8e
t7      = $8f
p0      = $90               ; general pointers
p1      = $92
p2      = $94
cbank   = $96               ; selected cartridge bank
frames  = $97               ; counted by our NMI handler
cnt0    = $98               ; 16-bit byte counter
cnt1    = $99
bs      = $9a               ; battle engine (bengine.asm): actor
bd      = $9c               ; its AI data
tg      = $9e               ; target

; ------------------------------------------------------------ script VM
G_BASE  = $d800             ; game data (G space), $1500 bytes
SHEAP   = $ed00             ; script data heap
FSTACK  = $fa00             ; call frames (to $fbff; the KZ decoder from $fc00)
TEXTBUF = $c000             ; host text results (host_88 ...)
HA_MAX  = 12                ; host argument words kept

ipp     = $a0               ; code pointer: ipp+1 = high byte, Y = low
fp      = $a2
fsp     = $a4
lb      = $a6               ; fp - $40
sb      = $a8               ; current script's data
shp     = $aa               ; script heap top
acc     = $ac               ; 4 bytes
ea      = $b0
sbank   = $b2               ; bank of the running script's code
rsp     = $b3
ctxsp   = $b4
ysv     = $b5
xsv     = $b6
hnum    = $b7               ; host function number (word)
hargc   = $b9
hret    = $ba               ; host result (word)
ia      = $bc               ; first intrinsic argument (stack index)
rip     = $bd               ; caller ip (hi, lo) for script_start
rbank   = $bf
rsb     = $c0
a0      = $c2               ; 32-bit work registers
a1      = $c3
a2      = $c4
a3      = $c5
b0      = $c6
b1      = $c7
b2      = $c8
b3      = $c9
w0      = $ca
w1      = $cb
w2      = $cc
w3      = $cd
sgn     = $ce
rseed   = $d0
ha      = $d2               ; host arguments: HA_MAX words ($d2-$e9)
dent    = $0380             ; directory entry of the script being started

; graphics (src/gfx.asm)
rx0     = $ea               ; rectangle x0, x1 (words), y0, y1, colour
rx1     = $ec
ry0     = $ee
ry1     = $ef
rcol    = $f0
rcolb   = $f1
gx      = $f2               ; glyph position (x word, y line)
gy      = $f4
tfg     = $f5               ; text colours (tbg $ff = transparent)
tbg     = $f6
gpage   = $f7               ; drawing page: 0, 1, 2 (memory page)
srp     = $f8               ; cartridge stream pointer, bank
srbank  = $fa
srsy    = $fb
p3      = $fc               ; sprintf output pointer
