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
        lda #5
        sta lives
start_section
        jsr set_level
        lda #0
        ldx #NOBJ-1
ss_c    sta otype,x
        dex
        bpl ss_c
        sta by
        sta by+1
        sta shy
        sta shy+1
        sta shy+2
        sta dy
        sta kstate
        sta kv0
        sta kv1
        sta kxf
        sta sp0
        sta spa
        sta fuel0
        sta cool
        lda #100
        sta shield
        lda #2
        sta waiting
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
        lda waiting             ; the river waits for the player
        beq lg_go
        lda joy
        bne lg_start
        lda trig
        beq lg_free
        lda waiting
        cmp #1
        bne lg_wait             ; the button is still down from before
        beq lg_start
lg_free lda #1
        sta waiting
lg_wait lda #0                  ; only the others move
        sta dy
        jmp objects
lg_start
        lda #0
        sta waiting
lg_go   lda shield
        beq lg_ns
        dec shield
lg_ns   jsr shells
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
        ldy level
        ldx lv_cr0,y
        lda lv_cr1,y
        sta t1
        lda joy
        lsr
        bcc th_1
        ldx lv_top0,y
        lda lv_top1,y
        sta t1
th_1    ldy t1
        lsr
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
        cpy #T_TANK
        bne ob_nt
        jsr tank
        jsr ob_bolts
        jmp ob_n
ob_nt   cpy #T_BURST
        bne ob_live
        inc ovar,x
        lda ovar,x
        cmp #32
        bcc ob_n
ob_free lda #0
        sta otype,x
        beq ob_n
ob_live jsr ob_move
        lda otype,x
        cmp #T_SUB
        bne ob_solid
        jsr sub_clock
        jsr sub_up              ; under water nothing touches it
        bcc ob_n
ob_solid
        jsr ob_bolts
        lda otype,x
        cmp #T_BURST
        beq ob_n
        jsr ob_touch
ob_n    dex
        bpl ob_l
        rts

; A submarine's clock.  It never comes up close in front of the player: from
; the middle of the screen on it stays under water.
sub_clock
        lda osub,x
        cmp #SU_RISE-1
        bne sc_go
        lda oy,x
        cmp #YB+66
        bcs sc_x
        lda osub,x
sc_go   clc
        adc #1
        cmp #SU_END
        bcc sc_s
        lda #0
sc_s    sta osub,x
sc_x    rts

; C=1: submarine X is on the surface
sub_up  lda osub,x
        cmp #SU_UP
        bcc su_x
        cmp #SU_DIVE
        bcs su_no
        sec
su_x    rts
su_no   clc
        rts

ob_move lda ovar,x
        beq om_clamp
        cpy #T_SUB
        beq om_boat
        cpy #T_NECTAR
        bcs om_clamp
om_boat lda ty_sp,y
        cpy #T_WASP
        beq om_sp
        ldy level
        clc
        adc lv_fast,y
        ldy otype,x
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
        cpy #T_SUB
        beq om_cl
        cpy #T_GATE
        bcs om_x
om_cl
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

; ------------------------------------------------------------ tanks
; A tank drives to the water's edge, stops with its gun over the river and
; fires.  It leads its target: the shot leaves when shell and Kestrel would
; meet if the player just flew on.  ovar: region, bit 7 = that shot is gone;
; oxf: frames until it is loaded (below 128).
tank    lda oy,x
        sec
        sbc #YB
        clc
        adc ringtop
        sta t0                  ; ring row of its top line
        lda oy,x
        cmp #YB-16
        bcs tk_seen
        lda t0                  ; still above the made rows: wait inland
        clc
        adc #31
        tay
        lda odir,x
        bne tk_wr
        lda XL,y
        sec
        sbc #23
        bne tk_wx
tk_wr   lda XR,y
        clc
        adc #23
tk_wx   sta ox,x
        rts
tk_seen lda t0
        clc
        adc #16
        sta t1
        clc
        adc #15
        sta t2
        lda odir,x
        bne tk_right
        ldy t0                  ; left bank: the innermost of three rows
        lda XL,y
        ldy t1
        cmp XL,y
        bcc tk_l1
        lda XL,y
