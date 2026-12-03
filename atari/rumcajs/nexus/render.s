.import _game,zerobss
.importzp sp
.export _blit,_show,_cache,_tile,_mapx,_mapy,_mapbank,_cmd,_front
.segment "STARTUP"
    lda #<$8ff0
    sta sp
    lda #>$8ff0
    sta sp+1
    jsr zerobss
    jmp _game
.segment "ZEROPAGE"
rowptr: .res 2
.segment "BSS"
_mapx: .res 1
_mapy: .res 1
_mapbank: .res 1
_front: .res 1
rownum: .res 1
colnum: .res 1
rowbuf: .res 20
.segment "DATA"
_cmd: .byte 0,0,0,8,0,1,0,0,0,128,0,1,7,0,7,255,0,0,0,0,1
.segment "CODE"
vb=$80
chunks:
    .incbin "gen/chunks.bin"
solid:
    .incbin "gen/solid.bin"
.export _wall
.import incsp2
; cc65 passes y in AX and x on the software stack.
_wall:
    cpx #4
    bcs outside
    stx rowptr
    lsr rowptr
    ror
    lsr rowptr
    ror
    lsr
    sta _mapy
    ldy #1
    lda (sp),y
    cmp #8
    bcs outside
    sta rowptr
    dey
    lda (sp),y
    lsr rowptr
    ror
    lsr rowptr
    ror
    lsr rowptr
    ror
    sta _mapx
    jsr _tile
    tay
    lda solid,y
    jmp incsp2
outside:
    lda #0
    tax
    jmp incsp2
_tile:
    lda _mapy
    and #$60
    lsr
    lsr
    sta rowptr
    lda _mapx
    lsr
    lsr
    lsr
    lsr
    lsr
    ora rowptr
    ora _mapbank
    tax
    lda chunks,x
    pha
    lsr
    lsr
    clc
    adc #$b0
    ldy #$5f
    sta (vb),y
    pla
    and #3
    asl
    asl
    ora #$90
    sta rowptr+1
    lda _mapy
    and #$18
    lsr
    lsr
    lsr
    ora rowptr+1
    sta rowptr+1
    lda _mapy
    asl
    asl
    asl
    asl
    asl
    sta rowptr
    lda _mapx
    and #31
    tay
    lda (rowptr),y
    ldx #0
    rts
waitblit:
    ldy #$53
waitbusy:
    lda (vb),y
    bne waitbusy
    rts
_blit:
    jsr waitblit
    ldy #$5f
    lda #$ff
    sta (vb),y
    .repeat 21, i
    lda _cmd+i
    sta $9000+i
    .endrepeat
    ldy #$53
    lda #1
    sta (vb),y
    rts
_show:
    jsr waitblit
    ldy #$41
    lda #0
    sta (vb),y
    iny
    lda _front
    beq first
    lda #8
first:
    ora #$d0
    sta (vb),y
    iny
    lda #7
    sta (vb),y
    ldy #$40
    lda #1
    sta (vb),y
    rts
; Cache 20x19 tiles. World rows are contiguous; only one read-bank change per row.
_cache:
    ; Clear the cache in a single fill, then skip empty cells.
    lda #0
    sta _cmd+15
    sta _cmd+20
    sta _cmd+6
    sta _cmd+8
    sta _cmd+10
    lda #$a0
    sta _cmd+7
    lda #160
    sta _cmd+9
    lda #159
    sta _cmd+12
    lda #151
    sta _cmd+14
    jsr _blit
    lda #255
    sta _cmd+15
    lda #8
    sta _cmd+3
    lda #7
    sta _cmd+2
    sta _cmd+12
    sta _cmd+14
    lda #160
    sta _cmd+9
    lda #0
    sta _cmd+4
    sta _cmd+10
    sta _cmd+8
    sta _cmd+20
    sta _cmd+6
    sta rownum
    lda #$a0
    sta _cmd+7
    jsr waitblit
    ldx #20
template:
    lda _cmd,x
    sta $9000,x
    dex
    bpl template
row:
    lda #0
    sta colnum
readchunk:
    ; _tile selects the chunk and leaves its row pointer and column in Y.
    jsr _tile
    ldx colnum
readcol:
    sta rowbuf,x
    inx
    inc _mapx
    cpx #20
    beq rowready
    iny
    cpy #32
    beq nextchunk
    lda (rowptr),y
    jmp readcol
nextchunk:
    stx colnum
    jmp readchunk
rowready:
    lda _mapx
    sec
    sbc #20
    sta _mapx
    inc _mapy
    lda #0
    sta colnum
    ldy #$5f
    lda #$ff
    sta (vb),y
    lda _cmd+7
    sta $9007
column:
    ldx colnum
    lda rowbuf,x
    beq skipcell
    lsr
    lsr
    sta $9001
    lda rowbuf,x
    lsr
    ror
    ror
    and #$c0
    sta $9000
    lda _cmd+6
    sta $9006
    ldy #$53
    lda #1
    sta (vb),y
tilebusy:
    lda (vb),y
    bne tilebusy
skipcell:
    clc
    lda _cmd+6
    adc #8
    sta _cmd+6
    inc colnum
    lda colnum
    cmp #20
    bne column
    lda #0
    sta _cmd+6
    clc
    lda _cmd+7
    adc #5
    sta _cmd+7
    inc rownum
    lda rownum
    cmp #19
    beq finished_cache
    jmp row
finished_cache:
    rts
