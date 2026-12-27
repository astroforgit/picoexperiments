; The river: every new row is made by the generator and drawn into the ring
; buffer.  Each section starts from its own seed, so a river is the same
; every time it is flown.

rnd     lda rn1
        lsr
        ror rn0
        bcc rnd_x
        eor #$b4
rnd_x   sta rn1
        eor rn0
        rts

seed_section
        ldy gsect
        cpy #NLEV
        bcc sd_lev
        ldy #NLEV-1
sd_lev  sty glevel
        lda gsect
        asl
        asl
        adc gsect
        eor #$5a
        sta rn0
        lda gsect
        eor #$c3
        sta rn1
        ldx #12
seed_l  jsr rnd
        dex
        bne seed_l
        rts

; A = section to start: rebuild the whole ring buffer
start_river
        sta gsect
        jsr seed_section
        lda #0
        sta ringtop
        sta isw
        sta ist
        sta segno
        sta segrow
        sta nectar_c
        lda #200
        sta ringhead
        lda #XB+56
        sta exl
        sta tl
        lda #XB+104
        sta exr
        sta tr
        jsr blit_begin
        lda #216
        sta u4
sr_l    jsr gen_row
        dec u4
        bne sr_l
        jsr blit_run
        jmp blit_wait

; keep 16 rows ready above the screen
gen_rows
        lda ringtop
        sec
        sbc ringhead
        cmp #16
        bcs gen_done
        jsr gen_row
        jmp gen_rows
gen_done rts

gen_row
        dec ringhead
        lda segrow
        bne gr_1
        jsr new_segment
gr_1    lda segrow
        and #1
        beq gr_edges_ok
        lda exl
        cmp tl
        beq gr_2
        bcs gr_1a
        inc exl
        bne gr_2
gr_1a   dec exl
gr_2    lda exr
        cmp tr
        beq gr_3
        bcs gr_2a
        inc exr
        bne gr_3
gr_2a   dec exr
gr_3    lda isw
        cmp ist
        beq gr_edges_ok
        bcs gr_3a
        inc isw
        bne gr_edges_ok
gr_3a   dec isw
gr_edges_ok
        ldy ringhead
        lda exl
        sta XL,y
        lda exr
        sta XR,y
        lda #0
        sta IL,y
        sta IR,y
        lda isw
        cmp #4
        bcc gr_noisl
        lda imid
        sbc isw
        sta IL,y
        lda imid
        clc
        adc isw
        sta IR,y
gr_noisl
        lda segrow
        cmp #6
        beq gr_dec
        cmp #30
        bne gr_4
gr_dec  jsr spawn_decor
        jmp gr_5
gr_4    cmp #18
        beq gr_sp
        cmp #42
        bne gr_5
gr_sp   jsr spawn
gr_5    jsr draw_row
        inc segrow
        lda segrow
        cmp #48
        bne gr_x
        lda #0
        sta segrow
        inc segno
gr_x    rts

new_segment
        lda segno
        cmp #21
        bcc ns_1
        inc gsect
        lda #0
        sta segno
        jsr seed_section
ns_1    lda #0
        sta ist
        lda segno
        cmp #18
        bcc ns_free
        lda #XB+56              ; close in on the gate
        sta tl
        lda #XB+104
        sta tr
        rts
ns_free ldx gsect               ; the first river starts more gently
        bne ns_calm
        cmp #7
        bcc ns_wide
ns_calm cmp #4
        bcs ns_isl
ns_wide
        lda #XB+26              ; a wide, straight and empty start
        sta tl
        lda #XB+134
        sta tr
        rts
ns_isl  ldx gsect               ; the very first island comes later
        cpx #2
        bcs ns_isl2
        cmp #10
        bcc ns_bend
        dex                     ; none at all in the first river
        bmi ns_bend
ns_isl2 cmp #6
        bcc ns_bend
        cmp #16
        bcs ns_bend
        jsr rnd
        and #3
        bne ns_bend
        lda exr
        sec
        sbc exl
        cmp #80
        bcc ns_bend
        lsr                     ; an island: the banks stay where they are
        clc
        adc exl
        ldx isw
        bne ns_keep
        sta imid
ns_keep lda #14
        sta ist
        lda exl
        sta tl
        lda exr
        sta tr
        rts
