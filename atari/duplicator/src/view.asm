; The board on the screen.  ANTIC mode 4, one character set for every row of the board: a field is 32 bytes in one
; piece, 16 lines of the left four pixels, then 16 lines of the right four.  Pixel 0 floor, 1 steel, 2 amber, 3 black,
; or green in characters with bit 7.  A picture is put together in a buffer and copied right after the vertical blank.
; The spy's hair and face are hardware players, everything else of her is drawn into the board.

thp     = $cc                   ; thing: pixels left, right, mask left, right
thr     = $ce
thml    = $d0
thmr    = $d2
lobuf   = $d4
hibuf   = $d5
srcoff  = $d6
colno   = $d7
ybeg    = $d8
yend    = $d9
clipr   = $da
over    = $db
pwr     = $dc                   ; current: 32 cables of A, 64 of B, 128 of the machines
net     = $dd
clk6    = $de
clk8    = $df
slt     = $e0
msave   = $e1
green   = $e2
wfr     = $e3
tid     = $e4
vcount_ = $e5
wantfr  = $e6
gstep   = $e7
runs    = $e9                   ; an alien runs in this tick
cont    = $ea                   ; the step goes on from the one before, without a pause
lastend = $eb                   ; time of its last picture
lastclk = $ec
steps   = $ed
livn    = $ee                   ; fields that can change
livi    = $ef
rbud    = $f0                   ; so many fields may be drawn
pxb     = $f1
prevok  = $f2                   ; PREV is the present board
dig     = $f3                   ; 3 digits on the panel
skip    = $e8                   ; field where a copy grows: Refresh leaves it alone

SLC     = SLOTS                 ; players: field, direction ($ff stands), pushes, frame
SLD     = SLOTS+4
SLP     = SLOTS+8
SLF     = SLOTS+12
OLDY    = SLOTS+16
SLCLIP  = SLOTS+20
MS      = SLOTS+24              ; player of a mover, $ff none
BCELL   = SPC+$20               ; field of a buffer
BINV    = SPK+$20               ;   its green characters
        .if MAXMOVE > 40
        .error 'MAXMOVE'
        .endif

WaitFrame
        lda fcnt
wf1     cmp fcnt
        beq wf1
        rts
WaitA   sta wfr                 ; A frames
wa1     jsr WaitFrame
        dec wfr
        bne wa1
        rts

SetThing                        ; A = frame -> four pointers
        sty t3
        tay
        lda ThLo,y
        sta thp
        clc
        adc #16
        sta thr
        lda ThHi,y
        sta thp+1
        adc #0
        sta thr+1
        lda thr
        clc
        adc #16
        sta thml
        lda thr+1
        adc #0
        sta thml+1
        lda thml
        clc
        adc #16
        sta thmr
        lda thml+1
        adc #0
        sta thmr+1
        ldy t3
        rts

GetTid                          ; field X -> A = its ground tile now
        lda KIND,x
        and #31
        cmp #5
        bcc gt9
        cmp #14
        bcs gt9
        cmp #7
        bcc gt_hole
        cmp #9
        bcc gt_plate
        cmp #11
        bcc gt_gate
        lda clock               ; way out
        and #3
        bpl gt1
gt_hole ldy #0
        cpx hole
        beq gt2
        iny
gt2     lda on,y
        bne gt3
        lda #4
        bne gt1
gt3     lda clock
        and #3
        bpl gt1
gt_plate
        lda OBJ,x
        beq gt1
        lda #1
        bne gt1
gt_gate lda BLK,x
        and #1
        eor #1
gt1     clc
        adc T0,x
        rts
gt9     lda T0,x
        rts

BufPtr                          ; buffer Y -> dp; keeps X, Y
        tya
        asl
        asl
        asl
        asl
        asl
        sta dp
        tya
        lsr
        lsr
        lsr
        clc
        adc #>BUFS
        sta dp+1
        rts

; ground of field X into buffer Y; A = 0 alone, 1 with a black thing, 2 with a green one
CopyGround
        sta t1
        jsr BufPtr
        sty t4
        stx t2
        jsr GetTid
        sta tid
        tay
        lsr
        lsr
        lsr
        clc
        adc #>TILES
        sta gp+1
        tya
        asl
        asl
        asl
        asl
        asl
        sta gp
        lda TFLAGS,y
        ldx t1
        beq cg_alone
        dex
        beq cg_black
        lsr
        lsr
        lsr
        lsr
        ldx #15
        bne cg_1
