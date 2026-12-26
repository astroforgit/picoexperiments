; ------------------------------------------------------------------
; Level generator (generate_level and its helpers of the cart).
; ------------------------------------------------------------------
T_FLOOR = 1
T_WALL  = 48
T_DOORH = 4
T_DOORV = 5
RT_ENTRY = 1
RT_STORAGE = 2
RT_NA   = 3
RT_EXIT = 4
RT_BOSS = 5
RT_TREASURE = 6
RT_SHRINE = 7
RT_SMITHY = 8
RT_POOL = 9
RT_VAULT = 10           ; locked chamber of a mission

; dirx/diry for directions 1..8 (index 0 unused)
dirx    dta 0,-1,1,0,0,-1,1,1,-1
diry    dta 0,0,0,-1,1,1,-1,1,-1

generate_level
        lda #0
        sta n_rooms
        sta n_pool
        sta dropped
        sta removed
        sta q_st
        sta q_kind
        sta q_key
        sta q_trait
        sta vis_n
        sta vis_st
        sta mobs_placed
        ; mobs_to_place = the floor's monster budget
        ldx pl_depth
        lda fl_budget,x
        sta mobs_to_place
        ; mobs_per_room = flr(0.5 + to_place/size) - 1 = (2a+b) div 2b - 1
        lda mobs_to_place
        asl
        clc
        adc num_rooms
        sta m_r
        lda #0
        rol
        sta m_r+1
        lda num_rooms
        asl
        sta tmp
        jsr div16_8         ; A = m_r / tmp
        sec
        sbc #1
        sta mobs_per_room   ; may be $ff (= no mobs)
        ; clear the map
        lda #0
        tay
gl_clr  sta TMAP,y
        sta TMAP+$100,y
        sta TMAP+$200,y
        sta TMAP+$300,y
        sta TMAP+$400,y
        sta TMAP+$500,y
        sta TMAP+$600,y
        sta TMAP+$700,y
        sta TMAP+$800,y
        sta TMAP+$900,y
        sta TMAP+$a00,y
        sta TMAP+$b00,y
        sta TMAP+$c00,y
        sta TMAP+$d00,y
        sta TMAP+$e00,y
        sta TMAP+$f00,y
        iny
        bne gl_clr
        ; a hand-made floor replaces the generator
        ldx pl_depth
        lda floor_plan,x
        cmp #$ff
        beq gl_gen
        jsr load_floor
        jmp gl_post
gl_gen  ldx #OV_ROOMS
        jsr ovl
gl_post jsr auto_tile
        jsr make_entities
        ldx #OV_CAST
        jsr ovl
        jmp wall_fix

; A = m_r / tmp (8-bit quotient)
div16_8 lda #0
        ldx #16
dv_l    asl m_r
        rol m_r+1
        rol
        cmp tmp
        bcc dv_s
        sbc tmp
        inc m_r
dv_s    dex
        bne dv_l
        lda m_r
        rts

; delete room X from the room list
room_del
rd_l    inx
        cpx n_rooms
        bcs rd_d
        lda rm_x,x
        sta rm_x-1,x
        lda rm_y,x
        sta rm_y-1,x
        lda rm_w,x
        sta rm_w-1,x
        lda rm_h,x
        sta rm_h-1,x
        lda rm_oob,x
        sta rm_oob-1,x
        lda rm_typ,x
        sta rm_typ-1,x
        lda rm_flr,x
        sta rm_flr-1,x
        jmp rd_l
rd_d    dec n_rooms
        rts

; mset_flr(Y, X, A): C=1 when the tile was floor and is now A
mset_flr
        sta mf_v
        jsr mget
        jsr is_floor
        bne mf_no
        lda mf_v
        jsr mset
        sec
        rts
mf_no   clc
        rts
; Zeroed by clear_ram. Reserve $1d80..$1dff above the text keys.
        .if tc_end > $1d80
        .error "level scratch overlaps text keys"
        .endif
