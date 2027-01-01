; The rules.  A turn is a row of ticks, exactly as PuzzleScript plays it; tests/ compares them with the original.

offs    dta 256-19,19,255,1     ; up down left right
seenbit dta 1,1,2,2

LoadLevel                       ; the map from under the ROM
        lda level
        clc
        adc #$d8
        sta gp+1
        lda #>LBUF
        sta dp+1
        lda #0
        sta gp
        sta dp
        ldx #1
        jsr RomCopyHigh
        lda #0
        sta ucount
        sta ucount+1
        sta uptr
        sta uptr+1
ResetBoard                      ; the beginning of the level
        ldx #0
rb1     lda #0
        sta OBJ,x
        sta SEEN,x
        lda #$80
        sta BLK,x
        lda #1
        sta KIND,x
        lda #$ff
        sta MV,x
        inx
        bne rb1
        stx spn
        stx an
        stx won
        stx dead
        stx moves
        stx moves+1
        ldy #0
        ldx #20
rb2     lda #17
        sta cnt
rb3     lda LBUF,y
        sta T0,x
        sty t1
        tay
        lda TKINDS,y
        ldy t1
        sta KIND,x
        cmp #1
        bcc rb0
        cmp #5
        bcc rb5
        cmp #9
        beq rb4
        cmp #10
        beq rb4
rb0     lda #0
        dta $2c
rb4     lda #1
        sta BLK,x
        lda KIND,x
        cmp #5
        bcc rb5
        cmp #14
        bcs rb5
        stx t2
        ldx spn
        sta SPK,x
        lda t2
        sta SPC,x
        inc spn
        ldx t2
rb5     inx
        iny
        dec cnt
        bne rb3
        inx
        inx
        cpy #187
        bne rb2
        jsr MakeLive
        lda #0
        sta prevok
        lda LBUF+209
        sta hole
        lda LBUF+210
        sta hole+1
        lda #1
        sta on
        sta on+1
        sta fresh
        ldy #0
rb6     lda LBUF+211,y
        beq rb8
        tax
        iny
        lda LBUF+211,y
        iny
        sty t3
        cmp #8
        bcc rb7
        pha                     ; + 8: the machine under it is switched off
        ldy #0
        cpx hole
        beq rb10
        iny
rb10    lda #0
        sta on,y
        pla
        and #7
        ldy t3
rb7     sta OBJ,x
        jmp rb6
rb8     rts

RomCopyHigh                     ; the same as RomCopy, which is overwritten by the map
        lda #0
        sta NMIEN
        sei
        lda $d301
        and #$fe
        sta $d301
        ldy #0
rh1     lda (gp),y
        sta (dp),y
        iny
        bne rh1
        inc gp+1
        inc dp+1
        dex
        bne rh1
        lda $d301
        ora #1
        sta $d301
        cli
        lda #$c0
        sta NMIEN
        rts

; ---- a turn: A = direction ------------------------------------------------
Turn    sta tdir
        sta facing
        lda fresh
        sta t4
        pha
        jsr Snapshot
        lda tdir
        jsr Tick
        lda fresh
        ora changed
        sta changed
        lda #0
        sta fresh
tu1     jsr ShowTick
        lda #1
        sta cont
        lda won
        bne tu2
        lda again
        beq tu2
        lda changed
        beq tu2
        lda #$ff
        jsr Tick
        jmp tu1
tu2     pla
        jmp PushUndo

; ---- one tick: A = direction or $ff ---------------------------------------
Tick    sta tdir
        ldx #0
        stx again
        stx changed
        stx mcnt
        stx kcnt
        stx ev
        stx opn
        stx runs
        ldx tdir
        bmi tk_enemy
        lda offs,x
        sta dirx
        ldx #0                  ; every spy pushes the row of things before her
tk2     cpx pln
        beq tk_enemy
        ldy PL,x
        lda #0
        sta t2
tk3     lda OBJ,y
        beq tk5
        cmp #5
        bcs tk4
        sta t1
        lda MV,y
        bpl tk5
        lda tdir
        sta MV,y
        sty t2
        stx t3
        ldx opn
        tya
        sta OL,x
        inc opn
        ldx t3
        clc
        adc dirx
        tay
        jmp tk3
tk4     bne tk5                 ; a door: is the last thing a key?
        lda t2
        beq tk5
        lda t1
        cmp #3
        bne tk5
        lda #6
        sta OBJ,y
        stx t3
        ldx t2
        lda #0
        sta OBJ,x
        lda #$ff
        sta MV,x
        lda tdir
        sta t4
        lda #3
        jsr Mover
        lda ev
        ora #4
        sta ev
        sta again
        sta changed
        ldx t3
tk5     inx
        bne tk2

tk_enemy
        lda #0                  ; aliens run at a spy they have seen
        sta t4