cg_black
        and #15
        ldx #0
cg_1    stx inv
        tax
        bne cg_kill
        beq cg_all
cg_alone
        and #15
        sta inv
cg_all  ldy #31
cg2     lda (gp),y
        sta (dp),y
        dey
        lda (gp),y
        sta (dp),y
        dey
        bpl cg2
        ldy t4
        ldx t2
        rts
cg_kill sta t3                  ; blocks whose pixel 3 has the wrong meaning
        ldy #0
cg3     lsr t3
        bcs cg5
cg4     lda (gp),y
        sta (dp),y
        iny
        tya
        and #7
        bne cg4
        beq cg6
cg5     lda (gp),y
        tax
        lda KILL3,x
        sta (dp),y
        iny
        tya
        and #7
        bne cg5
cg6     cpy #32
        bne cg3
        ldy t4
        ldx t2
        rts

; thing on top of buffer dp, not moved, lines clipr to 15
AddStill
        lda clipr
        sta ybeg
        lda #16
        sta yend
        lda #0
        sta srcoff
AddLines                        ; lines ybeg to yend-1 of dp; the thing begins srcoff lines above (signed)
        lda #0
        sta colno
al1     ldx colno               ; 0 or 2: left, right
        lda srcoff
        clc
        adc thp,x
        sta op
        lda srcoff
        ora #$7f
        bmi al2
        lda #0
al2     adc thp+1,x
        sta op+1
        lda srcoff
        clc
        adc thml,x
        sta mp
        lda srcoff
        ora #$7f
        bmi al3
        lda #0
al3     adc thml+1,x
        sta mp+1
        jsr AddColumn
        lda dp
        clc
        adc #16
        sta dp
        lda colno
        eor #2
        sta colno
        bne al1
        lda dp
        sec
        sbc #32
        sta dp
        rts

AddColumn
        ldy ybeg
        cpy yend
        beq ac2
ac1     lda (mp),y
        eor #$ff
        and (dp),y
        ora (op),y
        sta (dp),y
        iny
        cpy yend
        bne ac1
ac2     rts

; ---- a thing that lies still: field X, A = frame or $ff, clipr, over = second thing or $ff -----
DrawFrame
        sta frame
        sta wantfr
        lda #0
        ldy frame
        bmi df1
        lda #2
        cpy #FR_CRATE
        bcc df1
        lda #1
df1     ldy over
        bmi df2
        lda #2
df2     ldy #MAXBUF
        jsr CopyGround
        lda tid
        sta DTID,x
        stx cell
        lda frame
        bmi df3
        jsr SetThing
        jsr AddStill
df3     lda over
        bmi df4
        jsr SetThing
        lda clipr
        pha
        lda #0
        sta clipr
        ldy #MAXBUF
        jsr BufPtr
        jsr AddStill
        pla
        sta clipr
df4     ldx cell
        lda wantfr
        clc
        adc #1
        sta DOBJ,x
        ldy #MAXBUF
        ; falls into Blit

Blit                            ; buffer Y to field X, inv = green characters; keeps X, Y
        sty t4
        stx t2
        jsr BufPtr
        lda XOF,x
        tay
        asl
        asl
        asl
        asl
        asl
        sta gp
        tya
        lsr
        lsr
        lsr
        sta gp+1
        lda YOF,x
        asl
        asl
        adc gp+1
        adc #>CHARS
        sta gp+1
        ldy #31
bl1     lda (dp),y
        sta (gp),y
        dey
        lda (dp),y
        sta (gp),y
        dey
        lda (dp),y
        sta (gp),y
        dey
        lda (dp),y
        sta (gp),y
        dey
        bpl bl1
SetInv  ldy YOF,x               ; character names of field t2
        lda XOF,x
        asl
        adc RowLo,y
        sta gp
        lda RowHi,y
        adc #0
        sta gp+1
        lda XOF,x
        asl
        asl
        sta t3                  ; first character
        lda inv
        lsr
        ldy #0
        jsr si1
        ldy #40
        jsr si0
        ldy #1
        jsr si0
        ldy #41
        jsr si0
        ldy t4
        ldx t2
        rts