mf_v    = $1d80

; place_mob(Y = x, X = y, A = sprite or 0 for a random mob)
place_mob
        sta pm_id
        stx pm_x
        sty pm_y
        ; mobs = m_anim of non-props available at this depth (rnd consumed always)
        ldx #0
        ldy #2
pm_l    lda m_enabled,y
        beq pm_n
        lda m_prop,y
        bne pm_n
        lda m_depth,y
        cmp pl_depth
        beq pm_a
        bcs pm_n
pm_a    lda m_code,y
        sta pm_list,x
        inx
pm_n    iny
        cpy #NENT+1
        bne pm_l
        lda pm_id
        bne pm_go
        cpx #0
        beq pm_d
        txa
        jsr intrnd
        tax
        lda pm_list,x
        sta pm_id
pm_go   ldx pm_x
        ldy pm_y
        lda pm_id
        jsr mset_flr
        bcc pm_d
        inc mobs_placed
pm_d    rts
pm_id   = mf_v+1
pm_x    = pm_id+1
pm_y    = pm_x+1
pm_list = pm_y+1

; x, y = get_rnd_pos(room u7) -> Y, X
get_rnd_pos
        ldx u7
        lda rm_w,x
        sec
        sbc #2
        jsr intrnd
        clc
        adc rm_x,x
        adc #1
        pha
        lda rm_h,x
        sec
        sbc #2
        jsr intrnd
        clc
        adc rm_y,x
        adc #1
        tax
        pla
        tay
        rts

; place_room(room X): C=1 when the room is done (placed or given up)
place_room
        stx u7
        lda rm_x,x
        sta u0              ; rx
        lda rm_y,x
        sta u1              ; ry
        lda rm_w,x
        sta u2              ; rw
        lda rm_h,x
        sta u3              ; rh
        ; bounds: ry<0 or ry+rh>31 or rx<0 or rx+rw>127
        lda u1
        bmi pr_oob
        clc
        adc u3
        cmp #32
        bcs pr_oob
        lda u0
        bmi pr_oob
        clc
        adc u2
        cmp #128
        bcc pr_in
pr_oob  ldx u7
        inc rm_oob,x
        lda rm_oob,x
        cmp #6
        bcc pr_fail
        lda rm_typ,x
        jsr pool_add
        ldx u7
        jsr room_del
        inc dropped
        inc pr_drop
pr_fail clc
        rts
pr_drop = pm_list+NENT
pr_in   ldx u7
        lda #0
        sta rm_oob,x
        ; interior must be empty
        lda u1
        clc
        adc #1
        sta u5              ; ty
        lda u1
        clc
        adc u3
        sec
        sbc #1
        sta u6              ; last row + 1
        lda u0
        clc
        adc u2
        sec
        sbc #1
        sta u4              ; last column + 1
pr_ic_y lda u5
        cmp u6
        bcs pr_ic_ok
        tax
        lda row_lo,x
        sta ptr
        lda row_hi,x
        sta ptr+1
        ldy u0
        iny
pr_ic_x cpy u4
        bcs pr_ic_nx
        lda (ptr),y
        bne pr_fail2
        iny
        bne pr_ic_x
pr_ic_nx inc u5
        jmp pr_ic_y
pr_fail2 clc
        rts
pr_ic_ok
        ; save the background and draw the room
        lda #0
        sta u6              ; bg index
        lda u1
        sta u5
pr_dy   ldy u0
        sty u4
pr_dx   ldy u4
        ldx u5
        jsr mget
        ldx u6
        sta room_bg,x
        inc u6
        ; tile
        lda #T_FLOOR
        sta tmp+7
        ldx u7
        lda rm_flr,x
        beq pr_fl
        asl
        asl
        adc #28
        jsr get_floor
        sta tmp+7
