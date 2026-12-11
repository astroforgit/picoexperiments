; ------------------------------------------------------------ memory
; (overlay 0) a3 / a5 near blocks, a4 / a6 far blocks, far memcpy / memset
; (see mem.asm)

; a3(n): n bytes -> address (0: none)
o_a3    lda ar_at               ; arena A?
        clc
        adc ha
        sta t0
        lda ar_at+1
        adc ha+1
        sta t1
        lda t0
        cmp #<(ARENA_AN+1)
        lda t1
        sbc #>(ARENA_AN+1)
        bcs oa3_b
        clc
        lda ar_at
        adc #<ARENA_A
        sta hret
        lda ar_at+1
        adc #>ARENA_A
        sta hret+1
        lda t0
        sta ar_at
        lda t1
        sta ar_at+1
        inc ar_an
        rts
oa3_b   lda ar_bt               ; arena B (SEQBUF lent)
        clc
        adc ha
        sta t0
        lda ar_bt+1
        adc ha+1
        sta t1
        lda t0
        cmp #<(ARENA_BN+1)
        lda t1
        sbc #>(ARENA_BN+1)
        bcs oa3_n
        lda ar_sv
        bne oa3_1
        lda #1
        sta ar_sv
        jsr seq_sv
oa3_1   clc
        lda ar_bt
        adc #<ARENA_B
        sta hret
        lda ar_bt+1
        adc #>ARENA_B
        sta hret+1
        lda t0
        sta ar_bt
        lda t1
        sta ar_bt+1
        inc ar_bn
        rts
oa3_n   lda #0
        sta hret
        sta hret+1
        rts

; a5(p): free a near block (an arena is reset when its last block goes)
o_a5    lda ha+1
        cmp #>ARENA_A
        bcc oa5_b
        lda ar_an
        beq oa5_x
        dec ar_an
        bne oa5_x
        lda #0
        sta ar_at
        sta ar_at+1
oa5_x   rts
oa5_b   cmp #>ARENA_B
        bcc oa5_x
        cmp #>(ARENA_B+ARENA_BN)
        bcs oa5_x
        lda ar_bn
        beq oa5_x
        dec ar_bn
        bne oa5_x
        lda #0
        sta ar_bt
        sta ar_bt+1
        lda ar_sv
        beq oa5_x
        lda #0
        sta ar_sv
        lda #1
        jmp seq_cp

; a4(0, n): n bytes of far memory -> segment
o_a4    lda far_top
        sta hret
        lda far_top+1
        sta hret+1
        lda ha+2                ; segments: (n + 15) / 16
        clc
        adc #15
        sta t0
        lda ha+3
        adc #0
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        lsr
        ror t0
        sta t1
        clc
        lda far_top
        adc t0
        sta far_top
        lda far_top+1
        adc t1
        sta far_top+1
        inc far_n
        rts

; a6(seg): free far memory (all of it when the last block goes)
o_a6    lda far_n
        beq oa6_x
        dec far_n
        bne oa6_x
        lda #<(V_FAR >> 4)
        sta far_top
        lda #>(V_FAR >> 4)
        sta far_top+1
oa6_x   rts

; SEQBUF <-> V_SEQSV (A = 0: save, 1: back)
seq_sv  lda #0
seq_cp  sta t2
        lda #<V_SEQSV
        sta va0
        lda #>V_SEQSV
        sta va1
        lda #^V_SEQSV
        sta va2
        jsr vseek
        lda #<SEQBUF
        sta p1
        lda #>SEQBUF
        sta p1+1
        ldx #16
sq_p    ldy #0
sq_l    lda t2
        bne sq_b
        lda (p1),y
        sta (vp),y
        jmp sq_n
sq_b    lda (vp),y
        sta (p1),y
sq_n    iny
        bne sq_l
        inc p1+1
        inc vp+1
        dex
        bne sq_p
        rts

; memcpy / memset (fm_op 0 / 1) with a far pointer: VM arguments at ia
o_fmem  ldx ia
        lda fm_op
        beq *+5
        jmp ofm_s
        lda ES2+1,x             ; source far?
        ora ES3+1,x
        beq ofm_d
        lda ES2+1,x             ; far -> near
        sta ha
        lda ES3+1,x
        sta ha+1
        lda ES0+1,x
        sta ha+2
        lda ES1+1,x
        sta ha+3
        jsr ofm_c
        lda ES0,x
        sta p1
        lda ES1,x
        sta p1+1
ofm_r   jsr far_va
        jsr vseek
ofm_rl  lda cnt0
        ora cnt1
        beq ofm_x
        lda (vp),y
        sta (p1),y
        inc p1
        bne *+4
        inc p1+1
        jsr ofm_n
        jmp ofm_rl
ofm_x   rts
ofm_d   lda ES2,x               ; near -> far
        sta ha
        lda ES3,x
        sta ha+1
        lda ES0,x
        sta ha+2
        lda ES1,x
        sta ha+3
        jsr ofm_c
        lda ES0+1,x
        sta p1
        lda ES1+1,x
        sta p1+1
        jsr far_va
        jsr vseek
ofm_wl  lda cnt0
        ora cnt1
        beq ofm_x
        lda (p1),y
        sta (vp),y
        inc p1
        bne *+4
        inc p1+1
        jsr ofm_n
        jmp ofm_wl
ofm_s   lda ES2,x               ; memset far
        sta ha
        lda ES3,x
        sta ha+1
        lda ES0,x
        sta ha+2
        lda ES1,x
        sta ha+3
        lda ES0+1,x
        sta t2
        jsr ofm_c
        jsr far_va
        jsr vseek
ofm_sl  lda cnt0
        ora cnt1
        beq ofm_x
        lda t2
        sta (vp),y
        jsr ofm_n
        jmp ofm_sl
ofm_c   lda ES0+2,x             ; count
        sta cnt0
        lda ES1+2,x
        sta cnt1
        rts
; next window byte, count down
ofm_n   inc vp
        bne ofm_n1
        inc vp+1
        lda vp+1
        cmp #>(MEMW+$1000)
        bne ofm_n1
        jsr vnext
        ldy #0
ofm_n1  lda cnt0
        bne *+4
        dec cnt1
        dec cnt0
        rts
