; Dig-Pit Runner VBXE - hardware equates, memory map and zero page

PORTA   = $d300
PORTB   = $d301
TRIG0   = $d010
CONSOL  = $d01f
DMACTL  = $d400
VCOUNT  = $d40b
AUDF1   = $d200
AUDC1   = $d201
AUDCTL  = $d208
RANDOM  = $d20a
SKCTL   = $d20f
SDMCTL  = $022f
COLOR4  = $02c8
FRAMES  = $14
CH      = $02fc

MEMW    = $9000             ; MEMAC-A window (4K)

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

STAGE   = $8000             ; XEX upload staging area (load time only)

; runtime buffers (filled at level start, never loaded)
TAGMAP  = $a000             ; collision tag per cell (W x H <= 2816)
FRONTMAP = $ab00            ; front layer image index per cell
FRONT_LO = $b600            ; front image ids (index 1..)
FRONT_HI = $b680
ROWLO   = $b700             ; cy * W (cell offset of a row)
ROWHI   = $b740
CMODLO  = $b780             ; (cx mod 11) * 32 for cx < 128
CMODHI  = $b800

; zero page ($80-$ff)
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
bp      = $94               ; next free BCB slot in the window (16 bit)
bl_n    = $96               ; BCBs in the current list
dx0     = $97               ; image destination (24 bit VRAM)
dx1     = $98
dx2     = $99
dsy0    = $9a               ; destination line step
dsy1    = $9b
img0    = $9c               ; image id (16 bit)
img1    = $9d
sx0     = $9e               ; sprite screen position (signed 16)
sx1     = $9f
sy0     = $a0
sy1     = $a1
cl0     = $a2               ; clip: columns/rows cut
cl1     = $a3
ct0     = $a4
cw0     = $a5               ; clipped width (16)
cw1     = $a6
ch0     = $a7               ; clipped height
flip    = $a8               ; 0 / 1
cx      = $a9               ; cell being drawn
cy      = $aa
camx0   = $ab               ; camera (16 bit each)
camx1   = $ac
camy0   = $ad
camy1   = $ae
c0      = $af               ; cache window origin cell (column / row)
r0      = $b0
lvw     = $b1               ; level size in cells
lvh     = $b2
lvn     = $b3               ; level number
joy     = $b4               ; stick bits (1 = pressed: 1 up 2 down 4 left 8 right)
fire    = $b5
firep   = $b6               ; fire newly pressed
back    = $b7               ; 0: draw into FB0, 1: FB1
lastf   = $b8
q0      = $b9
q1      = $ba
q2      = $bb
q3      = $bc
joyp    = $bd               ; stick bits newly pressed
tp      = $be               ; text pointer
snd_ptr = $c0               ; sound (NMI)