pr_fl   lda u4
        cmp u0
        beq pr_wall
        lda u5
        cmp u1
        beq pr_wall
        lda u0
        clc
        adc u2
        sec
        sbc #1
        cmp u4
        beq pr_wall
        lda u1
        clc
        adc u3
        sec
        sbc #1
        cmp u5
        bne pr_set
pr_wall lda #T_WALL
        sta tmp+7
pr_set  ldy u4
        ldx u5
        lda tmp+7
        jsr mset
        inc u4
        lda u0
        clc
        adc u2
        cmp u4
        bne pr_dx
        inc u5
        lda u1
        clc
        adc u3
        cmp u5
        bne pr_dy
        ; decorations: chance 0.4 -> rnd(w/2) pots/boxes
        lda #>P_DECO_CHANCE
        ldx #<P_DECO_CHANCE
        jsr chance
        bcc pr_nodec
        lda u2
        jsr intrnd
        lsr
        sta lp2
pr_dec  lda lp2
        beq pr_nodec
        jsr get_rnd_pos
        sty tmp+5
        stx tmp+6
        jsr pot_code
        sta tmp+4
        lda #>P_BODY_CHANCE
        ldx #<P_BODY_CHANCE
        jsr chance
        bcc pr_d1
        ldx #21             ; body
        lda m_code,x
        sta tmp+4
pr_d1   ldy tmp+5
        ldx tmp+6
        lda tmp+4
        jsr mset_flr
        dec lp2
        jmp pr_dec
pr_nodec
        ; spikes from depth 3: chance 0.2 -> 1+rnd(w/2)
        lda pl_depth
        cmp #P_SPIKES_FROM
        bcc pr_nosp
        lda #>P_SPIKES_CHANCE
        ldx #<P_SPIKES_CHANCE
        jsr chance
        bcc pr_nosp
        lda u2
        jsr intrnd
        lsr
        clc
        adc #1
        sta lp2
pr_sp   jsr get_rnd_pos
        lda m_code+13       ; spikes
        jsr mset_flr
        dec lp2
        bne pr_sp
pr_nosp
        ; room centre
        lda u2
        lsr
        clc
        adc u0
        sta rcx
        lda u3
        lsr
        clc
        adc u1
        sta rcy
        ldx u7
        lda rm_typ,x
        cmp #RT_ENTRY
        bne pr_t1
        lda #P_TILE_START
        jsr rset
        ldy rcx
        dey
        ldx rcy
        dex
        lda #T_WALL
        jsr mset
        inx
        jsr mset
        jmp pr_mobs
pr_t1   cmp #RT_BOSS
        bne pr_t2
        lda #27
        ldy u0
        iny
        iny
        ldx u1
        inx
        inx
        jsr place_piece
        lda u0
        clc
        adc #6
        tay
        lda u1
        clc
        adc #3
        tax
        lda #0
        jsr place_piece
        lda m_code+P_BOSS_ID
        jsr rset
        jmp pr_mobs
pr_t2   cmp #RT_EXIT
        bne pr_t3
        lda #P_TILE_EXIT
        jsr rset
        jmp pr_mobs
pr_t3   cmp #RT_POOL
        bne pr_t4
        lda m_code+25       ; well
        jsr rset
        jmp pr_mobs
pr_t4   cmp #RT_SMITHY
        bne pr_t5
        lda m_code+20       ; anvil
        jsr rset
        ldy rcx
        dey
        ldx rcy
        lda #P_TILE_ANVIL_DECO
        jsr mset
        jmp pr_mobs
pr_t5   cmp #RT_SHRINE
        bne pr_t6
        lda m_code+9        ; altar
        jsr rset
        ldy rcx
        iny
        ldx rcy
        lda #P_TILE_ALTAR_DECO
        jsr mset
        jmp pr_mobs
pr_t6   cmp #RT_STORAGE
        bne pr_t7
        lda u2
        jsr intrnd
        sta lp2
pr_st1  lda lp2
        beq pr_st2
        jsr get_rnd_pos
        sty tmp+5
        stx tmp+6
        jsr pot_code
        ldy tmp+5
        ldx tmp+6
        jsr mset
        dec lp2
        jmp pr_st1
