; Rules: the Kestrel, the river's creatures, bolts, nectar, score
KY      = 150               ; screen line of the Kestrel (32 high)

new_game
        lda #0
        sta score
        sta score+1
        sta score+2
        sta section
        lda #$50
        sta next_x+1
        lda #0
        sta next_x
        lda #3
        sta lives
start_section
        lda #0
        ldx #NOBJ-1
ss_c    sta otype,x
        dex
        bpl ss_c
        sta by
        sta by+1
        sta kstate
        sta kv0
        sta kv1
        sta kxf
        sta sp0
        sta spa
        sta fuel0
        sta cool
        lda #1
        sta sp1
        sta bankpos
        sta hud_dirty
        lda #XB+80
        sta kx
        lda #95
        sta fuel1
        lda #$ff
        sta gauge_old
        lda section
        jmp start_river

read_input
        lda dbg_on
        bne ri_dbg
        lda TRIG0
        eor #1
        and #1
        sta trig
        lda PORTA
ri_set  eor #15
        and #15
        sta joy
        rts
ri_dbg  lda dbg_trig
        eor #1
        sta trig
        lda dbg_stick
        jmp ri_set
dbg_on    dta 0
dbg_stick dta 15
dbg_trig  dta 1

; one step of the game
logic
        inc tick
        jsr read_input
        lda kstate
        beq lg_alive
        dec kstate
        lda #0
        sta dy
        jmp objects
lg_alive
        jsr throttle
        jsr steer
        jsr fire
        jsr objects
        jsr burn
        lda kstate
        bne lg_x
        jsr hit_bank
lg_x    rts

; up = faster, down = slower; the speed glides to its goal
throttle
        ldx #$c0
        ldy #$01
        lda joy
        lsr
        bcc th_1
        ldx #$00
        ldy #$03
th_1    lsr
        bcc th_2
        ldx #$00
        ldy #$01
th_2    stx t0
        sty t1
        lda t0
        sec
        sbc sp0
        sta t2
        lda t1
        sbc sp1
        bcc th_slow
        ora t2
        beq th_go
        lda sp0
        clc
        adc #8
        sta sp0
        bcc th_go
        inc sp1
        bne th_go
th_slow lda sp0
        sec
        sbc #8
        sta sp0
        bcs th_go
        dec sp1
th_go   lda spa
        clc
        adc sp0
        sta spa
        lda sp1
        adc #0
        sta dy
        lda ringtop
        sec
        sbc dy
        sta ringtop
        rts

; sideways: quick to start, quicker to stop, at most 2 pixels a frame
steer   lda #1
        sta bankpos
        lda joy
        and #4
        beq st_1
        dec bankpos
        lda kv1
        bpl st_l
        lda kv0
        beq st_move             ; $ff00
st_l    lda #$e0
        ldx #$ff
        bne st_add
st_1    lda joy
        and #8
        beq st_brake
        inc bankpos
        lda kv1
        bmi st_r
        bne st_move             ; $0100
st_r    lda #$20
        ldx #0
st_add  clc
        adc kv0
        sta kv0
        txa
        adc kv1
        sta kv1
        jmp st_move
st_brake
        lda kv0
        ora kv1
        beq st_move
        lda kv1
        bmi st_r
        bpl st_l
st_move lda kxf
        clc
        adc kv0
        sta kxf
        lda kx
        adc kv1
        sta kx
        rts

fire    ldx #1
fi_m    lda by,x                ; bolts fly 7 lines a frame
        beq fi_n
        sec
        sbc #7
        cmp #YB
        bcs fi_s
        lda #0
fi_s    sta by,x
fi_n    dex
        bpl fi_m
        lda cool
        beq fi_0
        dec cool
fi_x    rts
fi_0    lda trig
        beq fi_x
        ldx #1
        lda by,x
        beq fi_new
        dex
        lda by,x
        bne fi_x
fi_new  lda kx
        sta bx,x
        lda #KY+YB-6
        sta by,x
        lda #9
        sta cool
        lda #12
        sta snd_shot
        rts

; ------------------------------------------------------------ objects
objects lda #0
        sta fuelling
        ldx #NOBJ-1