ns_bend jsr rnd                 ; half width: by level, 0..15 less
        and #15
        sta t0
        ldy glevel
        lda lv_half,y
        sec
        sbc t0
        sta t0
        jsr rnd                 ; how far the middle can move, by level
        and lv_bend,y
        sta t1
        lda lv_bend,y
        lsr
        eor #$ff                ; - half of the range
        sec
        adc #XB+80
        clc
        adc t1
        sta t1
        sec
        sbc t0
        cmp #XB+8
        bcs ns_lok
        lda #XB+8
ns_lok  sta tl
        lda t1
        clc
        adc t0
        bcs ns_rmax
        cmp #XB+152
        bcc ns_rok
ns_rmax lda #XB+152
ns_rok  sta tr
        rts

; ------------------------------------------------------------ spawning
; A = height: t0 = object line for a thing standing on the new row; C=1 fits
spawn_y sta t0
        lda ringhead
        sec
        sbc ringtop
        clc
        adc #YB
        sec
        sbc t0
        sta t0
        rts

spawn_decor
        ldx #NDEC-1
sd_f    lda otype,x
        beq sd_got
        dex
        bpl sd_f
sd_x    rts
sd_got  lda #32
        jsr spawn_y
        bcc sd_x
        jsr rnd
        sta t1
        bmi sd_right
        lda exl
        cmp tl
        bcc sd_l1
        lda tl
sd_l1   cmp #XB+22
        bcc sd_x
        lda t1
        and #3
        adc #XB+6
        bne sd_put
sd_right
        lda exr
        cmp tr
        bcs sd_r1
        lda tr
sd_r1   cmp #XB+139
        bcs sd_x
        lda t1
        and #3
        adc #XB+150
sd_put  sta ox,x
        lda t0
        sta oy,x
        lda #0
        sta oxf,x
        sta odir,x
        lda t1
        lsr
        lsr
        lsr
        and #7
        tay
        lda dec_kind,y
        sta t2
        lda gsect
        and #3
        asl
        asl
        ora t2
        sta ovar,x
        ldy #T_DECOR
        lda t2
        bne sd_type
        lda gsect
        and #3
        sta ovar,x
        lda t1                  ; on the right bank the gun points left
        bpl sd_left
        inc odir,x
sd_left ldy #T_TANK
sd_type tya
        sta otype,x
        rts

; tanks are the most common sight on the banks
dec_kind dta 0,2,0,1,0,3,1,2

spawn
        lda segno
        ldx gsect
        bne sp_0
        cmp #6
        bcc sp_calm
sp_0    cmp #4
        bcs sp_1
sp_calm rts
sp_1    ldx #NOBJ-1
sp_f    lda otype,x
        beq sp_got
        dex
        cpx #NDEC
        bcs sp_f
        rts
sp_got  lda #0
        sta oxf,x
        sta ovar,x
        sta odir,x
        lda segno
        cmp #20
        bne sp_2
        lda segrow
        cmp #42
        beq sp_none
        lda #T_GATE
        sta t1
        lda #3                  ; hits it takes
        sta ovar,x
        lda #XB+80
        sta ox,x
        jmp sp_place
sp_2    inc nectar_c
        ldy glevel
        lda lv_raft,y           ; places from one raft to the next
        cmp nectar_c
        bcs sp_enemy
        lda #0
        sta nectar_c
        lda #T_NECTAR
        sta t1
        bne sp_water
sp_enemy
        jsr rnd
        and #15
        sta t2
        ldy glevel
        lda lv_many,y
        cmp t2
        bcc sp_none
        jsr rnd
        and #15
        sta t1
        cmp #8
        bcc sp_strider
        cmp #13
        bcc sp_moth
        cpy #3                  ; drones from the fourth river on
        bcc sp_moth
        lda #T_WASP
        sta t1
        jsr rnd
        and #1
        sta odir,x
        beq sp_wl
        lda #XB+172
        bne sp_wx
sp_wl   lda #XB-12
sp_wx   sta ox,x
        inc ovar,x
        jmp sp_place
sp_none rts
sp_strider
        lda t1                  ; some of the boats are submarines
        ldy glevel
        cmp lv_sub,y
        bcs sp_boat
        jsr rnd
        and #127                ; anywhere in its cycle
        sta osub,x
        lda #T_SUB
        bne sp_w1
sp_boat lda #T_STRIDER
        bne sp_w1
sp_moth lda #T_MOTH
sp_w1   sta t1
        jsr rnd                 ; does it move?  more often later on
        and #7
        sta t2
        ldy glevel
        lda lv_move,y
        cmp t2
        bcc sp_still
        inc ovar,x
sp_still jsr rnd
        and #1
        sta odir,x