te1     ldx t4
        lda offs,x
        sta dirx
        lda seenbit,x
        sta bit_
        ldx #0
te2     cpx enn
        beq te4
        lda EN,x
        sta cell
        clc
        adc dirx
        tay
        lda SEEN,y
        and bit_
        beq te3
        lda BLK,y
        bne te3
        lda OBJ,y
        cmp #2
        bcs te3
        lda SEEN,y
        eor bit_
        sta SEEN,y
        lda t4
        ldy cell
        sta MV,y
        lda #1
        sta again
        sta runs
te3     inx
        bne te2
te4     inc t4
        lda t4
        cmp #4
        bne te1

        lda #0                  ; and catch her
        sta t4
tc1     ldx t4
        lda offs,x
        sta dirx
        ldx #0
tc2     cpx enn
        beq tc4
        ldy EN,x
        lda OBJ,y
        cmp #4
        bne tc3
        lda MV,y
        cmp t4
        bne tc3
        sty cell
        tya
        clc
        adc dirx
        tay
        lda OBJ,y
        cmp #1
        bne tc3
        lda #4
        sta OBJ,y
        lda #$ff
        sta MV,y
        stx t3
        ldx kcnt
        cpx #4
        bcs tc5
        tya
        sta KC,x
        inc kcnt
tc5     ldx cell
        lda #0
        sta OBJ,x
        lda #$ff
        sta MV,x
        lda #4
        jsr Mover
        lda ev
        ora #128
        sta ev
        sta again
        sta changed
        ldx t3
tc3     inx
        bne tc2
tc4     inc t4
        lda t4
        cmp #4
        bne tc1

        lda an                  ; a copy grows, or two things vanish
        beq tk_move
        inc again
        inc changed
        cmp #1
        bne tn1
        lda an_s
        cmp #4
        bne tn2
        ldx an_pad
        ldy hole,x
        lda an_obj
        sta OBJ,y
        lda #$ff
        sta MV,y
        bne tn3
tn1     lda an_s
        cmp #5
        bne tn2
tn3     lda #0
        sta an
        beq tk_move
tn2     inc an_s

tk_move lda runs                ; all in one direction: any order will do
        beq tm4
        ldx #0                  ; list of all that want to move, column by column
        stx opn
        lda #20
        sta t1
tm1     ldy t1
        ldx #11
tm2     lda MV,y
        bmi tm3
        stx t2
        ldx opn
        tya
        sta OL,x
        inc opn
        ldx t2
tm3     tya
        clc
        adc #19
        tay
        dex
        bne tm2
        inc t1
        lda t1
        cmp #37
        bne tm1
tm4     lda #0
        sta more
        tax
tm5     cpx opn
        beq tm8
        ldy OL,x
        beq tm7
        stx t3
        lda MV,y
        bmi tm7
        sta t4
        sty cell
        tax
        tya
        clc
        adc offs,x
        tay
        ldx t3
        lda OBJ,y
        ora BLK,y
        bne tm7
        lda #0
        sta OL,x
        ldx cell
        lda OBJ,x
        sta OBJ,y
        pha
        lda #0
        sta OBJ,x
        lda #$ff
        sta MV,x
        pla
        jsr Mover
        lda #1
        sta more
        sta changed
        ldx t3
tm7     inx
        bne tm5
tm8     lda more
        bne tm4
        tax                     ; what could not move does not want to any more
tm9     cpx opn
        beq tm11
        ldy OL,x
        beq tm10
        lda #$ff
        sta MV,y
tm10    inx
        bne tm9
tm11

; ---- after the movement ----
        lda #0
tg1     sta t1                  ; 0 = A, 1 = B
        ldx #0
        stx up_
        stx down_
tg2     cpx spn
        beq tg4
        lda SPK,x
        sec
        sbc t1
        cmp #7
        bne tg3
        ldy SPC,x
        jsr IsThing
        bcc tg_up
        inc down_
        bne tg3
tg_up   inc up_
tg3     inx
        bne tg2
tg4     ldx #0
tg5     cpx spn
        beq tg8
        lda SPK,x
        sec
        sbc t1
        cmp #9
        bne tg7
        ldy SPC,x
        lda down_
        bne tg6
        lda up_
        beq tg7
        jsr IsThing
        bcs tg7
        lda #1
        bne tg9
tg6     lda #0
tg9     cmp BLK,y
        beq tg7
        sta BLK,y
        lda ev
        ora #8
        sta ev
        sta changed
tg7     inx
        bne tg5
tg8     lda t1
        eor #1
        bne tg1

        lda ev                  ; a door opens all doors beside it
        and #4
        beq tk_look
td1     ldx #0
        stx more
td2     lda OBJ,x
        cmp #6
        bne td5
        ldy #3
