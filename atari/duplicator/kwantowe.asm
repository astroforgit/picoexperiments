; KWANTOWE ATARI - standard Atari XL/XE, 64 KB, no VBXE.   Assembler: MADS
; The rules of the PuzzleScript game Duplicators by competor (duplicator.txt).
;
; $0400 X and Y of a field   $0600 map of the level     $2000 program
; $4000 11 character sets, one per row of the board (the title picture lies here too)
; $6c00 screen, display lists     $7000 players, pages of the board
; $8000 shift tables, buffers     $8c00 pictures, $b000 music
; $0800 undo, lists (DOS is not needed any more, RESET starts the machine again)
; under the ROM: $c000 and $f200 title, $d800 maps

        opt h+
        icl 'gen/data.inc'

SDMCTL  = $022f
SDLSTL  = $0230
VDSLST  = $0200
GPRIOR  = $026f
STICK0  = $0278
STRIG0  = $0284
PCOLR0  = $02c0
COLOR0  = $02c4
COLOR1  = $02c5
COLOR2  = $02c6
COLOR3  = $02c7
COLBK   = $02c8
CHBAS   = $02f4
CH      = $02fc
HPOSP0  = $d000
SIZEP0  = $d008
HWPF0   = $d016
HWPF1   = $d017
HWPF2   = $d018
HWBK    = $d01a
GRACTL  = $d01d
CONSOL  = $d01f
AUDF4   = $d206
AUDC4   = $d207
KBCODE  = $d209
SKSTAT  = $d20f
RANDOM  = $d20a
PMBASE  = $d407
CHBASE  = $d409
WSYNC   = $d40a
NMIEN   = $d40e

XOF     = $0400                 ; field number -> column, row
YOF     = $0500
LBUF    = $0600                 ; 187 tiles, 11 left, 11 right, pads A and B, things
CHARS   = $4000
TITLE   = $4000
SCREEN  = $6c00
DLGAME  = $6f80
DLTITLE = $6c00                 ; the title needs no screen
MENU    = $6d00
TXT     = $7280                 ; line below the panel
MV      = $7000                 ; direction of a thing that wants to move, or $ff
BUFOF   = $7100                 ; buffer of a field while something moves in it, or $ff
MF      = $7200                 ; movers: from, direction, thing
MD      = $7228
MO      = $7250
KC      = $7278                 ; fields where the spy was caught
PMG     = $7000
OBJ     = $7800                 ; 0 nothing, 1 spy, 2 crate, 3 key, 4 alien, 5 door, 6 door that opens now
BLK     = $7900                 ; $80 wall, 1 closed gate
KIND    = $7a00                 ; see tools/levels.py
SEEN    = $7b00                 ; 1 seen up or down, 2 seen left or right
T0      = $7c00                 ; ground tile, first state
DTID    = $7d00                 ; what the screen shows: ground
DOBJ    = $7e00                 ;   and thing (frame + 1)
PREV    = $7f00                 ; board before the turn
SR1     = $8000                 ; pixel shifts
SR2     = $8100
SR3     = $8200
SL1     = $8300
SL2     = $8400
SL3     = $8500
KILL3   = $8600                 ; pixel 3 becomes 0
BUFS    = $8700                 ; 32 buffers of 32 bytes
SHB     = $8b00                 ; a shifted thing: 3 x 16 pixels, 3 x 16 mask
UNDO    = $0800                 ; ring of 4 KB, where DOS was
SPC     = $1800                 ; special fields: number, kind
SPK     = $1840
SLOTS   = $1880
SPREV   = $18e0                 ; special fields before the turn
PL      = $1900
EN      = $1a00
OL      = $1b00
LIVE    = $1c00
MAXMOVE = 40
MAXBUF  = 31