si0     lsr
        sta msave
        lda t3
        bcc si2
        ora #$80
        bcs si2
si1     sta msave
        lda t3
        bcc si2
        ora #$80
si2     sta (gp),y
        inc t3
        lda msave
        rts

; ---- what a field shows when nothing moves: field X -> A = frame or $ff ----
WantFrame
        lda OBJ,x
        beq wt_none
        cmp #2
        bcc wt_spy
        beq wt_crate
        cmp #4
        bcc wt_key
        beq wt_alien
        lda #FR_DOOR
        rts
wt_crate
        lda clock
        lsr
        and #3
        clc
        adc #FR_CRATE
        rts
wt_key  lda clk6
        clc
        adc #FR_KEY
        rts
wt_alien
        txa                     ; not all at the same time
        and #3
        adc clk6
        cmp #6
        bcc wt1
        sbc #6
wt1     clc
        adc #FR_ENEMY
        rts
wt_spy  ldy #0
wt2     cpy nslot
        beq wt3
        txa
        cmp SLC,y
        beq wt4
        iny
        bne wt2
wt3     lda #FR_SPARE
        rts
wt4     jmp StandFrame
wt_none lda KIND,x              ; a cable with current?
        cmp #32
        bcc wt5
        and pwr
        and #$e0
        beq wt5
        lda KIND,x
        and #31
        cmp #2
        bcc wt5
        cmp #5
        bcc wt_wall
        sbc #14
        bcc wt5
        asl
        sta t1
        lda clock
        and #1
        ora t1
        adc #FR_CABLE
        rts
wt_wall sbc #1                  ; carry is clear: minus 2
        asl
        sta t1
        lda clock
        and #1
        ora t1
        clc
        adc #FR_WCABLE
        rts
wt5     lda #$ff
        rts

StandFrame                      ; the spy without a step
        lda idle
        cmp #30
        bcc sf1
        sbc #30
        and #31
        cmp #16
        bcs sf1
        lsr
        clc
        adc #FR_WAIT
        rts
sf1     lda facing
        asl
        asl
        clc
        adc #FR_HERO
        rts

Refresh                         ; draw every field that has changed
        lda #$ff
RefreshSome                     ; or only the first A of them
        sta rbud
        lda #0
        sta clipr
        lda #$ff
        sta over
        jsr Power
        ldy livn
rf1     dey
        ldx LIVE,y
        lda OBJ,x               ; empty floor that shows nothing
        ora DOBJ,x
        ora KIND,x
        beq rf4
        cpx skip
        beq rf4
        lda BUFOF,x             ; it moves at the moment
        bpl rf4
        sty livi
        jsr GetTid
        cmp DTID,x
        beq rf3
        jsr WantFrame
        jmp rf6
rf3     jsr WantFrame
        clc
        adc #1
        cmp DOBJ,x
        beq rf5
        sec
        sbc #1
rf6     jsr DrawFrame
        dec rbud
        beq rf7
rf5     ldy livi
rf4     tya
        bne rf1
rf7     rts

MakeLive                        ; list for Refresh: all but the plain walls
        ldx #20
        ldy #0
ml1     lda KIND,x
        cmp #1
        beq ml2
        txa
        sta LIVE,y
        iny
ml2     inx
        cpx #227
        bne ml1
        sty livn
        rts

DrawAll                         ; the whole board, once
        lda #0
        sta clipr
        lda #$ff
        sta over
        jsr Power
        ldx #20
da1     lda XOF,x
        cmp #17
        bcs da2
        jsr WantFrame
        jsr DrawFrame
da2     inx
        cpx #227
        bne da1
        rts

Power                           ; which cables have current
        lda #0
        ldy an
        beq pw1
        lda #128
pw1     sta pwr
        ldy #0
pw2     cpy spn
        beq pw5
        lda SPK,y
        cmp #7
        bcc pw4
        cmp #9
        bcs pw4
        ldx SPC,y
        lda OBJ,x
        beq pw4
        lda SPK,y
        lsr                     ; 7: carry, 8: none
        lda #32
        bcs pw3
        asl
pw3     ora pwr
        sta pwr