pr_st2  lda #1
        sta lp2
pr_st3  lda u2
        sec
        sbc #2
        cmp lp2
        jcc pr_mobs
        lda #>P_SHELF_CHANCE
        ldx #<P_SHELF_CHANCE
        jsr chance
        bcc pr_st4
        lda u0
        clc
        adc lp2
        tay
        ldx #6              ; shelves
        lda m_code,x
        ldx u1
        inx
        jsr mset
pr_st4  inc lp2
        jmp pr_st3
pr_t7   cmp #RT_VAULT
        bne pr_t7b
        jsr vault_fill
        jmp pr_doors
pr_t7b  cmp #RT_TREASURE
        bne pr_t8
        lda u2
        jsr intrnd
        clc
        adc #1
        sta lp2
pr_tr   jsr get_rnd_pos
        lda m_code+13       ; spikes
        jsr mset
        dec lp2
        bne pr_tr
        lda m_code+5        ; chest
        jsr rset
        jmp pr_mobs
pr_t8   ; ordinary room: furniture pieces when at least 6x6
        lda u2
        cmp #6
        bcc pr_mobs
        lda u3
        cmp #6
        bcc pr_mobs
        lda u2
        sec
        sbc #2
        ldx #0
pr_am   cmp #5
        bcc pr_am_d
        sbc #5
        inx
        jmp pr_am
pr_am_d stx lp2             ; amnt
        lda #0
        sta tmp+3           ; ix
pr_pc   lda tmp+3
        cmp lp2
        bcs pr_mobs
        ; piece step*(depth-1)+intrnd(n) at rx+1+intrnd(2)+ix*4, ry+2+intrnd(h-7)
        lda #P_PIECE_RND
        jsr intrnd
        ldx pl_depth
pr_ps   dex
        beq pr_ps2
        clc
        adc #P_PIECE_STEP
        jmp pr_ps
pr_ps2  cmp #P_NPIECES
        bcc pr_ps3
        lda #P_NPIECES-1
pr_ps3  sta tmp+4
        lda #2
        jsr intrnd
        sta tmp+5
        lda tmp+3
        asl
        asl
        clc
        adc tmp+5
        adc u0
        adc #1
        sta tmp+5
        lda u3
        sec
        sbc #7
        bcs pr_pc1
        lda #0
pr_pc1  jsr intrnd
        clc
        adc u1
        adc #2
        tax
        ldy tmp+5
        lda tmp+3
        pha
        lda tmp+4
        jsr place_piece
        pla
        sta tmp+3
        inc tmp+3
        jmp pr_pc
pr_mobs
        lda mobs_placed
        sta u6              ; prev_mobs_placed
        ldx u7
        lda rm_typ,x
        cmp #RT_ENTRY
        beq pr_doors
        lda mobs_per_room
        bmi pr_doors
        beq pr_doors
        sta lp2
pr_mb   jsr get_rnd_pos
        lda #0
        jsr place_mob
        dec lp2
        bne pr_mb
pr_doors
        lda #0
        sta dc
        ; right wall
        lda u0
        clc
        adc u2
        sec
        sbc #1
        sta a0
        sta a2
        lda u1
        sta a1
        clc
        adc u3
        sec
        sbc #1
        sta a3
        jsr door_side
        ; left wall
        lda u0
        sta a0
        sta a2
        lda u1
        sta a1
        clc
        adc u3
        sec
        sbc #1
        sta a3
        jsr door_side
        ; bottom wall
        lda u0
        sta a0
        clc
        adc u2
        sec
        sbc #1
        sta a2
        lda u1
        clc
        adc u3
        sec
        sbc #1
        sta a1
        sta a3
        jsr door_side
        ; top wall
        lda u0
        sta a0
        clc
        adc u2
        sec
        sbc #1
        sta a2
        lda u1
        sta a1
        sta a3
        jsr door_side
        lda dc
        bne pr_done
        ldx u7
        lda rm_typ,x
        cmp #RT_ENTRY
        beq pr_done
        ; no doors: undo the room
        lda #0
        sta lp2
        lda u1
        sta u5
