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
        sta mobs_placed
        ldx #FV_END-FV-1
gl_fv   sta FV,x
        dex
        bpl gl_fv
        ; mobs_to_place = the floor's monster budget
        lda diff                ; sixteen bytes per difficulty
        asl
        asl
        asl
        asl
        ora pl_depth
        tax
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
gl_post ldx #OV_TILE
        jsr ovl
        jsr make_entities
        ldx #OV_CAST
        jsr ovl
        ldx #OV_FIX
        jmp ovl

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

; Zeroed by clear_ram. Reserve $1d80..$1dff above the text keys.
        .if tc_end > $1d80
        .error "level scratch overlaps text keys"
        .endif
mf_v    = $1d80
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