tk_l1   ldy t2
        cmp XL,y
        bcc tk_l2
        lda XL,y
tk_l2   sec
        sbc #9
        sta t3
        cmp ox,x
        beq tk_gun
        bcc tk_snap
        lda tick
        lsr
        bcc tk_x
        inc ox,x
tk_x    rts
tk_snap sta ox,x
        jmp tk_gun
tk_right
        ldy t0
        lda XR,y
        ldy t1
        cmp XR,y
        bcs tk_r1
        lda XR,y
tk_r1   ldy t2
        cmp XR,y
        bcs tk_r2
        lda XR,y
tk_r2   clc
        adc #9
        sta t3
        cmp ox,x
        beq tk_gun
        bcs tk_snap
        lda tick
        lsr
        bcc tk_x
        dec ox,x
        rts

tk_gun  lda oxf,x
        beq tk_ready
        dec oxf,x
tk_ready
        lda waiting
        bne tk_x
        lda ox,x                ; the gun must be on the screen
        cmp #XB+2
        bcc tk_x
        cmp #XB+158
        bcs tk_x
        lda oy,x
        cmp #YB+4
        bcc tk_x
        cmp #YB+146
        bcs tk_x
        lda ovar,x
        bmi tk_more
        ldy level               ; the first rivers: one early shot that
        lda lv_gun,y            ; passes ahead of the player, or none
        bne tk_lead
        lda oy,x
        cmp #YB+48
        bcc tk_aim
        rts
tk_lead lda kx                  ; frames until a shell is there: 2/3 of the way
        sec
        sbc ox,x
        bcs tk_d
        eor #$ff
        adc #1
tk_d    lsr
        sta t4
        lsr
        lsr
        clc
        adc t4
        sta t4
        lsr                     ; lines the river moves in that time
        sta t5
        lsr
        sta t6
        lda oy,x
        clc
        adc #16
        ldy sp1
tk_m    clc
        adc t4
        bcs tk_aim
        dey
        bne tk_m
        bit sp0
        bpl tk_h
        clc
        adc t5
        bcs tk_aim
tk_h    bit sp0
        bvc tk_q
        clc
        adc t6
        bcs tk_aim
tk_q    cmp #YB+KY+12
        bcc tk_more
tk_aim  lda ovar,x
        ora #$80
        sta ovar,x
        bne tk_fire
tk_more ldy level               ; later also in between
        lda lv_gun,y
        cmp #2
        bcc tk_no
        lda oxf,x
        bne tk_no
tk_fire ldy #NSHELL-1
tk_f    lda shy,y
        beq tk_slot
        dey
        bpl tk_f
tk_no   rts
tk_slot lda oy,x
        clc
        adc #14
        sta shy,y
        lda odir,x
        sta shd,y
        bne tk_fl
        lda ox,x
        clc
        adc #9
        bne tk_fx
tk_fl   lda ox,x
        sec
        sbc #9
tk_fx   sta shx,y
        ldy level
        lda lv_load,y
        sta oxf,x
        lda #14
        sta snd_boom
        rts

; shells fly 3 pixels a frame and move down with the river
shells  ldx #NSHELL-1
se_l    lda shy,x
        beq se_n
        clc
        adc dy
        bcs se_off
        sta shy,x
        sec
        sbc #YB
        clc
        adc ringtop
        tay
        lda tick
        and #1
        clc
        adc #1                  ; 1 or 2 units
        sta t4
        lda shd,x
        bne se_left
        lda shx,x
        clc
        adc t4
        sta shx,x
        cmp XR,y                ; the far bank stops it
        bcs se_off
        bcc se_isl
se_left lda shx,x
        sec
        sbc t4
        sta shx,x
        cmp XL,y
        bcc se_off
se_isl  lda IL,y
        beq se_hit
        lda shx,x
        cmp IL,y
        bcc se_hit
        cmp IR,y
        bcc se_off