pr_uy   lda u0
        sta u4
pr_ux   ldx lp2
        lda room_bg,x
        inc lp2
        ldy u4
        ldx u5
        jsr mset
        inc u4
        lda u0
        clc
        adc u2
        cmp u4
        bne pr_ux
        inc u5
        lda u1
        clc
        adc u3
        cmp u5
        bne pr_uy
        ldx u7
        lda rm_typ,x
        jsr pool_add
        lda u6
        sta mobs_placed
        inc removed
pr_done sec
        rts

; A = map code of a random container (pot, barrel, crate...)
pot_code
        lda #pots_n
        jsr intrnd
        tax
        lda pots,x
        rts

; rset(A): mset(rcx, rcy, A)
rset    ldy rcx
        ldx rcy
        jmp mset

; get_floor(A = offset): 20% plain floor, else offset+0..2
get_floor
        sta tmp+6
        lda #>P_FLOOR_PLAIN_CHANCE
        ldx #<P_FLOOR_PLAIN_CHANCE
        jsr chance
        bcc gf_1
        lda #T_FLOOR
        rts
gf_1    lda #3
        jsr intrnd
        clc
        adc tmp+6
        rts

; place_piece(A = piece, Y = tx, X = ty)
place_piece
        sta tmp+2
        sty tmp+3
        stx tmp+4
        ; pieces index = p*9, (x*3+y)
        lda tmp+2
        asl
        asl
        asl
        clc
        adc tmp+2
        sta tmp+5
        lda #0
        sta tmp+6           ; x
pp_x    lda #0
        sta tmp+7           ; y
pp_y    ldx tmp+5
        lda pieces,x
        inc tmp+5
        sta pp_op
        cmp #15
        bne pp_1
        lda #T_WALL
        jmp pp_2
pp_1    clc
        adc #63
        sta pp_np
        ; chance(depth/10): +16
        ldx pl_depth
        lda d10_lo,x
        pha
        lda d10_hi,x
        tax
        pla
        jsr chance_xa
        lda pp_np
        bcc pp_2
        adc #15             ; C=1: +16
pp_2    sta pp_np
        lda pp_op
        beq pp_n
        lda tmp+3
        clc
        adc tmp+6
        tay
        lda tmp+4
        clc
        adc tmp+7
        tax
        lda pp_np
        jsr mset
pp_n    inc tmp+7
        lda tmp+7
        cmp #3
        bne pp_y
        inc tmp+6
        lda tmp+6
        cmp #3
        bne pp_x
        rts