; zero page
gp      = $80
dp      = $82
op      = $84
mp      = $86
tp      = $88
MUS_ZP  = $8a
tdir    = $8c
again   = $8d
changed = $8e
mcnt    = $8f
kcnt    = $90
pln     = $91
enn     = $92
won     = $93
an      = $94                   ; 0, 1 copying, 2 vanishing
an_s    = $95
an_pad  = $96
an_obj  = $97
cell    = $98
cnt     = $99
dirx    = $9a
bit_    = $9b
more    = $9c
fcnt    = $9d
clock   = $9e
facing  = $9f
px      = $a0
lines   = $a1
ncell   = $a2
frame   = $a3
inv     = $a4
t1      = $a5
t2      = $a6
t3      = $a7
t4      = $a8
sx      = $a9
sy      = $aa
q       = $ab
xs      = $ac
startf  = $ad
tlen    = $ae
tnow    = $af
nslot   = $b0
nextch  = $b1
ev      = $b2                   ; what happened: 1 step 2 push 4 key 8 gate 16 copy 32 vanish 64 alien 128 caught
fresh   = $b3
opn     = $b4
idle    = $b5
ucount  = $b6                   ; 2
uptr    = $b8                   ; 2
held    = $ba
level   = $bb
moves   = $bc                   ; 2
sfxpos  = $be
spn     = $bf
hole    = $c0                   ; 2 fields
on      = $c2                   ; 2 flags
up_     = $c4
down_   = $c5
ntsc    = $c6
walkfr  = $c7
latch   = $c8
wrow    = $c9
dead    = $ca
shown   = $cb                   ; moves on the panel

; ---------------------------------------------------------------------------
; Loading: BASIC off, then maps and title under the ROM
; ---------------------------------------------------------------------------
        org $0600
BasicOff
        cld
        lda $d301
        ora #2
        sta $d301
        lda #1
        sta $03f8
        rts
        ini BasicOff

        org $0600
RomCopy                         ; X pages from gp to dp with the ROM switched off
        lda #0
        sta NMIEN
        sei
        lda $d301
        and #$fe
        sta $d301
        ldy #0
rc1     lda (gp),y
        sta (dp),y
        iny
        bne rc1
        inc gp+1
        inc dp+1
        dex
        bne rc1
        lda $d301
        ora #1
        sta $d301
        cli
        lda #$40
        sta NMIEN
        rts
LoadMaps
        lda #$d8
        ldx #LEVEL_COUNT
        ldy #$40
LoadGo  sta dp+1
        sty gp+1
        lda #0
        sta dp
        sta gp
        jmp RomCopy
LoadTitle
        lda #$c0
        ldx #16
        ldy #$40
        jsr LoadGo
        lda #$f2
        ldx #14
        ldy #$50
        jmp LoadGo

        org $4000
        ins 'gen/levels.bin'
        ini LoadMaps
        org $4000
        ins 'gen/title.bin'
        ini LoadTitle

        org $5a80
        ins 'gen/gap6.bin'
        org $5e80
        ins 'gen/gap7.bin'
        org $6280
        ins 'gen/gap8.bin'
        org $6680
        ins 'gen/gap9.bin'
        org $6a80
        ins 'gen/gap10.bin'
        org $7300
        ins 'gen/gap_pm.bin'

        org $2000
Start   sei
        cld
        ldx #$ff
        txs
        lda #0
        sta SDMCTL
        sta $d400
        tax
st1     sta $80,x
        inx
        cpx #$70
        bne st1
        lda #1
        sta $0244               ; COLDST
        lda $d014
        and #$0e
        beq st2
        inc ntsc
st2     cli
        jsr mus_init
        jsr MakeTables
        jsr MakeScreen
        lda #0
        sta level
        sta sfxpos
        lda #<DliFloor
        sta VDSLST
        lda #>DliFloor
        sta VDSLST+1
        lda #7
        ldy #<Vbi
        ldx #>Vbi
        jsr $e45c
        lda #>PMG
        sta PMBASE
        lda #3
        sta GRACTL
        lda #1
        sta GPRIOR
        jmp TitlePage

        icl 'src/rules.asm'
        icl 'src/view.asm'
        icl 'src/screens.asm'
        icl '../../makeatarimusic/player/player.asm'
CODE_END
        .if * > $4000
        .error 'program too long'
        .endif

        org $8c00               ; must not cross a 4 KB border
PANEL   ins 'gen/panel.bin'
        org $9000               ; begins with a page
TILES   ins 'gen/tiles.bin'
TFLAGS  ins 'gen/tileflags.bin'
TKINDS  ins 'gen/tilekinds.bin'
SPRITES ins 'gen/sprites.bin'
THINGS
        .if MAIN_THINGS > 0
        ins 'gen/things.bin'
        .endif
        icl 'src/texts.asm'
DATA_END
        .if DATA_END > $b000
        .error 'pictures too long'
        .endif
        icl 'music/kwantowe.asm'
        run Start