ob_l    lda otype,x
        beq ob_n
        lda oy,x
        clc
        adc dy
        bcs ob_free
        sta oy,x
        ldy otype,x
        cpy #T_DECOR
        beq ob_n
        cpy #T_BURST
        bne ob_live
        inc ovar,x
        lda ovar,x
        cmp #32
        bcc ob_n
ob_free lda #0
        sta otype,x
        beq ob_n
ob_live jsr ob_move
        jsr ob_bolts
        lda otype,x
        cmp #T_BURST
        beq ob_n
        jsr ob_touch
ob_n    dex
        bpl ob_l
        rts

ob_move lda ovar,x
        beq om_clamp
        cpy #T_NECTAR
        bcs om_clamp
        lda ty_sp,y
        cpy #T_WASP
        beq om_sp
        sta t0
        lda section
        asl
        asl
        asl
        bcs om_top
        cmp #$60
        bcc om_a
om_top  lda #$60
om_a    clc
        adc t0
om_sp   sta t0
        lda odir,x
        bne om_left
        lda oxf,x
        clc
        adc t0
        sta oxf,x
        bcc om_edge
        inc ox,x
        jmp om_edge
om_left lda oxf,x
        sec
        sbc t0
        sta oxf,x
        bcs om_edge
        dec ox,x
om_edge cpy #T_WASP
        bne om_clamp
        lda ox,x                ; wasps ignore the banks and come round
        cmp #XB+173
        bcc om_w1
        lda #XB-12
om_w1   cmp #XB-12
        bcs om_w2
        lda #XB+172
om_w2   sta ox,x
        rts
om_clamp
        cpy #T_GATE
        bcs om_x
        cpy #T_WASP
        beq om_x
        lda ty_hw,y
        clc
        adc #3
        sta t2
        lda ty_h,y
        lsr
        clc
        adc oy,x
        sec
        sbc #YB
        clc
        adc ringtop
        tay
        lda XL,y
        sta t0
        lda XR,y
        sta t1
        lda IL,y
        beq om_c1
        clc
        adc IR,y
        ror
        cmp ox,x
        bcc om_ri
        lda IL,y
        sta t1
        jmp om_c1
om_ri   lda IR,y
        sta t0
om_c1   lda t0
        clc
        adc t2
        cmp ox,x
        bcc om_c2
        sta ox,x
        lda #0
        sta odir,x
        rts
om_c2   lda t1
        sec
        sbc t2
        cmp ox,x
        bcs om_x
        sta ox,x
        lda #1
        sta odir,x
om_x    rts

; |A - ox| < t3 ?  C=0 yes
near    sec
        sbc ox,x
        bcs ne_1
        eor #$ff
        adc #1
ne_1    cmp t3
        rts

ob_bolts
        ldy #1
bo_l    sty t4
        lda by,y
        beq bo_n
        sta t5
        ldy otype,x
        lda ty_hw,y
        clc
        adc #2
        sta t3
        lda ty_h,y
        clc
        adc oy,x
        bcs bo_y1
        cmp t5
        bcc bo_n                ; the bolt is still below
bo_y1   lda t5
        clc
        adc #12
        cmp oy,x
        bcc bo_n
        ldy t4
        lda bx,y
        jsr near
        bcs bo_n
        lda #0
        sta by,y
        jmp hit_obj
bo_n    ldy t4
        dey
        bpl bo_l
        rts

hit_obj ldy otype,x
        cpy #T_GATE
        bne ho_kill
        dec ovar,x
        beq ho_gate
        lda #6
        sta snd_boom
        rts
ho_gate inc section
        lda #1
        sta hud_dirty
        jsr ho_kill
        lda oy,x
        sta t5
        lda #XB+80-16
        jsr add_burst
        lda #XB+80+16
        jmp add_burst
ho_kill lda ty_lo,y
        sta t0
        lda ty_hi,y
        jsr add_score
        lda #T_BURST
        sta otype,x
        lda #0
        sta ovar,x
        sta odir,x
        lda #28
        sta snd_boom
        rts

; burst at A, line t5 (X kept)
add_burst
        sta t6
        stx t3
        ldx #NOBJ-1
ab_f    lda otype,x
        beq ab_got
        dex
        bpl ab_f
        bmi ab_x