pw4     iny
        bne pw2
pw5     rts

; which plate or machine is a cable connected to?  Bits 5 to 7 of KIND, spread from the ends
Nets    ldx #0
        stx more
nt1     lda KIND,x
        and #31
        sta t1
        cmp #2
        bcc nt8
        cmp #5
        bcc nt2
        cmp #14
        bcc nt8
nt2     tay
        lda Conn,y
        sta t2
        lda KIND,x
        and #$e0
        sta net
        ldy #3
nt3     lsr t2                  ; right left down up
        bcc nt5
        sty t3
        txa
        clc
        adc offs,y
        tay
        lda KIND,y
        sta t4
        and #31
        cmp #5
        bcc nt4                 ; wall or wall cable
        cmp #14
        bcs nt4
        sbc #4                  ; carry is clear: 5 and 6 machines, 7 plate A, 8 plate B
        cmp #4
        bcs nt6
        tay
        lda NetBit,y
        bne nt7
nt4     lda t4
        and #$e0
nt7     ora net
        sta net
nt6     ldy t3
nt5     dey
        bpl nt3
        lda net
        ora t1
        cmp KIND,x
        beq nt8
        sta KIND,x
        inc more
nt8     inx
        bne nt1
        lda more
        bne Nets
        rts
NetBit  dta 128,128,32,64
; 1 right, 2 left, 4 down, 8 up; kinds 0-21
Conn    dta 0,0,12,3,15,0,0,0,0,0,0,0,0,0,12,3,6,10,9,5,15,7

; ---- players ---------------------------------------------------------------
BuildSlots                      ; the first four spies get a hardware sprite
        ldx #0
        ldy #0
bs1     cpy pln
        beq bs2
        cpy #4
        beq bs2
        lda PL,y
        sta SLC,y
        lda #$ff
        sta SLD,y
        lda #0
        sta SLP,y
        sta SLCLIP,y
        jsr StandFrame
        sta SLF,y
        iny
        bne bs1
bs2     sty nslot
        rts

HideSlots
        lda #0
        ldx #3
hs1     sta HPOSP0,x
        dex
        bpl hs1
        rts

; sprites to their places; px = pixels already gone (8 = arrived)
PlaceSlots
        ldx #3
ps1     stx slt
        cpx nslot
        bcc ps2
        lda #0
        sta HPOSP0,x
        jmp ps9
ps2     ldy SLC,x
        lda XOF,y
        asl
        asl
        asl
        clc
        adc #60
        sta sx
        lda YOF,y
        asl
        asl
        asl
        asl
        clc
        adc #24
        sta sy
        lda SLD,x
        bmi ps6
        lda #8                  ; what is still missing
        sec
        sbc px
        pha
        lda SLD,x
        cmp #2
        bcs ps4
        pla
        asl
        sta t1
        lda SLD,x
        bne ps3
        lda sy                  ; up: still below
        clc
        adc t1
        sta sy
        bne ps6
ps3     lda sy
        sec
        sbc t1
        sta sy
        bne ps6
ps4     pla
        sta t1
        lda SLD,x
        cmp #2
        bne ps5
        lda sx
        clc
        adc t1
        sta sx
        bne ps6
ps5     lda sx
        sec
        sbc t1
        sta sx
ps6     lda sx
        sta HPOSP0,x
        txa
        clc
        adc #>PMG+4
        sta dp+1
        lda #0
        sta dp
        ldy OLDY,x
        ldx #16
        lda #0
ps7     sta (dp),y
        iny
        dex
        bne ps7
        ldx slt
        lda sy
        sta OLDY,x
        sta dp
        lda SLF,x
        cmp #FR_HERO
        bcc ps9
        sbc #FR_HERO
        tay
        lda SprMap,y
        ldy #0
        sty op+1
        asl
        rol op+1
        asl
        rol op+1
        asl
        rol op+1
        asl
        rol op+1
        clc
        adc #<SPRITES
        sta op
        lda op+1
        adc #>SPRITES
        sta op+1
        ldy SLCLIP,x
        cpy #16
        bcs ps9
ps8     lda (op),y
        sta (dp),y
        iny
        cpy #16
        bne ps8
ps9     ldx slt
        dex
        bmi ps10
        jmp ps1
