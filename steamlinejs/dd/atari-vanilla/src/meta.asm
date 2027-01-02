; ------------------------------------------------------------------
; The metasprites of object $49 into the sprite table: replaces $F8B3. The
; frames were flattened by tools/meta.py, whose comment describes them.
; ------------------------------------------------------------------
        opt h-
        icl '../gen/ram-labels.asm'
        org $A000
        ins '../gen/meta-data.bin'
        org r:$BE00
        ert * <> META_BUILD
mp      = $08
mx      = $0A                   ; x - 4 - 128
my      = $0C                   ; $EC - y - 128
mflip   = $00
mpal    = $01
mcnt    = $02
mflat   = $03
        lda $9A,x
        asl
        tay
        lda $A000,y
        sta mp
        lda $A001,y
        sta mp+1
        lda ms_pose             ; $A2, or one that no picture has shown
        asl                     ; bit 7: mirrored
        tay
        lda #0
        ror
        sta mflat               ; $80 or 0
        lda (mp),y
        pha
        iny
        lda (mp),y
        sta mp+1
        pla
        sta mp
        txa
        lsr
        ror
        ror
        ror
        sta spr_ob              ; object * 32
        ; place on the screen
        lda $72,x
        clc
        adc $8A,x
        sta my
        lda $7A,x
        adc $92,x
        sta my+1
        lda my
        sec
        sbc $DD
        sta my
        lda my+1
        sbc $DE
        sta my+1
        bpl *+3
        rts                     ; deep in a pit: below the picture
        lda #<($EC-128)
        sec
        sbc my
        sta my
        lda #>($EC-128)
        sbc my+1
        sta my+1
        lda $5A,x
        sec
        sbc $DB
        sta mx
        lda $62,x
        sbc $DC
        sta mx+1
        lda mx
        clc
        adc $39
        sta mx
        bcc *+4
        inc mx+1
        lda mx
        sec
        sbc #132
        sta mx
        bcs *+4
        dec mx+1
        ; the second player has other colours
        lda #0
        cpx #1
        bne mb_p
        ldy $32
        bne mb_2
        ldy $4B
        cpy #$A0
        bne mb_p
mb_2    lda #2
mb_p    sta mpal
        ; first object of this build?
        lda $0503
        cmp #$FC
        bne mb_l
        ldy #0
        sty ol_n
mb_l    ldy ol_n
        cpy #8
        bcs mb_h
        txa
        sta ol_id,y
        inc ol_n
mb_h    lda #0
        sta ob_f2,x
        ; the windows for the players
        ldy #0
        lda mflat
        beq mb_w
        iny
mb_w    lda (mp),y
        clc
        adc mx
        sta ob_w1,x
        lda #0
        adc mx+1
        sta ob_h1,x
        iny
        iny
        lda (mp),y
        clc
        adc mx
        sta ob_w2,x
        lda #0
        adc mx+1
        sta ob_h2,x
        ldy #0
        lda mflat
        beq mb_f
        lda #$44                ; mirror the tile, swap the halves of a window
        ldy #$FF
mb_f    sta mflip
        sty mflat
        ldy #4
step    lda (mp),y
        jeq mb_end
        cmp #$FE
        jeq mb_if
        sta mcnt
        iny
        ldx $0503
tile    lda (mp),y
        eor mflat
        iny
        clc
        adc mx
        sta $0203,x
        lda #0
        adc mx+1
        bne t_off
        lda (mp),y
        clc
        adc my
        sta $0200,x
        lda #0
        adc my+1
        bne t_off
        lda $0200,x
        cmp #$C2
        bcs t_off
        iny
        lda (mp),y
        sta $0201,x
        iny
        lda (mp),y
        iny
        eor mflip
        clc
        adc mpal
        sta $0202,x
        and #$18
        cmp #$08                ; class 2 or 3
        bne t_1
        ldx $49
        sta ob_f2,x
        ldx $0503
t_1     lda spr_ob
        sta SPOBJ,x
        txa
        sec
        sbc #4
        sta $0503
        tax
        cmp #4
        beq mb_end
t_nx    dec mcnt
        bne tile_n
        beq step_n
t_off   iny
        iny
        iny
        lda #$F8
        sta $0200,x
        bne t_nx
tile_n  cpy #128                ; keep the index small
        bcc tile
        jsr rebase
        beq tile
step_n  cpy #128
        jcc step
        jsr rebase
        jeq step
mb_if   ldx $49
        lda $D2,x
        and #$3F
        iny
        cmp (mp),y
        beq mb_is
        iny
        lda (mp),y
        pha
        iny
        lda (mp),y
        sta mp+1
        pla
        sta mp
        ldy #0
        jeq step
mb_is   iny
        iny
        iny
        jne step
mb_end  rts
rebase  tya
        clc
        adc mp
        sta mp
        bcc *+4
        inc mp+1
        ldy #0
        rts
        .print 'meta code end ', *
        ert * > $BFE0