td3     txa
        clc
        adc offs,y
        sty t1
        tay
        lda OBJ,y
        cmp #5
        bne td4
        lda #6
        sta OBJ,y
        sta more
td4     ldy t1
        dey
        bpl td3
td5     inx
        bne td2
        lda more
        bne td1
td6     lda OBJ,x
        cmp #6
        bne td7
        lda #0
        sta OBJ,x
td7     inx
        bne td6

tk_look jsr Scan
        jsr Look
        ldx #0                  ; an alien that sees her goes on
tl1     cpx enn
        beq tl4
        ldy #3
tl2     lda EN,x
        clc
        adc offs,y
        sty t1
        tay
        lda SEEN,y
        ldy t1
        and seenbit,y
        beq tl3
        sta again
tl3     dey
        bpl tl2
        inx
        bne tl1
tl4
        lda hole                ; the quantum machines
        beq tl5
        lda hole+1
        bne tl6
tl5     jmp tk_win
tl6
        lda on
        and on+1
        beq tk_reset
        ldy hole
        lda OBJ,y
        sta t1
        jsr IsThing
        lda #0
        rol
        sta t3
        ldy hole+1
        lda OBJ,y
        sta t2
        jsr IsThing
        lda t3
        rol
        beq tk_reset
        cmp #3
        beq tq3
        ldy t2                  ; 1: only on B, 2: only on A
        ldx #0
        cmp #1
        beq tq2
        ldy t1
        inx
tq2     stx an_pad
        sty an_obj
        lda #16
        ldy #1
        bne tq4
tq3     lda t1
        cmp t2
        bne tk_reset
        ldy hole
        lda #0
        sta OBJ,y
        ldy hole+1
        sta OBJ,y
        jsr Scan
        jsr Look
        lda #32
        ldy #2
tq4     sty an
        ora ev
        sta ev
        sta again
        sta changed
        lda #1
        sta an_s
        lda #0
        sta on
        sta on+1
tk_reset
        ldx #1
tr1     lda on,x
        bne tr3
        lda an
        cmp #2
        beq tr3
        cmp #1
        bne tr2
        cpx an_pad
        beq tr3
tr2     ldy hole,x
        jsr IsThing
        bcs tr3
        lda #1
        sta on,x
        sta changed
tr3     dex
        bpl tr1
tk_win  ldx #0
tw1     cpx pln
        beq tw3
        ldy PL,x
        lda KIND,y
        and #31
        cmp #11
        bcc tw2
        cmp #14
        bcs tw2
        lda #1
        sta won
tw2     inx
        bne tw1
tw3     rts

IsThing                         ; carry: something stands on field Y
        lda OBJ,y
        beq it1
        cmp #5
        bcs it1
        sec
        rts
it1     clc
        rts

Mover                           ; remember for the picture: X from, t4 direction, A thing
        stx t1
        ldx mcnt
        cpx #MAXMOVE
        bcs mo1
        sta MO,x
        cmp #1
        beq mo2
        cmp #4
        bne mo3
        lda #64
        dta $2c
mo3     lda #2
        dta $2c
mo2     lda #1
        ora ev
        sta ev
        lda t1
        sta MF,x
        lda t4
        sta MD,x
        inc mcnt
mo1     rts

Scan                            ; where are spies and aliens?
        ldy #0
        sty pln
        sty enn
        sty livi
        lda livn
        sta t4
sc1     ldy livi
        ldx LIVE,y
        lda OBJ,x
        beq sc3
        cmp #1
        bne sc2
        ldy pln
        txa
        sta PL,y
        inc pln
        bne sc3
sc2     cmp #4
        bne sc3
        ldy enn
        txa
        sta EN,y
        inc enn
sc3     inc livi
        dec t4
        bne sc1
        rts

Look                            ; what the spies can be seen from
        lda enn
        beq lo7                 ; nobody looks
        ldx #63
        lda #0
lo1     sta SEEN,x
        sta SEEN+64,x
        sta SEEN+128,x
        sta SEEN+192,x
        dex
        bpl lo1
        inx
lo2     cpx pln
        beq lo7
        ldy PL,x
        lda #3
        sta SEEN,y
        stx t1
        ldx #3
lo3     lda offs,x
        sta dirx
        lda seenbit,x
        sta bit_
        ldy t1
        lda PL,y
lo4     clc
        adc dirx
        tay
        lda BLK,y
        bne lo6
        lda OBJ,y
        cmp #4
        bcs lo6
        lda SEEN,y
        ora bit_
        sta SEEN,y
        tya
        jmp lo4
lo6     dex
        bpl lo3
        ldx t1
        inx
        bne lo2
lo7     rts

