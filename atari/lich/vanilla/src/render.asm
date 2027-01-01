; ------------------------------------------------------------------
; The dungeon on ANTIC 4.  A field is 8 colour clocks by 16 lines: two characters, whose upper
; halves are in one character set and lower halves in another (the display interrupt changes the
; set on every line), so a set holds 64 fields.  The pictures come from the cartridge when
; they are needed: a slot is either a field of the map, lit or remembered, or a field
; composed of its floor and everything that stands on it.  New pictures go only to slots that are
; not on the screen, and the two screens are swapped in the vertical blank: nothing flickers.
; ------------------------------------------------------------------
MAXOV   = 28                ; fields with something on them
MAXPC   = 72                ; pictures in them
F_DIM   = 1                 ; flags of a picture: remembered, hit, accent colour
F_FLASH = 2
F_ACC   = $80
DOT     = $ff               ; bank of a particle: si = colour
VIEW_X  = 10                ; the camera's field is the 11th of 20 across
VIEW_Y  = 5                 ; and the 6th of 11 down

view_dirty dta 1            ; the map or the fog has changed
base_cx dta $80             ; what base was made for
base_cy dta $80
basegen dta 0
bufgen  dta 0,0             ; the base that the two screens show
ub_n    dta 0,0             ; their fields that differ from it
ub_cell :2*MAXOV dta 0
ub_lo   :2*MAXOV dta 0
ub_hi   :2*MAXOV dta 0
ov_n    dta 0
ov_cell :MAXOV dta 0
ov_lo   :MAXOV dta 0
ov_hi   :MAXOV dta 0
ov_k0   :MAXOV dta 0
ov_k1   :MAXOV dta 0
ov_lit  :MAXOV dta 0           ; 1: something in sight is on it
ov_k2   :MAXOV dta 0
ov_k3   :MAXOV dta 0
ov_bg   :MAXOV dta 0
ov_fst  :MAXOV dta 0
ov_lst  :MAXOV dta 0
ov_inv  :MAXOV dta 0
pc_n    dta 0
pc_nx   :MAXPC dta 0
pc_b    :MAXPC dta 0
pc_i    :MAXPC dta 0
pc_dx   :MAXPC dta 0
pc_dy   :MAXPC dta 0
pc_f    :MAXPC dta 0
ovh_n   dta 0               ; tall things: the field above them, their upper half
MAXOVH  = 16
ovh_col :MAXOVH dta 0
ovh_spr :MAXOVH dta 0
ovh_pg  :MAXOVH dta 0
ovh_f   :MAXOVH dta 0
ovh_row :MAXOVH dta 0
vi_at   dta 5
by_key  :32 dta 5            ; composed field: 5 bits of its key -> slot
crowd   dta 0               ; >0: too many things for the slots, the remembered ones are left out
lost    dta 0               ; pictures for which there was no slot (tests)
sl_st   :SLOTS dta 0        ; 1: base shows it
sl_use  :SLOTS dta 0        ; number of the last drawing with it
mul21   :GH dta #*GW
row50l  :GH dta <(#*STRIDE+4)
row50h  :GH dta >(#*STRIDE+4)

; the map or the fog has changed: the old names of the VBXE version
bake_tile
clear_map
        lda #1
        sta view_dirty
        rts

; ---------------------------------------------------------- the camera
; camtx, camty follow the hero; -> cx, cy, fx, fy
camera  ldx pl
        lda camtx
        sec
        sbc #2
        bmi ca_1
        cmp e_tx,x
        bcc ca_1
        beq ca_1
        dec camtx
        jmp ca_m
ca_1    lda camtx
        clc
        adc #2
        cmp e_tx,x
        bcs ca_2
        inc camtx
        jmp ca_m
ca_2    lda camty
        sec
        sbc #1
        bmi ca_3
        cmp e_ty,x
        bcc ca_3
        beq ca_3
        dec camty
        jmp ca_m
ca_3    lda camty
        clc
        adc #1
        cmp e_ty,x
        bcs ca_s
        inc camty
ca_m    lda #1
        sta move_cam
ca_s    jsr ent_off             ; ox2, oy2 of the hero
        lda ox2
        ora oy2
        bne ca_4
        sta move_cam
ca_4    lda move_cam
        beq ca_still
        lda modal_top           ; an open window: the map rests
        bpl ca_still
        lda ox2
        and #7
        sta fx
        lda ox2
        jsr asr3
        clc
        adc camtx
        sec
        sbc #VIEW_X
        sta cx
        lda oy2
        and #15
        sta fy
        lda oy2
        jsr asr3
        cmp #$80
        ror
        clc
        adc camty
        sec
        sbc #VIEW_Y
        sta cy
        rts
ca_still
        lda #0
        sta fx
        sta fy
        lda camtx
        sec
        sbc #VIEW_X
        sta cx
        lda camty
        sec
        sbc #VIEW_Y
        sta cy
        rts
asr3    cmp #$80
        ror
        cmp #$80
        ror
        cmp #$80
        ror
        rts
; ox2, oy2 = distance of entity X from its field, in colour clocks and lines
ent_off lda e_oxh,x
        sta ox2
        lda e_oyl,x
        asl
        lda e_oyh,x
        rol
        sta oy2
        rts

; ---------------------------------------------------------- the static picture
base_build
        inc basegen
        lda #0
        sta view_dirty
        sta ovh_n
        sta bi
        lda cx
        sta base_cx
        lda cy
        sta base_cy
        sta bty
        ldx #SLOTS-1
bb_o    lda sl_st,x             ; what the old one showed may still be on the screen
        beq bb_o1
        lda tick
        sta sl_use,x
        lda #0
        sta sl_st,x
bb_o1   dex
        bne bb_o
        lda #0
        sta arow
bb_row  lda bty
        cmp #32
        bcs bb_void
        tax
        lda row_lo,x
        sta tp
        sta fp
        lda row_hi,x
        sta tp+1
        clc
        adc #>(FOG-TMAP)
        sta fp+1
        lda cx
        sta btx
        lda #GW
        sta acol
bb_cell ldy btx
        bmi bb_blank
        lda (fp),y
        cmp #2
        bcs bb_blank
        lsr
        ror                     ; $80: only remembered
        ora (tp),y
        sta bkey
        and #$7f
        tay
        lda tile_at,y
        bne bb_spec
bb_key  lda bkey
        tay
        and #$40
        bne bb_key1
        tya
        bpl bb_same
        eor #$c0
bb_same tay
        lda same_as,y
        beq bb_blank
        tay
bb_key1 lda stat_slot,y
        bmi bb_need
        tay
bb_got  lda #1
        sta sl_st,y
        tya
        asl
        ldx bi
        sta base,x
bb_nx   inc btx
        inc bi
        dec acol
        bne bb_cell
bb_rn   inc bty
        inc arow
        lda arow
        cmp #GH
        bne bb_row
        rts
bb_blank
        ldx bi
        lda #0
        sta base,x
        beq bb_nx
bb_void ldx bi
        ldy #GW
        lda #0
bb_v    sta base,x
        inx
        dey
        bne bb_v
        stx bi
        jmp bb_rn
bb_need tya
        jsr slot_field
        jmp bb_got
; floors under walls may carry a torch or a banner, tall things rise into the field above
bb_spec bmi bb_tall
        jsr decor
        sta bkey
        jmp bb_key
bb_tall ldx ovh_n
        cpx #MAXOVH
        bcs bb_key
        lda arow
        beq bb_key
        sec
        sbc #1
        sta ovh_row,x
        lda #GW
        sec
        sbc acol
        sta ovh_col,x
        lda bkey
        and #$7f
        jsr tall_find
        ldy ovh_n
        lda tall_top,x
        sta ovh_spr,y
        lda tall_page,x
        sec
        sbc #1
        sta ovh_pg,y
        lda bkey
        asl
        lda #0
        rol
        sta ovh_f,y             ; F_DIM
        inc ovh_n
        jmp bb_key

; A = map code: C=1 and X = its number among the tall things
tall_find
        ldx #NTALL
tf_l    dex
        bmi tf_no
        cmp tall_base,x
        bne tf_l
        sec
        rts
tf_no   clc
        rts

; torches and banners: bkey -> the code of the decorated tile, or itself
; (scenery.asm of the VBXE version: every fifth front wall, its foot on the floor below)
decor   and #1
        sta gk                  ; 1: this is the floor below a front wall
        ldx bty
        ldy btx
        lda bkey
        and #$7f
        sta gpx
        lda gk
        beq de_wall
        dex
        bmi de_no
        jsr mget
        cmp #54
        beq dcr_pos
        cmp #55
        beq dcr_pos
de_no   lda bkey
        rts
de_wall inx
        jsr mget
        cmp #2
        beq de_wp
        cmp #35
        beq de_wp
        cmp #39
        beq de_wp
        cmp #43
        bne de_no
de_wp   ldx bty
dcr_pos  stx zt                  ; the row of the wall
        txa
        asl
        adc btx
        ldy #0
de_mod  cmp #5
        bcc de_rem
        sbc #5
        iny
        bne de_mod
de_rem  cmp #2
        bne de_no
        tya
        clc
        adc zt
        and #1                  ; torch or banner
        sta zt
        ldx #5
de_f    lda decor_of,x
        cmp gpx
        beq de_is
        dex
        bpl de_f
        bmi de_no
de_is   txa
        asl
        ora zt
        adc #DECOR_CODE         ; (C=0)
        sta zt
        lda bkey
        and #$80
        ora zt
        rts
decor_of dta 54,55,2,35,39,43
DECOR_CODE = 108                ; 12 codes that the map does not use

; ---------------------------------------------------------- slots
; Y = a slot for the field A (map code | 128), filled
slot_field
        sta bkey
        jsr victim
        bcs sf_ok
        inc lost                ; nothing is free: show something like it
        lda bkey
        and #$7f
        ldy #1
        cmp #48
        bcc sf_f
        iny
sf_f    lda bkey                ; slots 1 and 2 hold floor and wall, 3 and 4 remembered
        bpl sf_r
        iny
        iny
sf_r    rts
sf_ok   lda #1
        sta sl_ty,y
        lda bkey
        sta sl_k0,y
        sty slot
        tax
        tya
        sta stat_slot,x
        lda bkey
        jsr fetch_field
        ldy slot
        jsr put_slot
        ldy slot
        rts

; Y = a slot not used for a while, C=0 when all are in sight.  The search goes on where the last
; one ended: first for one of 12 drawings ago, then for any that is not on the screen.
victim  lda #12
vi_a    sta vag
        ldx vi_at
        ldy #SLOTS-5
vi_l    inx
        cpx #SLOTS
        bcc vi_1
        ldx #5                  ; (0 black, 1-4 the emergency tiles)
vi_1    lda sl_st,x
        bne vi_n
        lda tick
        sec
        sbc sl_use,x
        cmp vag                 ; 0 this drawing, 1 on the screen now
        bcs vi_got
vi_n    dey
        bne vi_l
        lda vag
        cmp #2
        beq vi_no
        lda #2
        bne vi_a
vi_got  stx vi_at
        txa
        tay
        lda sl_ty,y
        cmp #1
        bne vi_2
        ldx sl_k0,y
        lda #$ff
        sta stat_slot,x
vi_2    lda #0
        sta sl_ty,y
        sec
        rts
vi_no   clc
        rts

; field A (map code | 128; $ff black) -> cb
fetch_field
        cmp #$ff
        beq ff_black
        pha
        and #$7f
        sta ip+1
        lda #0
        lsr ip+1
        ror
        lsr ip+1
        ror
        lsr ip+1
        ror
        sta ip
        lda ip+1
        ora #$a0
        sta ip+1
        ldx lair
        stx hwb
        sta CART,x
        ldy #31
        pla
        bmi ff_dim
ff_l    lda (ip),y
        sta cb,y
        dey
        lda (ip),y
        sta cb,y
        dey
        bpl ff_l
        jmp bank_back
ff_dim  lda (ip),y
        lsr
        and #$55
        sta cb,y
        dey
        bpl ff_dim
        jmp bank_back
ff_black
        lda #0
        ldx #31
ff_b    sta cb,x
        dex
        bpl ff_b
        rts

; cb -> the characters of slot Y
put_slot
        tya
        asl
        asl
        asl
        asl
        sta pu_1+1
        sta pu_3+1
        ora #8
        sta pu_2+1
        sta pu_4+1
        tya
        lsr
        lsr
        lsr
        lsr
        ora #>SETU
        sta pu_1+2
        sta pu_2+2
        eor #[>SETU]^[>SETL]
        sta pu_3+2
        sta pu_4+2
        ldx #7
ps_l    lda cb,x
pu_1    sta SETU,x
        lda cb+16,x
pu_2    sta SETU,x
        lda cb+8,x
pu_3    sta SETL,x
        lda cb+24,x
pu_4    sta SETL,x
        dex
        bpl ps_l
        rts

; a new lair: every picture of the map is another one now
slots_reset
        ldx #0
        lda #$ff
srs_1    sta stat_slot,x
        sta hint,x
        inx
        bne srs_1
        ldx #SLOTS-1
sr_2    lda #0
        sta sl_ty,x
        sta sl_st,x
        lda tick
        sec
        sbc #100
        sta sl_use,x
        dex
        bpl sr_2
        lda #$ff
        ldy #0
        jsr sr_put
        lda #1                  ; slots 1 to 4: see slot_field
        ldy #1
        jsr sr_put
        lda #48
        ldy #2
        jsr sr_put
        lda #$81
        ldy #3
        jsr sr_put
        lda #48+128
        ldy #4
        jsr sr_put
        jmp clear_map
sr_put  sty slot
        jsr fetch_field
        ldy slot
        jmp put_slot

; ---------------------------------------------------------- things on the fields
ov_clear
        lda crowd
        beq oc_0
        dec crowd
oc_0
        ldx ov_n
        beq oc_r
oc_1    ldy ov_cell-1,x
        lda #0
        sta ovx,y
        dex
        bne oc_1
        stx ov_n
oc_r    stx pc_n
        rts

; the picture sb, si, sf with its upper left corner adx, ady (0..7, 0..15) inside field acol, arow
place   jsr piece
        lda adx
        beq pl_d
        sec
        sbc #8
        sta adx
        inc acol
        jsr piece
        lda ady
        jeq plc_r
        sec
        sbc #16
        sta ady
        inc arow
        jsr piece
        dec acol
        lda adx
        clc
        adc #8
        sta adx
        jmp piece
pl_d    lda ady
        jeq plc_r
        sec
        sbc #16
        sta ady
        inc arow
        ; fall into piece
piece   ldy crowd
        beq pi_all
        lda sf
        lsr                     ; F_DIM
        jcs plc_r
pi_all  ldy arow
        cpy #GH
        jcs plc_r
        lda acol
        cmp #GW
        jcs plc_r
        adc mul21,y
        tay
; the same for field Y with row arow
piece_y ldx ovx,y
        bne pi_have
        ldx ov_n
        cpx #MAXOV
        jcs pi_lost
        inc ov_n
        tya
        sta ov_cell,x
        sty scell
        ldy arow
        lda acol
        asl
        adc row50l,y
        sta ov_lo,x
        lda row50h,y
        adc #0
        sta ov_hi,x
        ldy scell
        txa
        adc #1
        sta ovx,y
        lda base,y
        lsr
        tay
        lda #$ff
        cpy #0
        beq pi_bg
        lda sl_k0,y
        cpy #5
        bcs pi_bg
        lda emerg-1,y
pi_bg   sta ov_bg,x
        lda #0
        sta ov_k0,x
        sta ov_k1,x
        sta ov_k2,x
        sta ov_k3,x
        sta ov_inv,x
        sta ov_lit,x
        lda #$ff
        sta ov_fst,x
        inx
pi_have dex
        ldy pc_n
        cpy #MAXPC
        jcs pi_lost
        inc pc_n
        lda ov_fst,x
        bpl pi_app
        tya
        sta ov_fst,x
        bpl pi_lnk
pi_app  sty zt
        ldy ov_lst,x
        lda zt
        sta pc_nx,y
        tay
pi_lnk  tya
        sta ov_lst,x
        lda #$ff
        sta pc_nx,y
        lda sf
        sta pc_f,y
        lsr                     ; F_DIM
        bcs pi_dim
        lda #1
        sta ov_lit,x
pi_dim  lda sf
        and #F_ACC
        ora ov_inv,x
        sta ov_inv,x
        lda adx
        sta pc_dx,y
        lda ady
        sta pc_dy,y
        lda sb
        sta pc_b,y
        lda si
        sta pc_i,y
        ; The key of the field: what is on it, in this order.  Each of the four bytes is
        ; turned by three bits, mixed with the one before and gets one property of the picture:
        ; a field with one picture never has another's key, with several only by rare chance.
        ; (The carry is clear after each turn.)
        lda adx                 ; -6..6, even: bits 4 to 6
        and #14
        asl
        asl
        asl
        eor sf
        sta zt
        lda ov_k0,x
        asl
        adc #0
        asl
        adc #0
        asl
        adc #0
        adc si
        sta ov_k0,x
        lda ov_k1,x
        asl
        adc #0
        asl
        adc #0
        asl
        adc #0
        eor ov_k0,x
        adc sb
        sta ov_k1,x
        lda ov_k2,x
        asl
        adc #0
        asl
        adc #0
        asl
        adc #0
        eor ov_k1,x
        adc ady
        sta ov_k2,x
        lda ov_k3,x
        asl
        adc #0
        asl
        adc #0
        asl
        adc #0
        eor ov_k2,x
        adc zt
        sta ov_k3,x
plc_r    rts
pi_lost lda #120
        sta crowd
        inc lost
        rts
emerg   dta 1,48,$81,48+128

; ---------------------------------------------------------- composing
; give every field of the list its slot and write it into the screen
ov_show lda #1                  ; first what is in sight: when there are too few slots, things
        sta os_lit              ; that are only remembered are left out
os_pass lda #0
        sta ovi
os_l    ldx ovi
        cpx ov_n
        jcs os_end
        lda ov_lit,x
        cmp os_lit
        jne os_skip
        ldy ov_cell,x
        sty scell
        lda hint,y              ; as in the last drawing?
        bmi os_find
        tay
        jsr os_cmp
        jeq os_have
os_find lda ov_k3,x             ; the last slot with this key
        and #31
        tay
        lda by_key,y
        tay
        jsr os_cmp
        jeq os_have
        jsr victim
        bcs os_new
        ldx ovi                 ; no room: the slot that shows this field now gets the new
        ldy scell               ; picture, a moment before the screens are swapped
        lda hint,y
        bmi os_bare
        tay
        lda sl_ty,y
        cmp #2
        bne os_bare
        lda tick
        sec
        sbc sl_use,y
        cmp #1
        beq os_new
os_bare ldy os_lit              ; or the bare field
        bne os_b1
        inc lost_dim
        jmp os_b2
os_b1   lda #120
        sta crowd
        inc lost
os_b2
        ldy scell
        lda base,y
        jmp os_put
os_new  sty slot
        ldx ovi
        lda #2
        sta sl_ty,y
        lda ov_k0,x
        sta sl_k0,y
        lda ov_k1,x
        sta sl_k1,y
        lda ov_k2,x
        sta sl_k2,y
        lda ov_k3,x
        sta sl_k3,y
        and #31
        tax
        tya
        sta by_key,x
        ldx ovi
        lda ov_bg,x
        sta sl_kb,y
        jsr compose
        ldx ovi
        ldy slot
os_have lda tick
        sta sl_use,y
        tya
        ldy scell
        sta hint,y
        asl
        ora ov_inv,x
os_put  pha
        lda ov_lo,x
        sta dp
        lda ov_hi,x
        ldy back
        clc
        adc scr_hi,y
        sta dp+1
        pla
        ldy #0
        sta (dp),y
        ora #1
        iny
        sta (dp),y
os_skip inc ovi
        jmp os_l
os_end  dec os_lit
        jpl os_pass
        rts
os_lit  dta 0
lost_dim dta 0
; Z=1: slot Y holds field X of the list
os_cmp  lda sl_ty,y
        cmp #2
        bne oc_no
        lda sl_k0,y
        cmp ov_k0,x
        bne oc_no
        lda sl_k1,y
        cmp ov_k1,x
        bne oc_no
        lda sl_k2,y
        cmp ov_k2,x
        bne oc_no
        lda sl_k3,y
        cmp ov_k3,x
        bne oc_no
        lda sl_kb,y
        cmp ov_bg,x
oc_no   rts
scr_hi  dta >SCR0,>SCR1
        .if <SCR0 || <SCR1
        .error "the screens must start on a page"
        .endif

; field X of the list -> slot
compose lda ov_fst,x
        sta pcs
        lda ov_bg,x
        jsr fetch_field
co_l    ldx pcs
        bmi co_done
        lda pc_b,x
        cmp #DOT
        bne co_pic
        ; a particle: one pixel two lines high
        lda pc_dy,x
        and #14
        ldy pc_dx,x
        cpy #4
        bcc co_d1
        ora #16
co_d1   sta zt
        tya
        and #3
        tay
        lda pc_i,x
        ldx zt
        and dot_m,y
        sta zt
        lda cb,x
        and dot_o,y
        ora zt
        sta cb,x
        sta cb+1,x
        jmp cmp_n
co_pic  jsr blend
cmp_n    ldx pcs
        lda pc_nx,x
        sta pcs
        jmp co_l
co_done ldy slot
        jmp put_slot
dot_m   dta $c0,$30,$0c,$03
dot_o   dta $3f,$cf,$f3,$fc

; picture X (pc_*) over cb.  A picture in the cartridge: 16 left bytes, 16 right ones, and
; the same again with %11 for every pixel that covers.
blend   lda pc_i,x
        sta ip+1
        lda #0
        lsr ip+1
        ror
        lsr ip+1
        ror
        sta ip
        sta op
        lda ip+1
        ora #$a0
        sta ip+1
        sta op+1
        lda pc_dx,x
        sta adx
        lda pc_dy,x
        sta ady
        lda pc_f,x
        and #F_DIM|F_FLASH
        sta sf
        ldy pc_b,x
        sty hwb
        sta CART,y
        ora adx
        jne bl_far
        ; the quick way: nothing to shift or to recolour
        lda op
        clc
        adc #32                 ; (never a carry: 64 bytes each)
        sta op
        lda ady
        bne bl_y
        ldy #15
bl_1    lda (op),y
        beq bl_2
        eor #$ff
        and cb,y
        ora (ip),y
        sta cb,y
bl_2    dey
        bpl bl_1
        ldy #31
bl_3    lda (op),y
        beq bl_4
        eor #$ff
        and cb,y
        ora (ip),y
        sta cb,y
bl_4    dey
        cpy #15
        bne bl_3
        jmp bank_back
bl_y    bmi bl_up
        ; rows 0..15-dy go to dy..15
        sta tp                  ; ip, op - dy
        lda ip
        sec
        sbc tp
        sta ip
        bcs bl_y1
        dec ip+1
bl_y1   lda op
        sec
        sbc tp
        sta op
        bcs bl_y2
        dec op+1
bl_y2   ldy #15
        jsr bl_rows
        ldy #31
        lda tp
        ora #16
        sta tp
        jsr bl_rows
        jmp bank_back
; rows Y down to tp
bl_rows lda (op),y
        eor #$ff
        and cb,y
        ora (ip),y
        sta cb,y
        cpy tp
        beq bl_rr
        dey
        jmp bl_rows
bl_rr   rts
bl_up   ; rows -dy..15 go to 0..15+dy
        eor #$ff
        clc
        adc #1
        sta tp
        clc
        adc ip
        sta ip
        bcc bl_u1
        inc ip+1
bl_u1   lda op
        clc
        adc tp
        sta op
        bcc bl_u2
        inc op+1
bl_u2   lda #15
        sec
        sbc tp
        tay
        pha
        lda #0
        sta tp
        jsr bl_rows
        pla
        ora #16
        tay
        lda #16
        sta tp
        jsr bl_rows
        jmp bank_back

; the long way: picture -> PCSBUF, recoloured and shifted, then over cb
bl_far  ldy #63
        lda sf
        and #F_FLASH
        bne bf_fl
        lda sf
        bne bf_dim
bf_l    lda (ip),y
        sta PCSBUF,y
        dey
        bpl bf_l
        bmi bf_sh
bf_dim  lda (ip),y
        cpy #32
        bcs bf_d1
        lsr
        and #$55
bf_d1   sta PCSBUF,y
        dey
        bpl bf_dim
        bmi bf_sh
bf_fl   lda (ip),y
        sta PCSBUF,y
        and #$aa
        sta PCSBUF-32,y
        dey
        cpy #31
        bne bf_fl
bf_sh   lda bank
        tax
        stx hwb
        sta CART,x
        lda adx
        jeq bf_out
        jmi bf_left
        cmp #4
        bcc bf_r2
        pha                     ; right by a whole byte
        ldx #15
bf_r4   lda PCSBUF,x
        sta PCSBUF+16,x
        lda PCSBUF+32,x
        sta PCSBUF+48,x
        lda #0
        sta PCSBUF,x
        sta PCSBUF+32,x
        dex
        bpl bf_r4
        pla
        and #3
        jeq bf_out
bf_r2   ldx #47                 ; right by half a byte
bf_r3   cpx #32
        bcs bf_r5
        cpx #16
        bcc bf_r5
        ldx #15
bf_r5   lda PCSBUF,x
        and #15
        asl
        asl
        asl
        asl
        sta zt
        lda PCSBUF,x
        lsr
        lsr
        lsr
        lsr
        sta PCSBUF,x
        lda PCSBUF+16,x
        lsr
        lsr
        lsr
        lsr
        ora zt
        sta PCSBUF+16,x
        dex
        bpl bf_r3
        jmp bf_out
bf_left cmp #$fd
        bcs bf_l2               ; -2
        pha
        ldx #15
bf_l4   lda PCSBUF+16,x
        sta PCSBUF,x
        lda PCSBUF+48,x
        sta PCSBUF+32,x
        lda #0
        sta PCSBUF+16,x
        sta PCSBUF+48,x
        dex
        bpl bf_l4
        pla
        and #3
        beq bf_out
bf_l2   ldx #47
bf_l3   cpx #32
        bcs bf_l5
        cpx #16
        bcc bf_l5
        ldx #15
bf_l5   lda PCSBUF+16,x
        lsr
        lsr
        lsr
        lsr
        sta zt
        lda PCSBUF,x
        asl
        asl
        asl
        asl
        ora zt
        sta PCSBUF,x
        lda PCSBUF+16,x
        asl
        asl
        asl
        asl
        sta PCSBUF+16,x
        dex
        bpl bf_l3
bf_out  ; rows from ady
        ldx #0                  ; row of the picture, row of the field
        ldy ady
        bpl bf_o1
        tya
        eor #$ff
        clc
        adc #1
        tax
        ldy #0
bf_o1   lda PCSBUF+32,x
        beq bf_o2
        eor #$ff
        and cb,y
        ora PCSBUF,x
        sta cb,y
bf_o2   lda PCSBUF+48,x
        beq bf_o3
        eor #$ff
        and cb+16,y
        ora PCSBUF+16,x
        sta cb+16,y
bf_o3   iny
        cpy #16
        bcs bf_r
        inx
        cpx #16
        bne bf_o1
bf_r    rts

; ---------------------------------------------------------- the screen
; the static picture goes into the screen being drawn
buf_base
        ldx back
        lda bufgen,x
        cmp basegen
        beq bu_few
        lda basegen
        sta bufgen,x
        lda #0
        sta ub_n,x
        lda scr_hi,x
        sta dp+1
        lda #4
        sta dp
        ldx #0
        lda #GH
        sta zt
bu_row  ldy #0
bu_c    lda base,x
        sta (dp),y
        iny
        ora #1
        sta (dp),y
        iny
        inx
        cpy #GW*2
        bne bu_c
        lda dp
        clc
        adc #STRIDE
        sta dp
        bcc bu_r1
        inc dp+1
bu_r1   dec zt
        bne bu_row
        rts
bu_few  lda ub_n,x              ; only what had something on it
        beq bu_r
        clc
        adc ub_first,x
        sta zt+1
        lda ub_first,x
        sta zt
        lda #0
        sta ub_n,x
bu_f    ldx zt
        lda ub_lo,x
        sta dp
        lda ub_hi,x
        sta dp+1
        ldy ub_cell,x
        lda base,y
        ldy #0
        sta (dp),y
        iny
        ora #1
        sta (dp),y
        inc zt
        lda zt
        cmp zt+1
        bne bu_f
bu_r    rts
ub_first dta 0,MAXOV
; remember which fields differ
buf_note
        ldx back
        lda ov_n
        sta ub_n,x
        beq bu_r
        ldy ub_first,x
        ldx #0
bn_l    lda ov_cell,x
        sta ub_cell,y
        lda ov_lo,x
        sta ub_lo,y
        lda ov_hi,x
        stx zt
        ldx back
        clc
        adc scr_hi,x
        ldx zt
        sta ub_hi,y
        iny
        inx
        cpx ov_n
        bne bn_l
        rts