ab_got  lda t6
        sta ox,x
        lda t5
        sta oy,x
        lda #T_BURST
        sta otype,x
        lda #0
        sta ovar,x
        sta oxf,x
        sta odir,x
ab_x    ldx t3
        rts

ob_touch
        lda kstate
        bne ot_x
        ldy otype,x
        lda ty_hw,y
        clc
        adc #5
        sta t3
        lda oy,x
        cmp #KY+YB+27
        bcs ot_x
        clc
        adc ty_h,y
        bcs ot_y
        cmp #KY+YB+5
        bcc ot_x
ot_y    lda kx
        jsr near
        bcs ot_x
        cpy #T_NECTAR
        beq ot_fuel
        cpy #T_GATE
        beq crash
        jsr ho_kill
        jmp crash
ot_fuel lda #1
        sta fuelling
ot_x    rts

crash   lda kstate
        bne cr_x
        lda #70
        sta kstate
        lda #48
        sta snd_boom
        lda #KY+YB
        sta t5
        lda kx
        jmp add_burst
cr_x    rts

; nectar: a full tank lasts about 20 seconds
burn    lda fuelling
        beq bu_use
        lda fuel0
        clc
        adc #$80
        sta fuel0
        lda fuel1
        adc #1
        cmp #96
        bcc bu_s
        lda #95
bu_s    sta fuel1
        rts
bu_use  lda sp1
        asl
        asl
        adc #20
        sta t0
        lda fuel0
        sec
        sbc t0
        sta fuel0
        bcs bu_x
        lda fuel1
        beq crash
        dec fuel1
bu_x    rts

hit_bank
        ldx #2
hb_l    lda hb_y,x
        clc
        adc ringtop
        tay
        lda kx
        sec
        sbc hb_w,x
        cmp XL,y
        bcc crash
        lda kx
        clc
        adc hb_w,x
        cmp XR,y
        bcs crash
        sta t0
        lda IL,y
        beq hb_n
        cmp t0
        bcs hb_n
        lda kx
        sec
        sbc hb_w,x
        cmp IR,y
        bcs hb_n
        jmp crash
hb_n    dex
        bpl hb_l
        rts
hb_y    dta KY+5,KY+15,KY+26
hb_w    dta 1,5,3

; A:t0 = points (BCD hundreds, units); an extra Kestrel every 5000
add_score
        sta t1
        sed
        lda score+2
        clc
        adc t0
        sta score+2
        lda score+1
        adc t1
        sta score+1
        lda score
        adc #0
        sta score
        lda score
        cmp next_x
        bcc as_x
        bne as_life
        lda score+1
        cmp next_x+1
        bcc as_x
as_life lda next_x+1
        clc
        adc #$50
        sta next_x+1
        lda next_x
        adc #0
        sta next_x
        lda lives
        cmp #9
        bcs as_x
        cld
        inc lives
as_x    cld
        lda #1
        sta hud_dirty
        rts

; ------------------------------------------------------------ tables by type
;             -  strider moth wasp nectar gate burst decor
ty_h    dta 0,24,24,16,40,32,32,32
ty_hw   dta 0,9,7,7,6,24,0,0            ; half width, units
ty_sp   dta 0,$50,$70,$f0,0,0,0,0
ty_fr   dta 0,3,3,3,3,1,0,0             ; animation frames - 1
ty_img  dta 0,I_STRIDER,I_MOTH,I_WASP,I_NECTAR,I_GATE,I_BURST,I_DECOR
ty_lo   dta 0,$40,$70,$50,$20,$00,0,0   ; points
ty_hi   dta 0,$00,$00,$01,$00,$04,0,0

otype   :NOBJ dta 0
ox      :NOBJ dta 0
oxf     :NOBJ dta 0
oy      :NOBJ dta 0
ovar    :NOBJ dta 0
odir    :NOBJ dta 0
bx      dta 0,0
by      dta 0,0
cool    dta 0
kstate  dta 0
bankpos dta 1
fuel0   dta 0
fuel1   dta 0
fuelling dta 0
gauge_old dta 0
hud_dirty dta 0
score   dta 0,0,0
best    dta 0,0,0
next_x  dta 0,0
lives   dta 0
section dta 0
nectar_c dta 0