sp_water
        jsr rnd                 ; somewhere between the banks
        and #63
        clc
        adc #XB+80-32
        sta ox,x
sp_place
        ldy t1
        lda ty_h,y
        jsr spawn_y
        bcc sp_none
        lda t0
        sta oy,x
        lda t1
        sta otype,x
        rts

; ------------------------------------------------------------ drawing a row
; set s0..s2 = :1 + (row & 63) * 320
        .macro texrow
        lda ringhead
        and #63
        tay
        lda RT0,y
        clc
        adc #<:1
        sta s0
        lda RT1,y
        adc #>:1
        sta s1
        lda RT2,y
        adc #^:1
        sta s2
        .endm

draw_row
        lda #1
        sta bc_ssx
        lda #0
        sta bc_h
        sta bc_zoom
        sta bc_ctl
        lda #$ff
        sta bc_and
        ldy ringhead
        lda RT0,y
        clc
        adc #<V_BG
        sta rb0
        lda RT1,y
        adc #>V_BG
        sta rb1
        lda RT2,y
        adc #^V_BG
        sta rb2
        ; region of the land; past the gate the next one mixes in
        lda gsect
        ldx segno
        cpx #20
        bne dr_reg
        lda segrow
        sec
        sbc #20
        bcc dr_old
        sta t0
        jsr rnd
        and #31
        cmp t0
        bcs dr_old
        lda gsect
        adc #1
        jmp dr_reg
dr_old  lda gsect
dr_reg  and #3
        sta region
        jsr land_src
        lda #XB
        sta u0
        lda #XB+160
        sta u1
        jsr span
        texrow V_WATER
        lda exl
        sec
        sbc #4
        sta u0
        lda exr
        clc
        adc #4
        sta u1
        jsr span
        ldy ringhead
        lda IL,y
        beq dr_banks
        lda isw
        cmp #5
        bcc dr_ib
        jsr land_src
        ldy ringhead
        lda IL,y
        clc
        adc #4
        sta u0
        lda IR,y
        sec
        sbc #4
        sta u1
        jsr span
dr_ib   ldy ringhead
        lda IR,y
        jsr bank_l
        ldy ringhead
        lda IL,y
        jsr bank_r
dr_banks
        lda exl
        jsr bank_l
        lda exr
        jmp bank_r

land_src
        texrow V_LAND
        ldy region
        lda s1                  ; + region * $5000
        clc
        adc reg_mul,y
        sta s1
        bcc ls_x
        inc s2
ls_x    rts
reg_mul dta $00,$50,$a0,$f0
region  dta 0

; copy texture columns u0..u1 (units) of row s to the ring row
span    lda #0
        sta bc_ctl
        lda u1
        sec
        sbc u0
        beq span_x
        bcc span_x
        asl                     ; width - 1 in pixels
        sta bc_w
        lda #0
        rol
        sta bc_w+1
        lda bc_w
        bne span_w
        dec bc_w+1
span_w  dec bc_w
        lda u0
        sec
        sbc #XB
        asl
        sta wx0
        lda #0
        rol
        sta wx1
        lda s0
        clc
        adc wx0
        sta bc_src
        lda s1
        adc wx1
        sta bc_src+1
        lda s2
        adc #0
        sta bc_src+2
span_dst
        lda rb0
        clc
        adc wx0
        sta bc_dst
        lda rb1
        adc wx1
        sta bc_dst+1
        lda rb2
        adc #0
        sta bc_dst+2
        jmp blit_add
span_x  rts

; bank picture (16 pixels) with its water line on edge A
bank_l  ldy #0
        beq bank
bank_r  ldy #15
bank    sty t0
        sec
        sbc #XB+4
        asl
        sta wx0
        lda #0
        rol
        sta wx1
        lda #15
        sta bc_w
        lda #0
        sta bc_w+1
        ldx #1
        stx bc_ctl
        lda t0
        beq bank_n
        ldx #$ff
bank_n  stx bc_ssx
        lda ringhead            ; row * 16 + first column
        and #63
        sta t1
        lda #0
        sta t2
        :4 asl t1
        lda ringhead
        and #63
        lsr
        lsr
        lsr
        lsr
        sta t2
        ldy region
        lda t1
        ora t0
        clc
        adc bank_lo,y
        sta bc_src
        lda t2
        adc bank_mi,y
        sta bc_src+1
        lda bank_hi,y
        adc #0
        sta bc_src+2
        jsr span_dst
        lda #1
        sta bc_ssx
        rts