ps10    rts

; ---- movement --------------------------------------------------------------
AddCell                         ; field A gets a buffer -> Y, $ff if there is none left
        tax
        ldy BUFOF,x
        bpl ad1
        ldy ncell
        cpy #MAXBUF
        bcs ad2
        tya
        sta BUFOF,x
        txa
        sta BCELL,y
        inc ncell
ad1     rts
ad2     ldy #$ff
        rts

Animate                         ; all movers slide one field in tlen frames (8 or 4)
        lda #0
        sta ncell
        sta green
        ldx #0
an1     stx t4
        lda MF,x
        jsr AddCell
        ldx t4
        lda MF,x
        ldy MD,x
        clc
        adc offs,y
        sta cell
        jsr AddCell
        ldx t4
        lda #$ff
        sta MS,x
        lda MO,x
        cmp #1
        bne an5
        ldy #0                  ; which sprite is it?
an2     cpy nslot
        beq an5
        lda SLC,y
        cmp cell
        beq an3
        iny
        bne an2
an3     tya
        sta MS,x
        lda MD,x
        sta SLD,y
        lda #0
        sta SLP,y
        ldy #0                  ; does she push something?
an4     lda MF,y
        cmp cell
        bne an6
        lda MO,y
        cmp #1
        beq an6
        lda #1
        ldy MS,x
        sta SLP,y
        jmp an5
an6     iny
        cpy mcnt
        bne an4
an5     ldx t4
        inx
        cpx mcnt
        bne an1
        inc walkfr
        ldy fcnt
        lda cont
        beq an7
        tya                     ; the work between two steps is part of the way, up to three pictures
        sec
        sbc lastend
        cmp #3
        bcc an8
        lda #2
an8     sta t1
        tya
        sec
        sbc t1
        tay
an7     sty startf
        lda #0
        sta cont
        sta tnow

an_loop lda fcnt                ; the time decides, not the number of pictures
        sec
        sbc startf
        clc
        adc #1
        cmp tnow
        bne ao1
        jsr WaitFrame
        jmp an_loop
ao1     cmp tlen
        bcc ao2
        lda tlen
ao2     sta tnow
        clc
        adc pxb
        tax
        lda PxTab-1,x
        sta px
        lda #0                  ; ground
        sta slt
ao4     ldx slt
        ldy slt
        lda BCELL,x
        tax
        lda #1
        sta t1
        jsr IsGreen
        lda t1
        ldy slt
        jsr CopyGround
        lda inv
        sta BINV,y
        lda DOBJ,x              ; a door that is still shut lies under the key
        cmp #FR_DOOR+1
        bne ao5
        lda #0
        sta clipr
        lda #FR_DOOR
        jsr SetThing
        jsr AddStill
ao5     inc slt
        lda slt
        cmp ncell
        bne ao4
        lda #0
        sta slt
ao6     jsr DrawMover
        inc slt
        lda slt
        cmp mcnt
        bne ao6
        jsr WaitFrame
        jsr PlaceSlots
        ldy #0
ao7     lda BINV,y
        sta inv
        ldx BCELL,y
        jsr Blit
        iny
        cpy ncell
        bne ao7
        lda tnow
        cmp tlen
        bcs ao11
        lda ev                  ; meanwhile portals, aliens and keys go on, two fields in a frame
        and #$bc                ; not while a gate, a door or a portal has its own animation
        bne ao12
        jsr Clocks
        lda #2
        sec
        sbc ntsc                ; a frame at 60 Hz has time for one only
        jsr RefreshSome
ao12    jmp an_loop
ao11    lda fcnt
        sta lastend

        ldy #0                  ; done: Refresh draws them once more
ao8     ldx BCELL,y
        lda #$ff
        sta BUFOF,x
        lda DOBJ,x
        cmp #FR_DOOR+1
        beq ao9
        lda #$fe
        sta DOBJ,x
ao9     iny
        cpy ncell
        bne ao8
        ldx #3
        lda #$ff
ao10    sta SLD,x
        dex
        bpl ao10
        rts

IsGreen                         ; field X: does an alien pass?  t1 = 2 then
        lda ev
        and #64
        beq ig3
        ldy #0
