; ------------------------------------------------------------------
; Bank V: SELECT or TAB shows the whole floor as far as the hero has seen it, a point of ANTIC
; mode A (80 x 48, four colours) for a field.  The floor is 128 fields wide: left and right
; move the map; any other button closes it.
; ------------------------------------------------------------------
MAPT    = SETU                  ; two lines of text
MAPDL   = SETU+$300             ; (PDL, which pic_on_air shows)
MAPBM   = SETL                  ; 32 lines of 32 bytes
MAP_L   = 56                    ; line of the screen where the map begins
MAP_FLOOR = 1                   ; its colours: PF0 floor, PF1 stairs, PF2 wall
MAP_ST  = 2
MAP_WALL = 3

; every tick, before the game's own turn
map_check
        lda state
        beq mc_no
        lda change_state
        ora vmode
        bne mc_no
        lda modal_top
        bpl mc_no
        lda fade_k
        bne mc_no
        lda map_told            ; once: which keys there are
        bne mc_1
        inc map_told
        jsr sb_clear
        mwa #s_map_hint sp
        jsr sb_str
        lda #0
        ldx #127
        jsr show_alert_sb
mc_1    lda map_req
        beq mc_r
        lda #0
        sta map_req
        jmp map_show
mc_no   lda #0                  ; a push at another time does not count
        sta map_req
mc_r    rts
map_told dta 0

map_show
        lda #36
        jsr sfx
        jsr pic_bank_off        ; the screen is off while its memory changes hands
        lda #1
        sta vmode
        lda #0
        sta vdma
        sta commit_req
        lda rtclok
maq_w    cmp rtclok
        beq maq_w
        jsr map_make
        jsr map_text
        ldx #map_dln-1
maq_d    lda map_dl,x
        sta MAPDL,x
        dex
        bpl maq_d
        ; 32 lines, each with its address
        ldx #0
        lda #<MAPBM
        sta dp
        lda #>MAPBM
        sta dp+1
maq_l    lda #$4a
        sta MAPDL+map_dln,x
        lda dp
        sta MAPDL+map_dln+1,x
        lda dp+1
        sta MAPDL+map_dln+2,x
        lda dp
        clc
        adc #32
        sta dp
        bcc maq_l1
        inc dp+1
maq_l1   inx
        inx
        inx
        cpx #96
        bne maq_l
        ldx #map_dl2n-1
maq_e    lda map_dl2,x
        sta MAPDL+map_dln+96,x
        dex
        bpl maq_e
        ; the hero in the middle, if the floor allows
        ldx pl
        lda e_tx,x
        lsr
        lsr
        sec
        sbc #10
        bcs maq_o1
        lda #0
maq_o1   cmp #13
        bcc maq_o2
        lda #12
maq_o2   sta map_o
        jsr map_place
        lda #0
        sta zt                  ; the yellow of the stairs, right for PAL and NTSC
        lda #$1e
        jsr darker
        sta map_c
        lda #>SETF
        sta CHBASE
        lda #$22
        jsr pic_on_air
        lda #$ff
        sta in_armed
        sta next_btn
        lda #0
        sta ticks
maq_f    jsr map_frame
        lda ticks
        beq maq_f
        lda #0
        sta ticks
        inc map_t
        lda map_req
        bne maq_out
        jsr read_buttons
        lda next_btn
        bmi maq_f
        ldx #$ff
        stx next_btn
        cmp #4
        bcs maq_out
        cmp #2
        bcs maq_f
        tax
        lda map_o
        clc
        adc maq_step,x
        cmp #13
        bcs maq_f
        sta map_o
        jsr map_place
        jmp maq_f
maq_out  lda #0
        sta map_req
        sta GRAFP0
        jsr pic_bank_off
        jsr slots_reset
        lda #$ff
        sta next_btn
        sta in_armed
        lda #0
        sta ticks
        sta j_edge
        sta j_fedge
        rts
maq_step dta $ff,1
map_o   dta 0                   ; first byte in sight, 0..12
map_t   dta 0
map_c   dta 0
map_x   dta 0                   ; the hero's place for HPOSP0, 0 out of sight
map_y   dta 0                   ; VCOUNT of the line before his