se_hit  lda kstate
        bne se_n
        lda shy,x
        cmp #KY+YB+3
        bcc se_n
        cmp #KY+YB+27
        bcs se_n
        lda shx,x
        sec
        sbc kx
        bcs se_a
        eor #$ff
        adc #1
se_a    cmp #6
        bcs se_n
        lda #0
        sta shy,x
        jsr crash
        jmp se_n
se_off  lda #0
        sta shy,x
se_n    dex
        bmi se_x
        jmp se_l
se_x    rts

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
        jsr set_level
        ldy otype,x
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
        ora shield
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
        ldy level
        adc lv_burn,y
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

set_level
        ldy section
        cpy #NLEV
        bcc sl_ok
        ldy #NLEV-1
sl_ok   sty level
        rts

; ------------------------------------------------------------ difficulty
; One column per river; the last one stays for all rivers after it.
NLEV    = 12
;             1   2   3   4   5   6   7   8   9  10  11  12
lv_half dta  70, 66, 63, 60, 58, 56, 54, 52, 50, 47, 44, 41   ; half width, units
lv_bend dta  31, 31, 31, 63, 63, 63, 63, 63, 63, 63, 63, 63   ; room for bends
lv_many dta   4,  4,  5,  5,  6,  7,  8,  9, 10, 11, 12, 14   ; enemies: n+1 of 16
lv_sub  dta   0,  5,  4,  4,  4,  5,  5,  5,  6,  6,  6,  6   ; submarines: n of 16 boats
lv_move dta   0,  1,  1,  2,  2,  3,  4,  4,  5,  6,  6,  7   ; moving: n+1 of 8
lv_fast dta   0,  8, 16, 24, 32, 40, 48, 56, 64, 72, 80, 88   ; speed added
lv_raft dta   8,  9, 10, 11, 12, 13, 14, 15, 17, 19, 21, 23   ; fuel barge every n
lv_burn dta  10, 12, 14, 16, 18, 20, 20, 20, 20, 20, 20, 20   ; fuel use
lv_gun  dta   0,  0,  0,  1,  1,  1,  2,  2,  2,  2,  2,  2   ; tanks: early, aimed, repeated
lv_load dta 120,120,110,100, 95, 90, 85, 80, 70, 65, 60, 50   ; frames to reload
; speed of the river without / with joystick up, 1/256 lines (steps of 8)
lv_cr0  dta $40,$50,$60,$70,$80,$90,$a0,$b0,$c0,$c0,$c0,$c0
lv_cr1  dta   1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1,  1
lv_top0 dta $40,$60,$80,$a0,$c0,$e0,$00,$00,$00,$00,$00,$00
lv_top1 dta   2,  2,  2,  2,  2,  2,  3,  3,  3,  3,  3,  3
level   dta 0
glevel  dta 0

; ------------------------------------------------------------ tables by type
;             -  strider moth wasp nectar gate burst decor tank sub
ty_h    dta 0,24,24,16,40,32,32,32,32,24
ty_hw   dta 0,9,7,7,6,24,0,0,7,9            ; half width, units
ty_sp   dta 0,$30,$48,$f0,0,0,0,0,0,$30
ty_fr   dta 0,3,3,3,3,1,0,0             ; animation frames - 1
ty_img  dta 0,I_STRIDER,I_MOTH,I_WASP,I_NECTAR,I_GATE,I_BURST,I_DECOR
ty_lo   dta 0,$40,$70,$50,$20,$00,0,0,$50,$20   ; points
ty_hi   dta 0,$00,$00,$01,$00,$04,0,0,$02,$01

otype   :NOBJ dta 0
ox      :NOBJ dta 0
oxf     :NOBJ dta 0
oy      :NOBJ dta 0
ovar    :NOBJ dta 0
odir    :NOBJ dta 0
osub    :NOBJ dta 0
bx      dta 0,0
by      dta 0,0
cool    dta 0
shield  dta 0
waiting dta 0
shx     :NSHELL dta 0
shy     :NSHELL dta 0
shd     :NSHELL dta 0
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