ig1     lda MO,y
        cmp #4
        bne ig2
        txa
        cmp MF,y
        beq ig4
        sty t3
        sta t2
        lda MD,y
        tay
        lda offs,y
        ldy t3
        clc
        adc MF,y
        cmp t2
        beq ig4
ig2     iny
        cpy mcnt
        bne ig1
ig3     rts
ig4     lda #2
        sta t1
        rts

DrawMover                       ; mover slt at px
        ldx slt
        ldy MF,x
        lda BUFOF,y
        sta lobuf
        lda MF,x
        ldy MD,x
        clc
        adc offs,y
        tay
        lda BUFOF,y
        sta hibuf
        ora lobuf
        bpl dm0
        rts
dm0     lda MO,x
        cmp #2
        beq dm_crate
        bcs dm1
        ldy MS,x
        bmi dm_spare
        lda SLP,y               ; the spy
        beq dm_walk
        lda MD,x
        asl
        sta t1
        lda tnow
        lsr
        lsr
        and #1
        ora t1
        clc
        adc #FR_PUSH
        jmp dm_spy
dm_walk lda walkfr              ; two steps a field, the other leg on the next one
        and #1
        asl
        sta t1
        lda tnow
        lsr
        lsr
        and #1
        ora t1
        sta t1
        lda MD,x
        asl
        asl
        adc t1
        adc #FR_HERO
dm_spy  sta SLF,y
        jmp dm2
dm_spare
        lda #FR_SPARE
        dta $2c
dm_crate
        lda #FR_CRATE
        jmp dm2
dm1     cmp #3
        bne dm_alien
        lda #FR_KEY
        jmp dm2
dm_alien
        lda again
        lsr
        lda walkfr
        asl
        sta t1
        lda tnow
        lsr
        clc
        adc t1
        and #3
        sta t1
        lda MD,x
        asl
        asl
        adc t1
        adc #FR_RUN
dm2     jsr SetThing
        lda MD,x
        cmp #2
        bcc dm_vert
        beq dm_left
        lda px
        jmp DrawSide
dm_left lda #8
        sec
        sbc px
        jsr SwapBufs
        jmp DrawSide
dm_vert cmp #1
        lda px
        bcs dm3
        lda #8                  ; up
        sec
        sbc px
        jsr SwapBufs
dm3     asl                     ; s = lines below the top of the upper field
        sta lines
        sta ybeg
        lda #16
        sta yend
        lda #0
        sec
        sbc lines
        sta srcoff
        ldy lobuf
        jsr BufPtr
        jsr AddLines
        lda #0
        sta ybeg
        lda lines
        sta yend
        lda #16
        sec
        sbc lines
        sta srcoff
        ldy hibuf
        jsr BufPtr
        jmp AddLines
SwapBufs
        ldx lobuf
        ldy hibuf
        stx hibuf
        sty lobuf
        rts

DrawSide                        ; A = 0-8 pixels right of the left field
        sta xs
        lsr
        lsr
        sta q                   ; whole bytes
        lda xs
        and #3
        bne ds2
        ldy #15
ds1     lda (thp),y
        sta SHB,y
        lda (thr),y
        sta SHB+16,y
        lda (thml),y
        sta SHB+48,y
        lda (thmr),y
        sta SHB+64,y
        lda #0
        sta SHB+32,y
        sta SHB+80,y
        dey
        bpl ds1
        jmp ds5
ds2     clc
        adc #>SR1-1
        sta dsa+2
        sta dsc+2
        sta dse+2
        sta dsg+2
        adc #3
        sta dsb+2
        sta dsd+2
        sta dsf+2
        sta dsh+2
        ldy #15
ds3     lda (thp),y
        tax
dsa     lda SR1,x
        sta SHB,y
dsb     lda SL1,x
        sta t1
        lda (thr),y
        tax
dsc     lda SR1,x
        ora t1
        sta SHB+16,y
dsd     lda SL1,x
        sta SHB+32,y
        lda (thml),y
        tax
dse     lda SR1,x
        sta SHB+48,y
dsf     lda SL1,x
        sta t1
        lda (thmr),y
        tax
dsg     lda SR1,x
        ora t1
        sta SHB+64,y
dsh     lda SL1,x
        sta SHB+80,y
        dey
        bpl ds3
