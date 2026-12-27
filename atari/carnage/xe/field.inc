; Reconstruct the original 160x96 ANTIC D bitmap using the room's 40x24
; walk mask. Scratch space is the hidden frame, with a one-cell margin.
grid = $9100
cell = grid+43
base = $e8
tilerow = $ea
wallphase = $ec
edgebits = $ed
columnx = $ee
rowcount = $ef
seed = $f0
landscape
 lda #0
 ldx #0
cleargrid
 sta grid,x
 sta grid+$100,x
 sta grid+$200,x
 sta grid+$300,x
 sta grid+$400,x
 dex
 bne cleargrid
 lda #<cell
 sta base
 lda #>cell
 sta base+1
 ldx #0
unfold
 ldy #0
unpackbits
 lda walls,x
 sta tmp
 inx
 lda #8
 sta count
unpackcell
 lsr tmp
 lda #0
 ror
 sta (base),y
 iny
 dec count
 bne unpackcell
 cpy #40
 bne unpackbits
 jsr nextgrid
 cpx #120
 bne unfold
 ldx room
 lda wallstart,x
 sta wallphase
 lda #0
 sta rowcount
 sta dst
 lda #$a0
 sta dst+1
 lda #<cell
 sta base
 lda #>cell
 sta base+1
wallline
 ldx #14
setnear
 txa
 lsr
 tay
 lda nearoff,y
 clc
 adc base
 sta neighbours,x
 lda base+1
 adc #255
 cpy #4
 bcc nearupper
 clc
 adc #1
nearupper
 sta neighbours+1,x
 dex
 dex
 bpl setnear
 ldx wallphase
 lda wallrowlo,x
 sta tilerow
 lda wallrowhi,x
 sta tilerow+1
 ldy #0
wallcolumn
 sty columnx
 lda (base),y
 beq wall
 lda #0
 sta (dst),y
 tya
 clc
 adc #40
 tay
 lda #0
 sta (dst),y
 tya
 clc
 adc #40
 tay
 lda #0
 sta (dst),y
 tya
 clc
 adc #40
 tay
 lda #0
 sta (dst),y
 jmp nextwall