; ---- undo -----------------------------------------------------------------
Pack                            ; field X -> A: thing, 8 closed gate, 16 machine ready
        lda BLK,x
        and #1
        asl
        asl
        asl
        ora OBJ,x
        cpx hole
        bne pa1
        ldy on
        beq pa1
        ora #16
pa1     cpx hole+1
        bne pa2
        ldy on+1
        beq pa2
        ora #16
pa2     rts

Snapshot                        ; things of all fields, everything of the special ones
        lda prevok
        bne sn3
        ldx #51
sn1     lda OBJ+20,x
        sta PREV+20,x
        lda OBJ+72,x
        sta PREV+72,x
        lda OBJ+124,x
        sta PREV+124,x
        lda OBJ+176,x
        sta PREV+176,x
        dex
        bpl sn1
        ldy spn
        beq sn3
sn2     ldx SPC-1,y
        sty t1
        jsr Pack
        ldy t1
        sta SPREV-1,y
        dey
        bne sn2
sn3     rts

PushByte                        ; A into the ring; keeps X
        pha
        lda uptr
        sta tp
        lda uptr+1
        clc
        adc #>UNDO
        sta tp+1
        pla
        ldy #0
        sta (tp),y
        inc uptr
        bne pb1
        lda uptr+1
        clc
        adc #1
        and #15
        sta uptr+1
pb1     lda ucount+1
        cmp #16
        beq pb2
        inc ucount
        bne pb2
        inc ucount+1
pb2     rts
PopByte
        lda uptr
        bne po1
        lda uptr+1
        sec
        sbc #1
        and #15
        sta uptr+1
po1     dec uptr
        lda uptr
        sta tp
        lda uptr+1
        clc
        adc #>UNDO
        sta tp+1
        lda ucount
        bne po2
        dec ucount+1
po2     dec ucount
        ldy #0
        lda (tp),y
        rts

PushUndo                        ; A = fresh flag before the turn
        sta wrow
        lda #0
        sta cnt
        sta t2
pu5     ldy t2                  ; the special fields
        cpy spn
        beq pu7
        ldx SPC,y
        jsr Pack
        ldy t2
        cmp SPREV,y
        beq pu6
        txa
        jsr PushByte
        ldy t2
        lda SPREV,y
        jsr PushByte
        inc cnt
        lda OBJ,x               ; done, not again below
        sta PREV,x
        jsr Pack
        ldy t2
        sta SPREV,y
pu6     inc t2
        bne pu5
pu7     ldy livn
pu1     dey
        ldx LIVE,y
        lda OBJ,x
        cmp PREV,x
        bne pu2
        tya
        bne pu1
        beq pu8
pu2     sty t2
        txa
        jsr PushByte
        lda PREV,x
        jsr PushByte
        lda OBJ,x
        sta PREV,x
        inc cnt
        ldy t2
        bne pu1
pu8     lda #1
        sta prevok
        lda cnt
        beq pu3
        jsr PushByte
        lda wrow
        jsr PushByte
        inc moves
        bne pu4
        inc moves+1
pu4     lda moves+1             ; 999 at most
        cmp #>1000
        bcc pu3
        lda moves
        cmp #<1000
        bcc pu3
        dec moves
pu3     rts

UndoTurn                        ; carry clear: nothing left
        lda ucount
        ora ucount+1
        beq un9
        jsr PopByte
        sta fresh
        jsr PopByte
        sta cnt
        lda ucount+1            ; was a part of it overwritten?
        cmp #1
        bcs un0
        lda cnt
        cmp #128
        bcs un8
        asl
        beq un0
        cmp ucount
        beq un0
        bcc un0
un8     lda #0
        sta ucount
        sta ucount+1
un9     clc
        rts
un0     lda #0
        sta prevok
        jsr PopByte
        sta t1
        jsr PopByte
        tax
        lda t1
        and #7
        sta OBJ,x
        lda BLK,x
        bmi un1
        lda t1
        lsr
        lsr
        lsr
        and #1
        sta BLK,x
un1     lda t1
        lsr
        lsr
        lsr
        lsr
        cpx hole
        bne un2
        sta on
un2     cpx hole+1
        bne un3
        sta on+1
un3     dec cnt
        bne un0
        lda #0
        sta an
        sta won
        sta mcnt
        sta kcnt
        lda moves
        ora moves+1
        beq un5
        lda moves
        bne un4
        dec moves+1
un4     dec moves
un5     jsr Scan
        jsr Look
        lda fresh
        beq un7
        ldx #0
        txa
un6     sta SEEN,x
        inx
        bne un6
un7     sec
        rts

Restart                         ; the level again; can be undone too
        jsr Snapshot
        lda fresh
        pha
        jsr ResetBoard
        pla
        jsr PushUndo
        lda #0
        sta moves
        sta moves+1
        sta mcnt
        sta kcnt
        jmp Scan
