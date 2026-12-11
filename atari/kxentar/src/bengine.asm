; ------------------------------------------------------------ battle engine
; (overlay 1) The PC's real-time battle loop, host 9e (kx.exe 1634) and its
; helpers, translated from x86:  f_16fe (one tick for every actor), f_1837
; (one actor's state machine), f_1a05 / f_1a5b (an attack), host a0 (damage),
; f_1c06 (party gauge), f_1c63 / f_2028 (enemy wait, spells), f_1ea4
; (animation), f_1b6a / f_1bdd (targets), f_1ee9 (spell target), host e3
; (spell auras), e4 (run away), f_1412 (panel updates), f_0f6f (gauge).
; Actor flags (word +0): 1 attacking, 2 casting, 4 done, $40 hit, $800 run
; away, $1000 dying, $2000 gone, $4000 dead.  Party records (G+442 + $38 n):
; +$0C y, +$0E flags, +$11 gauge, +$12 gauge needed, +$13 status, +$14 aim.
; AI data (13BC..13C2): +$35 hurt frame, +$36 block frame, +$37 dodge frame,
; +$38 / $3C / $40 / $48 animations, +$39 flags, +$5C spell chance.
; (zero page bs / bd / tg: equ.asm)

bt_tm   = ovar+80               ; 4: timer (h_19 / h_1a)
bt_si   = ovar+84               ; 9e result so far
bt_di   = ovar+85               ; word: menu key
bt_q    = ovar+87               ; word: party record of bs (0: an enemy)
bt_tb   = ovar+89               ; animation table
bt_k    = ovar+90
bt_v    = ovar+91
bt_c    = ovar+92
bt_n    = ovar+93               ; f_16fe: enemies that moved
bt_f    = ovar+94               ; word: f_16fe's si (flags of the party)
bt_b6   = ovar+96               ; word: f_1a5b bp-6
bt_sh   = ovar+98               ;       bp-8
bt_dm   = ovar+99               ; word: damage (bp-2)
bt_mn   = ovar+101              ; word: least damage (bp-4)
bt_u    = ovar+103              ; word: f_1412 flags
bt_hp   = ovar+105              ; word: f_2028 HP
bt_mx   = ovar+107              ; word: f_2028 max HP
bt_ep   = ovar+109              ; word: f_16fe enemy
bt_ei   = ovar+111              ;       its index

; ------------------------------------------------------------ 9e
o_9e    lda #<bt_tm
        sta ha
        lda #>bt_tm
        sta ha+1
        lda G_BASE+$804
        sta ha+2
        lda G_BASE+$805
        sta ha+3
        jsr rcall
        dta a(h_19)
bt9_0   lda #0
        sta bt_si
bt9_l   jsr rcall
        dta a(h_68)
        lda G_BASE+$1382
        ora G_BASE+$1383
        beq *+5
        jsr bt_upd
        lda bt_si
        cmp #1
        bne *+5
        jmp bt9_t
        lda #0
        sta bt_di
        sta bt_di+1
        jsr bt_213e
        bne bt9_m
        lda #<(G_BASE+$df8)     ; the command bar
        sta ha
        lda #>(G_BASE+$df8)
        sta ha+1
        lda #$43
        sta ha+2
        lda #0
        sta ha+3
        lda G_BASE+$133e
        sta ha+4
        lda G_BASE+$133f
        sta ha+5
        lda #$fe
        sta ha+6
        lda #$ff
        sta ha+7
        lda G_BASE+$133a
        sta ha+8
        lda G_BASE+$133b
        sta ha+9
        jsr rcall
        dta a(h_6a)
        lda hret
        sta bt_di
        lda hret+1
        sta bt_di+1
bt9_m   lda G_BASE+$132a
        sta G_BASE+$133a
        lda G_BASE+$132b
        sta G_BASE+$133b
        lda bt_di               ; a command chosen (key & $110, item > 0)
        and #$10
        bne bt9_s
        lda bt_di+1
        and #1
        beq bt9_r
bt9_s   lda G_BASE+$132b
        bmi bt9_r
        ora G_BASE+$132a
        beq bt9_r
        lda G_BASE+$132a
        clc
        adc #9
        sta bt_si
        jmp bt9_e
bt9_r   lda G_BASE+$1496        ; Esc (key & $260): run away
        bmi *+6
        cmp #2
        bcs bt9_t
        lda bt_di
        and #$60
        bne *+9
        lda bt_di+1
        and #2
        beq bt9_t
        lda G_BASE+$149f
        bne bt9_t
        jsr o_e4
bt9_t   lda #<bt_tm
        sta ha
        lda #>bt_tm
        sta ha+1
        jsr rcall
        dta a(h_1a)
        lda hret
        bne *+5
        jmp bt9_l
        jsr bt_tick
        sta bt_si
        lda #1
        sta ha
        lda #0
        sta ha+1
        jsr o_da
        jsr o_9d
        lda bt_si
        cmp #2
        bcs *+5
        jmp bt9_l               ; 0, 1
        cmp #3
        beq bt9_e
        cmp #4
        beq bt9_e
        jsr o_e2
        jsr o_9d
bt9_e   lda bt_si
        cmp #4
        bne bt9_x
        jsr bt_1ee9
        beq bt9_x
        lda #0
        sta G_BASE+$13d6
        sta G_BASE+$13d7
        jmp bt9_0
bt9_x   lda bt_si
        sta hret
        lda #0
        sta hret+1
        rts

; f_1412: the panel parts flagged in G+1382 (the PC leaves them for 9d to
; clear; here they are cleared when drawn, except $80 and $C000)
bt_upd  lda G_BASE+$1382
        sta bt_u
        lda G_BASE+$1383
        sta bt_u+1
        lda G_BASE+$1382
        and #$80
        sta G_BASE+$1382
        lda G_BASE+$1383
        and #$c0
        sta G_BASE+$1383
        lda bt_u                ; 1 / 2 / 4: HP bars (84), 8: Luna's MP (85)
        lsr
        bcc btu_a
        lda #<(G_BASE+$442)
        jsr btu_84
btu_a   lda bt_u
        and #2
        beq btu_b
        lda #<(G_BASE+$47a)
        jsr btu_84
btu_b   lda bt_u
        and #4
        beq btu_c
        lda #<(G_BASE+$4b2)
        jsr btu_84
btu_c   lda bt_u
        and #8
        beq btu_1
        lda #<(G_BASE+$4b2)
        sta ha
        lda #>(G_BASE+$4b2)
        sta ha+1
        jsr rcall
        dta a(h_85)
btu_1   lda bt_u                ; $10 / $20: gauges
        and #$10
        beq btu_2
        lda #<(G_BASE+$442)
        ldx #>(G_BASE+$442)
        jsr bt_gauge
btu_2   lda bt_u
        and #$20
        beq btu_3
        lda #<(G_BASE+$47a)
        ldx #>(G_BASE+$47a)
        jsr bt_gauge
btu_3   lda bt_u+1              ; $3F00: enemy bars
        and #$3f
        beq btu_x
        sta ha+1
        jmp o_9f
btu_x   rts

; f_0f6f(record A / X): the 8-step gauge at (0x78 + 8 i, y + 4)
bt_gauge
        sta p2
        stx p2+1
        ldy #$0e
        lda (p2),y
        and #4
        bne btg_x
        lda (p2),y
        bpl btg_x
        lda #$ff
        sta G_BASE+$132a
        sta G_BASE+$132b
        lda p2
        sta bt_q
        lda p2+1
        sta bt_q+1
        lda #1
        sta bt_k
btg_l   lda bt_q
        sta p2
        lda bt_q+1
        sta p2+1
        ldx #2
        ldy #$12
        lda (p2),y
        cmp bt_k
        bcc btg_c
        ldx #3
        ldy #$11
        lda (p2),y
        cmp bt_k
        bcc btg_c
        ldx #6
btg_c   stx ha+8
        lda #0
        sta ha+9
        sta ha+1
        sta ha+5
        sta ha+7
        lda bt_k
        asl
        asl
        asl
        clc
        adc #$70
        sta ha
        ldy #$0c
        lda (p2),y
        clc
        adc #4
        sta ha+2
        iny
        lda (p2),y
        adc #0
        sta ha+3
        lda #6
        sta ha+4
        lda #8
        sta ha+6
        jsr h_42
        inc bt_k
        lda bt_k
        cmp #9
        bne btg_l
btg_x   rts

; ------------------------------------------------------------ f_16fe
; one tick: A = 0 go on, 1 someone is dying, 2 (137C = $2F), 3 (137C = $36
; and a hit enemy), 4 a spell is ready (13D6), 5 all enemies gone, 6 the
; party gone, 7 / 8 / 9 Desmond / Rolf / Luna dead
bt_tick lda #<(G_BASE+$442)
        ldx #>(G_BASE+$442)
        ldy #0
        jsr bt_one
        ldy #1
        lda (bs),y
        sta bt_f+1
        dey
        lda (bs),y
        sta bt_f
        lda bt_f+1
        and #$40
        beq *+5
        lda #7
        rts
        lda bt_f+1
        and #$10
        bne btt_1
        lda G_BASE+$10c         ; Rolf
        beq btt_l
        lda #<(G_BASE+$47a)
        ldx #>(G_BASE+$47a)
        ldy #2
        jsr bt_one
        ldy #1
        lda (bs),y
        and #$40
        beq *+5
        lda #8
        rts
        lda (bs),y
        and #$10
        bne btt_1
        jsr bt_fand
btt_l   lda G_BASE+$133         ; Luna
        beq btt_e
        lda #<(G_BASE+$4b2)
        ldx #>(G_BASE+$4b2)
        ldy #4
        jsr bt_one
        ldy #1
        lda (bs),y
        and #$40
        beq *+5
        lda #9
        rts
        lda (bs),y
        and #$10
        beq btt_2
btt_1   lda #1
        rts
btt_2   lda (bs),y
        and #$20
        beq btt_3
        ldy #$29
        lda (bs),y
        beq btt_3
        lda #0
        sta (bs),y
        lda G_BASE+$1382
        ora #$80
        sta G_BASE+$1382
btt_3   jsr bt_fand
btt_e   lda bt_f+1
        and #$20
        beq *+5
        lda #6
        rts
        lda G_BASE+$13d6
        ora G_BASE+$13d7
        bne btt_4
        lda #0                  ; the enemies
        sta bt_n
        sta bt_ei
        lda G_BASE+$13b2
        sta bt_ep
        lda G_BASE+$13b3
        sta bt_ep+1
bte_l   lda bt_ep
        sta bs
        lda bt_ep+1
        sta bs+1
        ldy #1
        lda (bs),y
        and #$e0
        beq bte_1
        ldy #4
        lda #$ff
        sta (bs),y
        jmp bte_n
bte_1   lda #0
        sta bt_q
        sta bt_q+1
        lda G_BASE+$13c2
        sta bd
        lda G_BASE+$13c3
        sta bd+1
        jsr bt_act
        inc bt_n
        lda G_BASE+$13d6
        ora G_BASE+$13d7
        beq bte_2
btt_4   lda #4
        rts
bte_2   lda G_BASE+$137c
        cmp #$36
        bne bte_n
        lda G_BASE+$137d
        bne bte_n
        lda bt_ep
        sta bs
        lda bt_ep+1
        sta bs+1
        ldy #$29
        lda (bs),y
        cmp #5
        bcc bte_n
        lda G_BASE+$149f
        bne bte_n
        lda #3
        rts
bte_n   clc
        lda bt_ep
        adc #$30
        sta bt_ep
        bcc *+5
        inc bt_ep+1
        inc bt_ei
        lda bt_ei
        cmp #6
        bne bte_l
        lda bt_n
        bne *+5
        lda #5
        rts
        jsr o_e3
        lda hret
        beq *+5
        jsr o_9d
        lda G_BASE+$137c
        cmp #$2f
        bne btt_0
        lda G_BASE+$137d
        bne btt_0
        lda #2
        rts
btt_0   lda #0
        rts
; bt_f &= flags of bs
bt_fand ldy #0
        lda (bs),y
        and bt_f
        sta bt_f
        iny
        lda (bs),y
        and bt_f+1
        sta bt_f+1
        rts
; f_1837 for party member Y / 2 (record A / X, actor G+13B4 + Y, AI data
; G+13BC + Y)
bt_one  sta bt_q
        stx bt_q+1
        lda G_BASE+$13b4,y
        sta bs
        lda G_BASE+$13b5,y
        sta bs+1
        lda G_BASE+$13bc,y
        sta bd
        lda G_BASE+$13bd,y
        sta bd+1
        jsr bt_act
        rts

; ------------------------------------------------------------ f_1837
; actor bs (AI data bd, party record bt_q or 0)
bt_act  ldy #1
        lda (bs),y
        and #$20
        beq *+3
        rts
        lda (bs),y
        and #$10
        beq bta_1
        ldy #$25                ; dying
        lda (bs),y
        sec
        sbc #1
        sta (bs),y
        beq *+3
        rts
        ldy #$0d
        sta (bs),y
        ldy #1
        lda (bs),y
        and #$ef
        ora #$40
        sta (bs),y
bta_ff  ldy #4
        lda #$ff
        sta (bs),y
        rts
bta_1   ldy #$19                ; HP <= 0: dying
        lda (bs),y
        bmi bta_2
        dey
        ora (bs),y
        bne bta_3
bta_2   ldy #1
        lda (bs),y
        ora #$10
        sta (bs),y
        ldy #$25
        lda #6
        sta (bs),y
bta_hu  ldy #$35
        lda (bd),y
        ldy #4
        sta (bs),y
        rts
bta_3   ldy #6                  ; speed: +6 += +$11 until G+13B0
        lda (bs),y
        ldy #$11
        clc
        adc (bs),y
        sta t0
        lda #0
        adc #0
        sta t1
        lda t0
        cmp G_BASE+$13b0
        lda t1
        sbc G_BASE+$13b1
        bcs bta_4
        lda t0
        ldy #6
        sta (bs),y
        rts
bta_4   lda t0
        sec
        sbc G_BASE+$13b0
        ldy #6
        sta (bs),y
        ldy #0
        lda (bs),y
        and #4
        beq bta_5
        lda bt_q                ; done: the gauge empties
        ora bt_q+1
        beq bta_4a
        lda bt_q
        sta p2
        lda bt_q+1
        sta p2+1
        ldy #$11
        lda #0
        sta (p2),y
bta_4a  jsr bt_1ddd
        ldy #0
        lda (bs),y
        and #$fb
        sta (bs),y
        jmp bta_st
bta_5   lda (bs),y
        and #$40
        beq bta_6
        ldy #$24                ; hit: wait
        lda (bs),y
        sec
        sbc #1
        sta (bs),y
        bne bta_hu
        ldy #0
        lda (bs),y
        and #$bf
        sta (bs),y
bta_st  ldy #$0a
        lda #7
        sta (bs),y
        lda #7
        ldx #$40
        jmp bt_anim
bta_6   ldy #$27                ; the number shown: count down
        lda (bs),y
        beq bta_7
        sec
        sbc #1
        sta (bs),y
        bne bta_7
        ldy #$0d
        sta (bs),y
bta_7   ldy #1
        lda (bs),y
        and #8
        beq bta_8
        ldy #$29                ; running away
        lda (bs),y
        clc
        adc #1
        sta (bs),y
        lda #1
        ldx #$38
        jsr bt_anim
        ldy #2
        lda (bs),y
        clc
        adc #1
        sta (bs),y
        cmp #$24
        bcs *+3
        rts
        ldy #1
        lda (bs),y
        ora #$20
        sta (bs),y
        jmp bta_ff
bta_8   lda G_BASE+$149f
        cmp #1
        bne bta_9
        lda bt_q
        ora bt_q+1
        beq bta_9
        ldy #1
        lda (bs),y
        ora #8
        sta (bs),y
        ldy #7
        lda (bs),y
        cmp #8
        beq *+3
        rts
        inc G_BASE+$149f
        rts
bta_9   ldy #0
        lda (bs),y
        and #2
        beq bta_10
        ldy #$2a                ; casting
        lda (bs),y
        bne bta_9a
        lda #1
        ldx #$7f
        bne bta_9b
bta_9a  lda #3
        ldx #$3c
bta_9b  jsr bt_anim
        ldy #$26
        lda (bs),y
        sec
        sbc #1
        sta (bs),y
        beq *+3
        rts
        ldy #0
        lda (bs),y
        and #$fd
        ora #4
        sta (bs),y
        lda bs
        sta G_BASE+$13d6
        lda bs+1
        sta G_BASE+$13d7
        rts
bta_10  lda (bs),y
        and #1
        beq bta_11
        lda #7                  ; attacking
        ldx #$48
        jsr bt_anim
        ldy #$0a
        lda (bs),y
        cmp #7
        bcs bta_10a
        clc
        adc #$49
        tay
        lda (bd),y
        cmp #$ff
        beq bta_10a
        rts
bta_10a jsr bt_atk
        ldy #0
        lda (bs),y
        and #$fe
        ora #4
        sta (bs),y
        rts
bta_11  lda #7                  ; waiting
        ldx #$40
        jsr bt_anim
        lda bt_q
        ora bt_q+1
        beq bta_12
        ldy #7
        lda (bs),y
        cmp #8
        bne *+3
        rts
        jsr bt_1c06
        bne bta_go
        rts
bta_12  jsr bt_1c63
        bne *+3
        rts
        jsr bt_2028
        beq bta_go
        rts
bta_go  ldy #0
        lda (bs),y
        ora #1
        sta (bs),y
        ldy #$0a
        lda #0
        sta (bs),y
        rts

; f_1ddd: G+1382 |= $10 << (number - 6) for the party
bt_1ddd ldy #7
        lda (bs),y
        sec
        sbc #6
        bcc b1d_x
        tax
        lda #$10
        cpx #0
        beq *+6
        asl
        dex
        bne *-2
        ora G_BASE+$1382
        sta G_BASE+$1382
b1d_x   rts

; f_1ea4(limit A, table X): next animation frame of bs
bt_anim stx bt_tb
        sta t0
        ldy #$0a
        lda (bs),y
        clc
        adc #1
        cmp t0
        beq ban_1
        bcc ban_1
        lda #0
ban_1   sta (bs),y
        ldx bt_tb
        cpx #$7f
        bne ban_2
        ldy #8
        clc
        adc (bs),y
        jmp ban_s
ban_2   clc
        adc bt_tb
        tay
        lda (bd),y
        cmp #$ff
        bne ban_s
        ldy #$0a
        lda #0
        sta (bs),y
        ldy bt_tb
        lda (bd),y
ban_s   ldy #4
        sta (bs),y
        rts

; f_1c06: the party gauge; NE = full (attack)
bt_1c06 lda bt_q
        sta p2
        lda bt_q+1
        sta p2+1
        ldy #$11
        lda (p2),y
        clc
        adc #1
        cmp #9
        bcc *+4
        lda #8
        sta (p2),y
        sta bt_c
        ldy #$0b
        sta (bs),y
        lda p2
        ldx p2+1
        jsr bt_gauge
        lda bt_q
        sta p2
        lda bt_q+1
        sta p2+1
        ldy #$13
        lda (p2),y
        cmp #5
        beq b1c_0
        ldy #$12
        lda bt_c
        cmp (p2),y
        bcc b1c_0
        jsr bt_213e
        bne b1c_0
        lda #1
        rts
b1c_0   lda #0
        rts

; f_1c63: an enemy's wait; NE = act
bt_1c63 ldy #$0b
        lda (bs),y
        clc
        adc #1
        sta (bs),y
        ldy #$28
        cmp (bs),y
        bcs *+5
        lda #0
        rts
        lda #7
        jsr bt_rnd
        ldy #$28
        sta (bs),y
        lda #1
        rts

; f_2028: an enemy may cast; NE = casting
bt_2028 ldy #$15
        lda (bs),y
        and #$0f
        bne *+5
b20_0   lda #0
        rts
        ldy #$39
        lda (bd),y
        and #8
        bne b20_1
        jsr bt_2001
        bne b20_0
b20_1   lda #100
        jsr bt_rnd
        ldy #$5c
        cmp (bd),y
        bcs b20_0
        lda G_BASE+$1496
        cmp #2
        beq *+6
        lda #$17
        bne *+4
        lda #5
        jsr bt_rnd
        tax
        lda bt_23ea,x
        sta bt_v
        lda #0
        sta bt_k
b20_l   lda bt_v
        and #3
        sta bt_c
        tax
        lda bt_304,x
        ldy #$15
        and (bs),y
        beq b20_nj
        lda bt_300,x            ; MP enough (cost <= MP, signed)
        sta t0
        ldy #$1b
        lda (bs),y
        bmi b20_nj
        bne b20_2
        dey
        lda (bs),y
        cmp t0
        bcs b20_2
b20_nj  jmp b20_n
b20_2   ldx bt_c
        lda bt_304,x
        and #8
        beq b20_use
        lda #0                  ; healing: the weakest enemy
        jsr bt_1b6a
        beq b20_n
        jsr rnd16
        lda t0
        and #3
        sta t2
        ldy #$18
        lda (tg),y
        sta bt_hp
        iny
        lda (tg),y
        sta bt_hp+1
        ldy #$1c
        lda (tg),y
        sta bt_mx
        iny
        lda (tg),y
        sta bt_mx+1
        ldx #3
b20_d   lda bt_mx+1             ; (max >> d) > HP and r <= d
        sta t1
        lda bt_mx
        sta t0
        txa
        tay
b20_s   lda t1
        cmp #$80
        ror t1
        ror t0
        dey
        bne b20_s
        lda bt_hp
        cmp t0
        lda bt_hp+1
        sbc t1
        bvc *+4
        eor #$80
        bpl b20_dn
        cpx t2
        bcs b20_use
b20_dn  dex
        bne b20_d
        beq b20_n
b20_use lda bt_c
        clc
        adc #4
        ldy #$0c
        sta (bs),y
        ldy #$26
        lda #9
        sta (bs),y
        ldy #0
        lda (bs),y
        ora #2
        sta (bs),y
        lda #1
        rts
b20_n   lsr bt_v
        lsr bt_v
        inc bt_k
        lda bt_k
        cmp #4
        beq *+5
        jmp b20_l
        lda #0
        rts
bt_300  dta 5, 3, 4, 5          ; MP cost
bt_304  dta 8, 1, 2, 4          ; spell bit
bt_308  dta $28, $2e, $34, $3a, $40, $48, $50, $58, $60     ; gauge damage / 64
bt_23ea dta $e4, $d8, $b4, $9c, $78, $6c, $c9, $e1, $b1, $8d, $2d, $39
        dta $c6, $d2, $1e, $36, $72, $4e, $93, $87, $63, $4b, $1b, $27

; f_2001: NE = an enemy is casting
bt_2001 ldx #0
        lda G_BASE+$13b2
        sta p1
        lda G_BASE+$13b3
        sta p1+1
b21_l   ldy #1
        lda (p1),y
        and #$f0
        bne b21_n
        dey
        lda (p1),y
        and #2
        beq b21_n
        lda #1
        rts
b21_n   clc
        lda p1
        adc #$30
        sta p1
        bcc *+4
        inc p1+1
        inx
        cpx #6
        bne b21_l
        lda #0
        rts

; f_213e: NE = a party member is dying / dead (flags $5000)
bt_213e lda G_BASE+$13b4
        sta p1
        lda G_BASE+$13b5
        sta p1+1
        lda #0
        sta t0
        ldx #3
b2e_l   ldy #1
        lda (p1),y
        bmi b2e_n
        ora t0
        sta t0
b2e_n   clc
        lda p1
        adc #$30
        sta p1
        bcc *+4
        inc p1+1
        dex
        bne b2e_l
        lda t0
        and #$50
        rts

; A = random 0 .. A (f_9928)
bt_rnd  sta p0
        lda #0
        sta p0+1
        jsr rnd_n
        lda hret
        rts

; f_1b6a(mode A): the enemy with the least HP (0), the most HP (1), the
; most attack (2) -> tg (and A, Z); G+146C = enemies alive
bt_1b6a sta bt_sh
        lda #0
        sta tg
        sta tg+1
        sta G_BASE+$146c
        sta G_BASE+$146d
        sta bt_hp               ; best
        sta bt_hp+1
        lda #$ff
        sta bt_mx
        lda #$7f
        sta bt_mx+1
        lda G_BASE+$13b2
        sta p1
        lda G_BASE+$13b3
        sta p1+1
        ldx #6
b6a_l   ldy #1
        lda (p1),y
        and #$f0
        bne b6a_n
        inc G_BASE+$146c
        lda bt_sh
        beq b6a_0
        cmp #1
        beq b6a_1
        cmp #2
        bne b6a_n
        ldy #$10                ; 2: attack > best
        lda bt_hp
        cmp (p1),y
        bcs b6a_n
        lda (p1),y
        sta bt_hp
        jmp b6a_t
b6a_0   ldy #$18                ; HP < least (signed)
        lda (p1),y
        cmp bt_mx
        iny
        lda (p1),y
        sbc bt_mx+1
        bvc *+4
        eor #$80
        bpl b6a_n
        lda (p1),y
        sta bt_mx+1
        dey
        lda (p1),y
        sta bt_mx
        jmp b6a_t
b6a_1   ldy #$18                ; HP > most (signed)
        lda bt_hp
        cmp (p1),y
        iny
        lda bt_hp+1
        sbc (p1),y
        bvc *+4
        eor #$80
        bpl b6a_n
        lda (p1),y
        sta bt_hp+1
        dey
        lda (p1),y
        sta bt_hp
b6a_t   lda p1
        sta tg
        lda p1+1
        sta tg+1
b6a_n   clc
        lda p1
        adc #$30
        sta p1
        bcc *+4
        inc p1+1
        dex
        bne b6a_l
        lda tg
        ora tg+1
        rts

; f_1bdd: a random party member still standing -> tg (A, Z)
bt_1bdd lda #2
        jsr bt_rnd
        tax
        lda G_BASE+$13b4
        sta tg
        lda G_BASE+$13b5
        sta tg+1
        cpx #0
        beq bbd_l
bbd_a   clc
        lda tg
        adc #$30
        sta tg
        bcc *+4
        inc tg+1
        dex
        bne bbd_a
bbd_l   ldy #1
        lda (tg),y
        and #$f0
        beq bbd_y
        lda tg
        sec
        sbc #$30
        sta tg
        bcs *+4
        dec tg+1
        lda tg+1                ; below actor 6: none
        cmp G_BASE+$13b5
        bcc bbd_0
        bne bbd_l
        lda tg
        cmp G_BASE+$13b4
        bcs bbd_l
bbd_0   lda #0
        sta tg
        sta tg+1
        rts
bbd_y   lda #1
        rts

; ------------------------------------------------------------ attacks
; f_1a05: bs attacks (a party member: the enemy by its aim, an enemy: a
; random party member)
bt_atk  lda bt_q
        ora bt_q+1
        beq bat_e
        lda bt_q
        sta p2
        lda bt_q+1
        sta p2+1
        ldy #$14
        lda (p2),y
        jsr bt_1b6a
        jmp bat_1
bat_e   jsr bt_1bdd
bat_1   bne *+3
        rts
; f_1a5b: bs (AI bd) hits tg?
        ldy #$29                ; bp-6 = target +$29 * 4
        lda (tg),y
        sta bt_b6
        lda #0
        sta bt_b6+1
        asl bt_b6
        rol bt_b6+1
        asl bt_b6
        rol bt_b6+1
        lda #0
        sta bt_sh
        ldy #7
        lda (tg),y
        cmp #8
        bne bat_2
        lda G_BASE+$13c2
        sta p1
        lda G_BASE+$13c3
        sta p1+1
        ldy #$39
        lda (p1),y
        and #1
        bne bat_2
        inc bt_sh
bat_2   lda #50                 ; to hit: random(50) <= +$0E
        jsr bt_rnd
        sta t2
        ldy #$0e
        lda (bs),y
        cmp t2
        bcc bat_miss
        ldy #$14                ; dodge: (target +$14 << sh) + bp-6 >= random(150)
        lda (tg),y
        ldx bt_sh
        jsr bt_shl
        lda #150
        jsr bt_rnd
        lda t4
        cmp hret
        lda t5
        sbc hret+1
        bcc bat_hit
bat_miss
        jsr bt_tai
        ldy #$37
        lda (p2),y
        ldy #4
        sta (tg),y
        rts
bat_hit jsr rnd16               ; the sound: +$50 + random & 3
        lda t0
        and #3
        clc
        adc #$50
        tay
        lda (bd),y              ; (the attacker's AI data)
        jsr bt_sfx
        ldy #$10
        lda (bs),y
        sta bt_dm
        lda #0
        sta bt_dm+1
        lda bt_dm
        lsr
        lsr
        lsr
        cmp #5
        bcs *+4
        lda #5
        sta bt_mn
        lda #0
        sta bt_mn+1
        ldy #$2a
        lda (bs),y
        bne bat_3
        lda G_BASE+$137c
        cmp #$36
        bne bat_2a
        lda G_BASE+$137d
        bne bat_2a
        ldy #$29
        lda (tg),y
        clc
        adc #1
        sta (tg),y
bat_2a  ldy #$0b                ; the gauge: damage * T[gauge] / 64
        lda (bs),y
        tax
        lda bt_308,x
        sta t0
        lda bt_dm
        jsr bt_mul
        ldx #6
        lsr t1
        ror t0
        dex
        bne *-5
        lda t0
        sta bt_dm
        lda t1
        sta bt_dm+1
bat_3   lda bt_dm
        sta ha
        lda bt_dm+1
        sta ha+1
        jsr o_e1
        lda hret
        sta bt_dm
        lda hret+1
        sta bt_dm+1
        ldy #$12                ; minus e1((target +$12 << sh) + bp-6)
        lda (tg),y
        ldx bt_sh
        jsr bt_shl
        lda t4
        sta ha
        lda t5
        sta ha+1
        jsr o_e1
        sec
        lda bt_dm
        sbc hret
        sta bt_dm
        lda bt_dm+1
        sbc hret+1
        sta bt_dm+1
        lda #100                ; critical: +$17 >= random(100)
        jsr bt_rnd
        sta t2
        ldy #$17
        lda (bs),y
        cmp t2
        bcc bat_4
        asl bt_dm
        rol bt_dm+1
bat_4   lda bt_dm               ; below the least: random(least)
        cmp bt_mn
        lda bt_dm+1
        sbc bt_mn+1
        bvc *+4
        eor #$80
        bpl bat_5
        lda bt_mn
        jsr bt_rnd
        sta bt_dm
        lda #0
        sta bt_dm+1
bat_5   lda tg
        sta ha
        lda tg+1
        sta ha+1
        lda bt_dm
        sta ha+2
        lda bt_dm+1
        sta ha+3
        jmp o_a0
; t4:t5 = (A << X) + bt_b6
bt_shl  sta t4
        lda #0
        sta t5
        cpx #0
        beq bsh_1
        asl t4
        rol t5
        dex
        bne *-5
bsh_1   clc
        lda t4
        adc bt_b6
        sta t4
        lda t5
        adc bt_b6+1
        sta t5
        rts
; t0:t1 = A * t0
bt_mul  sta t2
        lda #0
        sta t1
        ldx #8
bmu_l   lsr t2
        bcc *+5
        clc
        adc t0
        ror
        ror t1
        dex
        bne bmu_l
        tax
        lda t1
        sta t0
        stx t1
        rts
; p2 = the AI data of target tg (G+13C4 + 2 * number)
bt_tai  ldy #7
        lda (tg),y
        asl
        tay
        lda G_BASE+$13c4,y
        sta p2
        lda G_BASE+$13c5,y
        sta p2+1
        rts

; a0(actor, damage) (f_1e05)
o_a0    lda ha
        sta tg
        lda ha+1
        sta tg+1
        ldy #1
        lda (tg),y
        and #$e0
        beq *+3
        rts
        jsr bt_tai
        ldy #$24
        lda #1
        sta (tg),y
        lda ha+3
        bmi oa0_1
        ora ha+2
        bne oa0_2
oa0_1   lda #1
        sta ha+2
        lda #0
        sta ha+3
oa0_2   ldy #$27
        lda #4
        sta (tg),y
        ldy #$0d
        lda #1
        sta (tg),y
        ldy #$20
        lda ha+2
        sta (tg),y
        iny
        lda ha+3
        sta (tg),y
        ldy #$35
        lda (p2),y
        ldy #4
        sta (tg),y
        ldy #$18
        sec
        lda (tg),y
        sbc ha+2
        sta (tg),y
        iny
        lda (tg),y
        sbc ha+3
        sta (tg),y
        bmi oa0_d
        bne oa0_a
        dey
        lda (tg),y
        bne oa0_a
oa0_d   ldy #$18
        lda #0
        sta (tg),y
        iny
        sta (tg),y
        ldy #1
        lda (tg),y
        ora #$10
        sta (tg),y
        ldy #$25
        lda #6
        sta (tg),y
        ldy #$2a                ; its death cry: ea($42 + kind)
        lda (tg),y
        clc
        adc #$42
        jsr bt_sfx
        jmp oa0_f
oa0_a   ldy #0
        lda (tg),y
        ora #$40
        sta (tg),y
oa0_f   ldy #7
        lda (tg),y
        cmp #6
        bcs oa0_p
        tax
        lda #1
        cpx #0
        beq *+6
        asl
        dex
        bne *-2
        ora G_BASE+$1383
        sta G_BASE+$1383
        rts
oa0_p   sbc #6
        tax
        lda #1
        cpx #0
        beq *+6
        asl
        dex
        bne *-2
        ora G_BASE+$1382
        sta G_BASE+$1382
        lda #1
        sta ha
        lda #0
        sta ha+1
        jmp o_da

; ------------------------------------------------------------ spells
; f_1ee9: the target of the spell of G+13D6 -> G+13D8; NE = none (cancel)
bt_1ee9 lda #0
        sta G_BASE+$13d8
        sta G_BASE+$13d9
        lda G_BASE+$13d6
        sta bs
        lda G_BASE+$13d7
        sta bs+1
        ldy #$0c
        lda (bs),y
        sec
        sbc #4
        sta bt_c                ; the spell (0: none)
        ldy #$2a
        lda (bs),y
        bne bee_e
        lda bt_c                ; a party member's
        bne bee_1
        lda G_BASE+$1454
        sta G_BASE+$13d8
        lda G_BASE+$1455
        sta G_BASE+$13d9
        lda #0
        rts
bee_1   lda G_BASE+$4c6
        jsr bt_1b6a
        bne *+5
bee_no  lda #1
        rts
        ldx bt_c
        lda G_BASE+$576,x
        cmp #2
        bcc bee_t
        lda G_BASE+$146d        ; enemies alive > 1 (signed)
        bmi bee_t
        bne bee_2
        lda G_BASE+$146c
        cmp #2
        bcc bee_t
bee_2   lda bt_300,x            ; all of them: cost + 2 <= G+4BC
        clc
        adc #2
        sta t0
        lda G_BASE+$4bd
        bmi bee_t
        bne bee_0
        lda G_BASE+$4bc
        cmp t0
        bcs bee_0
bee_t   lda tg
        sta G_BASE+$13d8
        lda tg+1
        sta G_BASE+$13d9
bee_0   lda #0
        rts
bee_e   lda G_BASE+$13c2        ; an enemy's
        sta p1
        lda G_BASE+$13c3
        sta p1+1
        ldy #$39
        lda (p1),y
        sta bt_k
        lda bt_c
        bne bee_3
        lda bt_k
        and #2
        beq bee_e1
        lda #100
        jsr bt_rnd
        cmp #$32
        bcc bee_0
bee_e1  lda #0
        jsr bt_1b6a
        jmp bee_t
bee_3   jsr bt_1bdd
        beq bee_no
        lda bt_k
        and #4
        beq bee_t
        lda #100
        jsr bt_rnd
        cmp #$32
        bcs bee_0
        bcc bee_t

; e3(): auras on the casting enemies (effects from actor 9); hret = count
o_e3    jsr o_e2
        lda G_BASE+$13ba
        sta tg
        lda G_BASE+$13bb
        sta tg+1
        lda G_BASE+$13b2
        sta p1
        lda G_BASE+$13b3
        sta p1+1
        lda #0
        sta hret
        sta hret+1
        ldx #6
oe3_l   ldy #0
        lda (p1),y
        and #2
        beq oe3_n
        iny
        lda (p1),y
        and #$f0
        bne oe3_n
        lda #0
        ldy #0
        sta (tg),y
        iny
        sta (tg),y
        ldy #$26                ; frame $C0 + (9 - wait) / 3
        lda #9
        sec
        sbc (p1),y
        ldy #$ff
        iny
        sec
        sbc #3
        bcs *-4
        tya
        clc
        adc #$c0
        ldy #4
        sta (tg),y
        ldy #2
        lda (p1),y
        clc
        adc #1
        sta (tg),y
        iny
        lda (p1),y
        adc #1
        sta (tg),y
        clc
        lda tg
        adc #$30
        sta tg
        bcc *+4
        inc tg+1
        inc hret
oe3_n   clc
        lda p1
        adc #$30
        sta p1
        bcc *+4
        inc p1+1
        dex
        bne oe3_l
        rts

; e4(): run away (G+149F = 1, the party actors $800)
o_e4    lda #1
        sta G_BASE+$149f
        ldy #0
        jsr oe4_1
        ldy #2
        jsr oe4_1
        ldy #4
oe4_1   lda G_BASE+$13b4,y
        sta p1
        lda G_BASE+$13b5,y
        sta p1+1
        tya
        pha
        ldy #1
        lda (p1),y
        ora #8
        sta (p1),y
        pla
        tay
        rts

; e5(rect): battle field cells (x0, y0, x1, y1, x, y bytes) -> (x, y),
; rows of $28 words (kx.exe 7064); the script redraws the field after it
o_e5    lda ha
        sta p0
        lda ha+1
        sta p0+1
        ldy #0
        lda (p0),y
        sta t0                  ; x0
        iny
        lda (p0),y
        sta t1                  ; y0
        iny
        lda (p0),y
        sec
        sbc t0
        clc
        adc #1
        asl
        sta t2                  ; bytes per row
        iny
        lda (p0),y
        sec
        sbc t1
        clc
        adc #1
        sta t3                  ; rows
        iny
        lda (p0),y
        sta t4                  ; x
        iny
        lda (p0),y
        tax                     ; y
        lda t4
        jsr oe5_a
        sta p2
        stx p2+1
        lda t0
        ldx t1
        jsr oe5_a
        sta p1
        stx p1+1
oe5_r   ldy #0
oe5_c   lda (p1),y
        sta (p2),y
        iny
        cpy t2
        bne oe5_c
        clc
        lda p1
        adc #$50
        sta p1
        bcc *+4
        inc p1+1
        clc
        lda p2
        adc #$50
        sta p2
        bcc *+4
        inc p2+1
        dec t3
        bne oe5_r
        rts
; A / X = G+13AA + 4 + 2 * (x A + $28 * y X)
oe5_a   sta t5
        lda #0
        sta t7
        txa                     ; y * $28 = y * 40
        asl
        asl
        asl
        sta t6                  ; y * 8 (y < 32)
        asl
        rol t7
        asl
        rol t7                  ; y * 32
        clc
        adc t6
        bcc *+4
        inc t7
        clc
        adc t5
        bcc *+4
        inc t7
        asl                     ; * 2
        rol t7
        clc
        adc #4
        bcc *+4
        inc t7
        clc
        adc G_BASE+$13aa
        pha
        lda t7
        adc G_BASE+$13ab
        tax
        pla
        rts

; sound effect A (host ea), ha / hret / p2 kept
bt_sfx  tax
        lda p2
        pha
        lda p2+1
        pha
        lda hret
        pha
        lda hret+1
        pha
        lda ha
        pha
        lda ha+1
        pha
        stx ha
        lda #0
        sta ha+1
        jsr rcall
        dta a(h_ea)
        pla
        sta ha+1
        pla
        sta ha
        pla
        sta hret+1
        pla
        sta hret
        pla
        sta p2+1
        pla
        sta p2
        rts

; 84(G+$400 + A) (the member's HP bar)
btu_84  sta ha
        lda #>(G_BASE+$442)
        sta ha+1
        jsr rcall
        dta a(h_84)
        rts