ds5     lda #0
        sta ybeg
        sta colno
        lda #16
        sta yend
        lda #>SHB
        sta op+1
        sta mp+1
ds6     lda colno
        clc
        adc q
        cmp #4
        bcs ds9
        ldy lobuf
        cmp #2
        bcc ds7
        ldy hibuf
ds7     lsr
        php
        jsr BufPtr
        plp
        bcc ds8
        lda dp
        ora #16
        sta dp
ds8     lda colno
        asl
        asl
        asl
        asl
        sta op
        clc
        adc #48
        sta mp
        jsr AddColumn
        inc colno
        lda colno
        cmp #3
        bne ds6
ds9     rts

; ---- the picture of one tick ------------------------------------------------
ShowTick
        jsr EventSound
        lda #0
        sta idle
        lda #6
        ldy #3
        ldx ntsc                ; 7 frames at 60 Hz are as fast as 6 at 50
        beq sh0
        lda #7
        ldy #9
sh0     ldx steps               ; the first step is one frame longer: a tap is one step only
        bne shf
        tay
        iny
        tya
        ldy #9
        cmp #7
        beq shf
        ldy #16
shf     ldx tdir
        bpl sh1
        lda #3
        ldy #0
sh1     sta tlen
        sty pxb
        jsr BuildSlots
        ldx nslot               ; caught spies keep a sprite until they fall
        ldy #0
sh2     cpy kcnt
        beq sh3
        cpx #4
        bcs sh3
        lda KC,y
        sta SLC,x
        lda #$ff
        sta SLD,x
        lda #0
        sta SLCLIP,x
        lda #FR_CAUGHT
        sta SLF,x
        inx
        iny
        bne sh2
sh3     stx nslot
        lda mcnt
        beq sh4
        jsr Animate
sh4     lda ev
        bpl sh5
        jsr Caught
sh5     lda ev
        and #4
        beq sh6
        jsr OpenDoors
sh6     lda ev
        and #8
        beq sh7
        jsr MoveGates
sh7     jsr BuildSlots
        lda #8
        sta px
        lda an
        beq sh9
        jsr Quantum
        jmp sh10
sh9     lda ev                  ; she goes on at once: the next step draws her again
        and #$fc
        ora again
        ora won
        bne sh11
        lda mcnt
        beq sh11
        jsr HeldDir
        bpl sh10
sh11    jsr Refresh
        jsr PlaceSlots
sh10    rts

Caught                          ; the alien bites, she falls
        jsr Refresh
        lda #0
        sta gstep
ca1     ldx kcnt
ca2     dex
        bmi ca3
        stx slt
        lda KC,x
        tax
        lda gstep
        clc
        adc #FR_BITE
        jsr DrawFrame
        ldx slt
        jmp ca2
ca3     ldx pln
ca4     cpx nslot
        bcs ca5
        lda gstep
        clc
        adc #FR_CAUGHT
        sta SLF,x
        inx
        bne ca4
ca5     jsr WaitFrame
        jsr PlaceSlots
        lda #5
        jsr WaitA
        inc gstep
        lda gstep
        cmp #4
        bne ca1
        rts

OpenDoors
        lda #0
        sta clipr
        sta gstep
        lda #$ff
        sta over
od1     ldx #20
od2     lda DOBJ,x
        cmp #FR_DOOR+1
        beq od3
        cmp #FR_DOPEN+1
        bcc od4
        cmp #FR_DOPEN+5
        bcs od4
od3     lda OBJ,x
        cmp #5
        beq od4
        lda gstep
        clc
        adc #FR_DOPEN
        jsr DrawFrame
od4     inx
        cpx #227
        bne od2
        lda #2
        jsr WaitA
        inc gstep
        lda gstep
        cmp #4
        bne od1
        rts

MoveGates
        lda #0
        sta clipr
        sta gstep
        lda #$ff
        sta over
mg1     ldy #0
mg2     cpy spn
        beq mg6
        sty slt
        ldx SPC,y
        lda SPK,y
        cmp #9
        bcc mg5
        cmp #11
        bcs mg5
        sbc #8                  ; carry clear: 0 or 1
        asl
        sta t1
        lda DOBJ,x              ; on its way already?
        cmp #FR_GATEA+1
        bcc mg3
        cmp #FR_GATEB+3
        bcc mg4