map_dl  dta $70,$70,$70,$42,a(MAPT),$70,$70
map_dln = *-map_dl
map_dl2 dta $70,$42,a(MAPT+40),$41,a(MAPDL)
map_dl2n = *-map_dl2
        .if map_dln+96+map_dl2n > 128
        .error "the display list of the map"
        .endif

; map_o -> the addresses of the lines and the hero's place
map_place
        ldx #0
        lda map_o
mpq_1    sta MAPDL+map_dln+1,x
        clc
        adc #32
        inx
        inx
        inx
        cpx #96
        bne mpq_1
        ldy pl
        lda map_o
        asl
        asl
        sta zt
        lda e_tx,y
        sec
        sbc zt
        bcc mpq_no
        cmp #80
        bcs mpq_no
        asl
        adc #48
        dta $2c
mpq_no   lda #0
        sta map_x
        lda e_ty,y
        asl
        adc #MAP_L/2-1
        sta map_y
        rts

; one frame: the colours and the hero, a point of player 0
map_frame
mf_0    lda VCOUNT
        cmp #10
        bcs mf_0
        lda #0
        sta COLPF2
        lda #$0c
        sta COLPF1
        lda map_x
        sta HPOSP0
        ldx #$0e                ; he blinks
        lda map_t
        and #8
        bne mf_1
        ldx pmsh
mf_1    stx COLPM0
        ldx map_y
mf_2    lda VCOUNT
        cmp #MAP_L/2-4
        bne mf_2
        lda shade+CS_MAP*4
        sta COLPF0
        lda map_c
        sta COLPF1
        lda shade+CS_MAP*4+2
        sta COLPF2
mf_3    cpx VCOUNT
        bne mf_3
        sta WSYNC
        sta WSYNC
        lda #$c0
        sta GRAFP0
        ldx #4
mf_4    sta WSYNC
        dex
        bne mf_4
        stx GRAFP0
mf_5    lda VCOUNT
        cmp #[MAP_L+128]/2+1
        bcc mf_5
        lda #0
        sta COLPF2
        lda #$0c
        sta COLPF1
mf_6    lda VCOUNT
        cmp #104
        bcc mf_6
        rts

; the floor -> MAPBM
map_make
        mwa #TMAP tp
        mwa #FOG fpm
        mwa #MAPBM dp
        ldx #32
mm_row  stx zt
        ldy #0
        sty zt+2                ; byte of the line
mm_byte lda #4
        sta zt+1
mm_f    lda (fpm),y
        cmp #2
        lda #0
        bcs mm_p                ; never seen
        lda (tp),y
        beq mm_p
        cmp #P_TILE_EXIT
        beq mm_st
        cmp #P_TILE_START
        beq mm_st
        and #$f0
        cmp #48
        lda #MAP_WALL
        bcs mm_w
mm_fl   lda #MAP_FLOOR
        bne mm_p
mm_w    lda (tp),y
        cmp #64
        lda #MAP_WALL
        bcs mm_fl
        bcc mm_p
mm_st   lda #MAP_ST
mm_p    asl zt+3
        asl zt+3
        ora zt+3
        sta zt+3
        iny
        dec zt+1
        bne mm_f
        sty zt+1
        ldy zt+2
        sta (dp),y
        inc zt+2
        ldy zt+1
        bpl mm_byte             ; 128 fields
        lda tp
        clc
        adc #128
        sta tp
        sta fpm
        bcc mm_1
        inc tp+1
        inc fpm+1
mm_1    lda dp
        clc
        adc #32
        sta dp
        bcc mm_2
        inc dp+1
mm_2    ldx zt
        dex
        bne mm_row
        rts
fpm     = op
        .if <TMAP || <FOG || <MAPBM
        .error "the map wants whole pages"
        .endif

; "Pieterko n" above, what is what below
map_text
        ldx #79
        lda #0
mt_1    sta MAPT,x
        dex
        bpl mt_1
        jsr sb_clear
        mwa #s_floor sp
        jsr sb_str
        lda pl_depth
        jsr sb_num
        jsr sb_end
        lda #40
        sec
        sbc sb_n
        lsr
        tay
        ldx #0
mt_2    lda strbuf,x
        cmp #$ff
        beq mt_3
        sta MAPT,y
        iny
        inx
        bne mt_2
mt_3    ldx #39
mt_4    lda s_map_key,x
        sta MAPT+40,x
        dex
        bpl mt_4
        rts
        icl 'gen/maptext.asm'