wall
 lda (tilerow),y
 sta tileoffset
 ; Read neighbours in row-major order. Base points to the centre cell.
 .rept 8
 lda (neighbours+#*2),y
 asl
 rol edgebits
 .endr
 ldx edgebits
 ldy edgeindex,x
 ldx tileoffset
 lda wallbytes,x
 and keepbits,y
 ora rimcolors,y
 ldy columnx
 sta (dst),y
 ldy edgebits
 lda edgeindex,y
 tay
 .rept 3
 lda wallbytes+#+1,x
 and keepbits+#+1,y
 ora rimcolors+#+1,y
 sta edgeout+#
 .endr
 ldy columnx
 lda edgebits
 and #2
 beq nohighlight
 lda edgeout+2
 and highlight,y
 sta edgeout+2
nohighlight
 .rept 3
 tya
 clc
 adc #40
 tay
 lda edgeout+#
 sta (dst),y
 .endr
nextwall
 ldy columnx
 iny
 cpy #40
 jne wallcolumn
 jsr nextgrid
 clc
 lda dst
 adc #160
 sta dst
 bcc bgpage
 inc dst+1
bgpage
 inc wallphase
 inc rowcount
 lda rowcount
 cmp #24
 beq decorate
 ldx wallphase
 lda modthree,x
 bne againwall
 txa
 clc
 adc #18
 cmp #39
 bcc addphase
 sbc #39
addphase
 sta wallphase
againwall
 jmp wallline
tileoffset dta 0
edgeout dta 0,0,0
modthree
 .rept 13
 dta 0,1,1
 .endr
 dta 0
neighbours = $d0
nearoff dta 213,214,215,255,1,41,42,43
nextgrid
 clc
 lda base
 adc #42
 sta base
 bcc gridok
 inc base+1
gridok rts
; Floor lights on unobstructed lanes.
decorate
 lda #<(cell+2*42+1)
 sta base
 lda #>(cell+2*42+1)
 sta base+1
 lda #14
 sta yy
 lda room
 sta seed
starrow
 lda #12
 sta xx
 ldy #0
starcol
 sty columnx
 ldx #3
checklight
 lda (base),y
 iny
 and (base),y
 iny
 and (base),y
 iny
 and (base),y
 bpl nostar
 tya
 clc
 adc #39
 tay
 dex
 bne checklight
 lda #3
 jsr putpixel
 lda seed
 and #3
 bne nostar
 dec xx
 lda #3
 jsr putpixel
 inc xx
 inc xx
 lda #3
 jsr putpixel
 dec xx
 dec yy
 lda #3
 jsr putpixel
 inc yy
 inc yy
 lda #3
 jsr putpixel
 dec yy
nostar
 inc seed
 lda xx
 clc
 adc #20
 sta xx
 ldy columnx
 tya
 clc
 adc #5
 tay
 cpy #40
 jcc starcol
 clc
 lda base
 adc #168
 sta base
 bcc lightnext
 inc base+1
lightnext
 inc seed
 clc
 lda yy
 adc #16
 sta yy
 cmp #92
 jcc starrow
 ; Repaint door notches and direction markers.
 ldx #0
doorloop
 lda info,x
 jeq fielddone
 sta xx
 lda info+1,x
 lsr
 sta yy
 lda #0
 sta dir
 lda xx
 cmp #20
 bcc west
 cmp #141
 bcs east
 lda yy
 cmp #12
 bcc north
 cmp #83
 jcc nextdoor
 lda #91
 sta yy
 lda #1
 bne vertdoor
north
 lda #4
 sta yy
 lda #255
vertdoor
 sta dir
 lda #5
 ldy #3
 bne doormask
west
 lda #4
 sta xx
 lda #255
 bne sidedoor
east
 lda #155
 sta xx
 lda #1
sidedoor
 sta dir
 lda #3
 ldy #5
doormask
 stx frameindex
 sta rxdoor
 sty rydoor
 lda xx
 sta oldx
 sec
 sbc rxdoor
 sta xx
 lda yy
 sta oldy
 sec
 sbc rydoor
 sta yy
clearline
 lda #0
 jsr putpixel
 inc xx
 lda xx
 sec
 sbc oldx
 bmi clearline
 cmp rxdoor
 bcc clearline
 beq clearline
 lda oldx
 sec
 sbc rxdoor
 sta xx
 inc yy
 lda yy
 sec
 sbc oldy
 bmi clearline
 cmp rydoor
 bcc clearline
 beq clearline
 ldx #8
chevron
 stx count
 lda arrowoff,x
 ldy dir
 cpy #1
 beq along
 eor #255
 clc
 adc #1
along
 sta xx
 txa
 sec
 sbc #4
 ldy rxdoor
 cpy #3
 beq sideways
 ldy xx
 sta xx
 tya
sideways
 clc
 adc oldy
 sta yy
 clc
 lda xx
 adc oldx
 sta xx
 lda #1
 jsr putpixel
 ldx count
 dex
 bpl chevron
 ldx frameindex
nextdoor
 inx
 inx
 inx
 cpx #9
 jne doorloop
fielddone rts
arrowoff dta 254,255,0,1,2,1,0,255,254
rxdoor dta 0
rydoor dta 0
putpixel
 sta tmp2
 ldy yy
 lda xx
 lsr
 lsr
 clc
 adc rowlo,y
 sta dst
 lda rowhi,y
 adc #$a0
 sta dst+1
 lda xx
 and #3
 tax
 ldy #0
 lda (dst),y
 and clearbits,x
 ldy tmp2
 beq painted
 cpy #1
 beq amber
 ora brightbits,x
 jmp painted
amber
 ora amberbits,x
painted
 ldy #0
 sta (dst),y
 rts
clearbits dta $3f,$cf,$f3,$fc
amberbits dta $40,$10,$04,$01
brightbits dta $c0,$30,$0c,$03