mg3     jsr GetTid
        cmp DTID,x
        beq mg5
mg4     lda BLK,x
        eor gstep               ; opening 0 1, closing 1 0
        and #1
        ora t1
        clc
        adc #FR_GATEA
        ldy BLK,x
        sty opn
        pha
        lda #0                  ; on the open floor
        sta BLK,x
        pla
        jsr DrawFrame
        lda opn
        sta BLK,x
mg5     ldy slt
        iny
        bne mg2
mg6     lda #2
        jsr WaitA
        inc gstep
        lda gstep
        cmp #2
        bne mg1
        rts

Quantum                         ; a copy grows line by line, or two things dissolve
        lda #0
        ldy an
        dey
        bne qu0
        ldx an_pad
        lda hole,x
qu0     sta skip
        jsr Refresh
        lda #0
        sta skip
        lda an
        cmp #1
        bne qu5
        ldx an_pad
        lda hole,x
        sta slt
        ldx an_s                ; 1-4
        lda #16
        sec
qu1     sbc #4
        dex
        bne qu1
        sta clipr
        ldy an_obj
        lda QFrame,y
        cpy #1
        bne qu3
        ldx nslot               ; a spy: with a sprite if one is free
        cpx #4
        bcs qu2
        lda slt
        sta SLC,x
        lda #$ff
        sta SLD,x
        lda clipr
        sta SLCLIP,x
        lda #FR_HERO+4
        sta SLF,x
        inc nslot
        bne qu3
qu2     lda #FR_SPARE
qu3     pha
        lda clock
        and #3
        clc
        adc #FR_BEAM
        sta over
        jsr WaitFrame
        ldx slt
        pla
        jsr DrawFrame
        lda #$fe                ; not finished: Refresh has to draw it again
        sta DOBJ,x
        jsr PlaceSlots
        jmp qu7
qu5     lda #0                  ; both vanish
        sta clipr
        lda #$ff
        sta over
        jsr WaitFrame
        ldx hole
        jsr qu6
        ldx hole+1
        jsr qu6
        jsr PlaceSlots
        jmp qu7
qu6     lda an_s
        cmp #5
        bcc qu8
        lda #4
qu8     clc
        adc #FR_VANISH-1
        jmp DrawFrame
qu7     lda #$ff
        sta over
        lda #0
        sta clipr
        lda #2
        jsr WaitA
        inc clock
        rts
PxTab   dta 3,5,8, 1,3,4,5,7,8, 1,2,3,5,6,7,8, 1,2,3,4,5,6,7,8 ; 3, 6, 7, 8 frames
QFrame  dta 0,FR_HERO+4,FR_CRATE,FR_KEY,FR_ENEMY

; ---- tables -----------------------------------------------------------------
MakeTables
        ldx #0
mt1     txa
        lsr
        lsr
        sta SR1,x
        lsr
        lsr
        sta SR2,x
        lsr
        lsr
        sta SR3,x
        txa
        asl
        asl
        sta SL3,x
        asl
        asl
        sta SL2,x
        asl
        asl
        sta SL1,x
        txa                     ; pixels 3 become 0
        lsr
        and #$55
        sta t1
        txa
        and #$55
        and t1
        sta t1
        asl
        ora t1
        eor #$ff
        stx t2
        and t2
        sta KILL3,x
        lda #$ff
        sta BUFOF,x
        lda #0
        sta PMG+$400,x
        sta PMG+$500,x
        sta PMG+$600,x
        sta PMG+$700,x
        inx
        bne mt1
        lda #0
        sta t1
        tax
mt2     ldy #0
mt3     tya
        sec
        sbc #1
        sta XOF,x
        lda t1
        sec
        sbc #1
        sta YOF,x
        inx
        beq mt4
        iny
        cpy #19
        bne mt3
        inc t1
        bne mt2
mt4     lda #0
        sta OLDY
        sta OLDY+1
        sta OLDY+2
        sta OLDY+3
        rts

RowLo
        :11 dta <[SCREEN+3+80*#]
RowHi
        :11 dta >[SCREEN+3+80*#]
ThLo    thing_lo
ThHi    thing_hi
SprMap  ins '../gen/spritemap.bin'