pp_op   = pr_drop+1
pp_np   = pp_op+1
; depth/10 in 16.16 (0.1 = $199a)
d10_lo
        .rept 16
        dta <(#*$199a)
        .endr
d10_hi
        .rept 16
        dta >(#*$199a)
        .endr
; chance with X = high, A = low
chance_xa
        pha
        txa
        tay
        pla
        tax
        tya
        jmp chance

; auto_tile(48): walls take the shape of their wall neighbours
; (left 2, right 4, up 1, down 8)
auto_tile
        ldx #0
at_y    lda row_lo,x
        sta ptr
        lda row_hi,x
        sta ptr+1
        ; rows above / below (the map row itself when outside: no wall there)
        lda row_lo-1,x
        sta ptr2
        lda row_hi-1,x
        sta ptr2+1
        cpx #0
        bne at_1
        mwa #at_zero ptr2
at_1    lda row_lo+1,x
        sta sp2
        lda row_hi+1,x
        sta sp2+1
        cpx #31
        bne at_2
        mwa #at_zero sp2
at_2    ldy #0
at_x    lda (ptr),y
        cmp #T_WALL
        bne at_n
        lda #T_WALL
        sta at_nt
        cpy #0
        beq at_r
        dey
        lda (ptr),y
        iny
        jsr at_flag
        bcc at_r
        lda at_nt
        ora #2
        sta at_nt
at_r    cpy #127
        beq at_u
        iny
        lda (ptr),y
        dey
        jsr at_flag
        bcc at_u
        lda at_nt
        ora #4
        sta at_nt
at_u    lda (ptr2),y
        jsr at_flag
        bcc at_d
        lda at_nt
        ora #1
        sta at_nt
at_d    lda (sp2),y
        jsr at_flag
        bcc at_w
        lda at_nt
        ora #8
        sta at_nt
at_w    lda at_nt
        sta (ptr),y
at_n    iny
        bpl at_x
        inx
        cpx #32
        jne at_y
        rts
at_nt   = pp_np+1
; C=1 when tile A has flag 7 (keeps X, Y)
at_flag stx af_x
        tax
        lda tile_flags,x
        asl
        ldx af_x
        rts
af_x    = at_nt+1

; wall_fix: the tile below a wall shows the wall's shadow
wall_fix
        ldx #0
wf_y    lda row_lo,x
        sta ptr
        lda row_hi,x
        sta ptr+1
        lda row_lo+1,x
        sta ptr2
        lda row_hi+1,x
        sta ptr2+1
        ldy #0
wf_x    lda (ptr),y
        jsr at_flag
        bcc wf_n
        lda (ptr2),y
        cmp #1
        bne wf_1
        lda #2
        bne wf_set
wf_1    cmp #0
        bne wf_2
        lda #3
        bne wf_set
wf_2    cmp #32
        bcc wf_n
        cmp #43
        bcs wf_n
        sta tmp
        and #3
        cmp #3
        beq wf_n
        lda tmp
        ora #3
wf_set  sta (ptr2),y
wf_n    iny
        bpl wf_x
        inx
        cpx #31
        bne wf_y
        jmp index_overhangs

; ---------------------------------------------------------- hand-made floors
; load_floor(A = floor map): RLE ($fe count value) from VRAM $3e000 into
; TMAP through the MEMAC window, then back to the blitter list bank.
load_floor
        tax
        lda floor_lo,x
        sta ptr2
        lda floor_hi,x
        lsr
        lsr
        lsr
        lsr
        clc
        adc #$3e
        sta lf_bank
        lda floor_hi,x
        and #$0f
        ora #>MEMW
        sta ptr2+1
        lda lf_bank
        jsr set_bank
        mwa #TMAP sp2
lf_loop jsr lf_byte
        cmp #$fe
        bne lf_one
        jsr lf_byte
        sta lf_n
        jsr lf_byte
        ldx lf_n
lf_run  jsr lf_put
        bcs lf_done
        dex
        bne lf_run
        beq lf_loop
lf_one  jsr lf_put
        bcc lf_loop
lf_done lda bcb_bank
        jmp set_bank
; next byte of the stream -> A (keeps X)
lf_byte ldy #0
        lda (ptr2),y
        inc ptr2
        bne lfb_r
        inc ptr2+1
        pha
        lda ptr2+1
        cmp #>(MEMW+$1000)
        bne lfb_p
        lda #>MEMW
        sta ptr2+1
        inc lf_bank
        lda lf_bank
        stx lf_x
        jsr set_bank
        ldx lf_x
lfb_p   pla
lfb_r   rts
; store A in the map; C=1 when the map is full (keeps X)
lf_put  ldy #0
        sta (sp2),y
        inc sp2
        bne lfp_c
        inc sp2+1
lfp_c   pha
        lda sp2+1
        cmp #>(TMAP+$1000)
        pla                 ; (keeps C)
        rts
lf_bank = af_x+1
lf_n    = lf_bank+1
lf_x    = lf_n+1
        .if lf_x+1 > $1e00
        .error "level scratch overflow"
        .endif
