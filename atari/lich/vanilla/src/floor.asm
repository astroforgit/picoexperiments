; ------------------------------------------------------------------
; The floor left last waits in the RAM under the cartridge ($a000-$bfff), so the stairs lead
; back to it as it was.  A byte per tile with the map code and "seen" in bit 7; then the
; entities, as many bytes of each as its kind needs; and the variables of the floor.
; Also here: copies out of the cartridge, which cannot run in the cartridge itself.
; ------------------------------------------------------------------
STORE   = $a000
ST_ENT  = STORE+$1000
ST_FV   = STORE+$1fe0
FS_PROP = 11                    ; values kept of a prop, and of a monster
FS_MOB  = 21
fs_tab_lo dta <e_id,<e_tx,<e_ty,<e_hp,<e_fl,<e_fbase,<e_frame,<e_nfr,<e_logic,<e_pg,<e_chg
        dta <e_hpmax,<e_atk,<e_pois,<e_conf,<e_para,<e_t,<e_dir,<e_fmode,<e_gx,<e_gy
fs_tab_hi dta >e_id,>e_tx,>e_ty,>e_hp,>e_fl,>e_fbase,>e_frame,>e_nfr,>e_logic,>e_pg,>e_chg
        dta >e_hpmax,>e_atk,>e_pois,>e_conf,>e_para,>e_t,>e_dir,>e_fmode,>e_gx,>e_gy

; go to floor X; the one left stays in memory
change_floor
        stx cf_new
        jsr floor_swap
        ldx mem_depth
        lda pl_depth
        sta mem_depth
        lda cf_new
        sta pl_depth
        lda #0
        sta go_up
        cpx cf_new
        beq mnl_back
        sta q_carry
        jsr make_new_level
        ldy diff                ; some rest on every new floor
        lda df_rest,y
        beq cf_nr
        tay
        ldx pl
        lda e_hpmax,x
cf_half lsr
        dey
        bne cf_half
        clc
        adc e_hp,x
        cmp e_hpmax,x
        bcc cf_hp
        lda e_hpmax,x
cf_hp   sta e_hp,x
        lda #1
        sta hud_dirty
cf_nr   lda q_moth              ; the moth came along
        beq cf_r
        ldx #OV_KISS
        jmp ovl
cf_r    rts

; the remembered floor is in RAM again
mnl_back
        jsr level_of
        jsr load_lair
        jsr slots_reset
        jsr mnl_clean
        ldy #0
mb_h    sty cf_i
        ldx ent_list,y
        jsr addhash
        ldy cf_i
        iny
        cpy ent_n
        bne mb_h
        jsr sort_entities
        lda q_carry             ; the key from below
        beq mb_r
        lda v_n
        cmp #2
        bne mb_r
        sta q_key2
        lda #0
        sta q_carry
mb_r    lda #0
        sta ticks
        jmp mnl_here

; swap the floor in RAM with the one under the cartridge; the hero keeps everything but
; the place, which is where they stood when they left that floor.  The place of the
; occupancy lists, which are made again anyway, holds the entities meanwhile.
floor_swap
        lda #CARTOFF
        sta hwb
        sta CART+CARTOFF
        ; map and fog
        lda #>TMAP
        sta tp+1
        lda #>FOG
        sta fp+1
        lda #>STORE
        sta dp+1
        ldy #0
        sty tp
        sty fp
        sty dp
fw_1    lda (fp),y              ; 0 in sight, 1 seen before, 2 not seen
        cmp #2
        lda (tp),y
        bcs fw_2
        ora #$80
fw_2    sta zt
        lda (dp),y
        pha
        lda zt
        sta (dp),y
        pla
        ldx #2
        cmp #$80
        bcc fw_3
        ldx #1
        and #$7f
fw_3    sta (tp),y
        txa
        sta (fp),y
        iny
        bne fw_1
        inc tp+1
        inc fp+1
        inc dp+1
        lda dp+1
        cmp #>ST_ENT
        bne fw_1
        ; entities -> OCC
        mwa #OCC dp
        lda #0
        sta bi                  ; entity
fw_e    ldx bi
        lda e_id,x
        cpx pl                  ; the hero leaves only the place
        bne fw_e0
        lda e_tx,x
        jsr fw_put
        lda e_ty,x
        jsr fw_put
        jmp fw_en
fw_e0   cmp #0
        bne fw_e1
        jsr fw_put
        jmp fw_en
fw_e1   jsr fw_size
        ldx #0
fw_e2   jsr fw_field            ; fp = the values of this kind
        ldy bi
        lda (fp),y
        jsr fw_put
        inx
        cpx zt
        bne fw_e2
fw_en   inc bi
        lda bi
        cmp #MAXENT
        bne fw_e
        ; store -> entities
        mwa #ST_ENT dp
        lda #0
        sta bi
        sta ent_n
fw_g    ldx bi
        cpx pl
        bne fw_g0
        jsr fw_get
        sta e_tx,x
        jsr fw_get
        sta e_ty,x
        jmp fw_gl
fw_g0   jsr fw_get
        sta e_id,x
        cmp #0
        beq fw_gn
        tay                     ; what a new one has, then what was kept
        lda m_hp,y
        sta e_hpmax,x
        lda m_atk,y
        sta e_atk,x
        lda #0
        sta e_oxl,x
        sta e_oxh,x
        sta e_oyl,x
        sta e_oyh,x
        sta e_pois,x
        sta e_conf,x
        sta e_para,x
        sta e_t,x
        sta e_dx,x
        sta e_dy,x
        sta e_odist,x
        sta e_hitc,x
        sta e_fc,x
        sta e_fmode,x
        sta e_gx,x
        sta e_gy,x
        lda #9
        sta e_mt,x
        lda #1
        sta e_dir,x
        jsr fw_get4
        jsr fw_size
        ldx #5
fw_g2   jsr fw_field
        jsr fw_get
        ldy bi
        sta (fp),y
        inx
        cpx zt
        bne fw_g2
        ldx bi
        lda #4
        ldy zt
        cpy #FS_MOB
        beq fw_g3
        lda #0
fw_g3   sta e_fs,x
fw_gl   ldy ent_n
        lda bi
        sta ent_list,y
        inc ent_n
fw_gn   inc bi
        lda bi
        cmp #MAXENT
        jne fw_g
        ; OCC -> store
        lda #>OCC
        sta tp+1
        lda #>ST_ENT
        sta dp+1
        ldy #0
        sty tp
        sty dp
fw_c    lda (tp),y
        sta (dp),y
        iny
        bne fw_c
        inc tp+1
        inc dp+1
        lda dp+1
        cmp #>ST_FV
        bne fw_c
fw_c2   lda (tp),y              ; (the last page ends at the variables)
        sta (dp),y
        iny
        cpy #<ST_FV
        bne fw_c2
        ; the variables, but not the number of entities
        ldx #FV_END-FV-1
fw_v    lda FV,x
        ldy ST_FV,x
        sta ST_FV,x
        tya
        cpx #0
        beq fw_v1
        sta FV,x
fw_v1   dex
        bpl fw_v
        jmp bank_back

; zt = number of values kept of entity X
fw_size lda e_fl,x
        and #F_PROP
        beq fw_s1
        lda #FS_PROP
        dta $2c
fw_s1   lda #FS_MOB
        sta zt
        rts
fw_field
        lda fs_tab_lo,x
        sta fp
        lda fs_tab_hi,x
        sta fp+1
        rts
; A -> store, keeps X
fw_put  ldy #0
        sta (dp),y
        inc dp
        bne fw_p1
        inc dp+1
fw_p1   rts
; store -> A, keeps X
fw_get  ldy #0
        lda (dp),y
        inc dp
        bne fw_g9
        inc dp+1
fw_g9   rts
fw_get4 jsr fw_get
        sta e_tx,x
        jsr fw_get
        sta e_ty,x
        jsr fw_get
        sta e_hp,x
        jsr fw_get
        sta e_fl,x
        rts
        .if ent_list-e_id != 33*MAXENT
        .error "floor_swap: the entity arrays have changed"
        .endif
        .if [ST_FV-ST_ENT] < 224*FS_PROP+150*[FS_MOB-FS_PROP]
        .error "the store is too small"
        .endif

; ---------------------------------------------------------- out of the cartridge
; X bytes (0: 256) of the text bank A (number in the VBXE version) at offset ptr -> ptr2
text_get
        stx tg_n
        ldx #TEXT_N-1
tg_1    cmp text_id,x
        beq tg_2
        dex
        bpl tg_1
tg_2    lda text_hi,x
        clc
        adc ptr+1
        sta ip+1
        lda ptr
        sta ip
        lda text_bk,x
        tax
        stx hwb
        sta CART,x
        ldy #0
tg_l    lda (ip),y
        sta (ptr2),y
        iny
        cpy tg_n
        bne tg_l
        jmp bank_back
tg_n    dta 0

; picture A for a window -> SETP, PICSCR and the colours of CS_PIC
pic_get cmp pic_now
        beq pg_r
        sta pic_now
        pha
        lsr
        lsr
        lsr
        clc
        adc #BANK_PICS
        tax
        pla
        and #7
        asl
        asl
        ora #$a0
        sta ip+1
        lda #0
        sta ip
        stx hwb
        sta CART,x
        tay
pg_1    lda (ip),y              ; 64 characters
        sta SETP,y
        iny
        bne pg_1
        inc ip+1
pg_2    lda (ip),y
        sta SETP+256,y
        iny
        bne pg_2
        inc ip+1
        ; their numbers, bit 7: with the other colour
        mwa #PICSCR+16 dp
        lda #0
        sta zt
pg_3    ldy zt
        lda (ip),y
        pha
        tya
        and #7
        tay
        pla
        sta (dp),y
        cpy #7
        bne pg_4
        lda dp
        clc
        adc #40
        sta dp
        bcc pg_4
        inc dp+1
pg_4    inc zt
        lda zt
        cmp #64
        bne pg_3
        ldx #0
        ldy #64
        inc col_gen
pg_5    lda (ip),y
        sta colours+CS_PIC*4,x
        sta shade+CS_PIC*4,x
        iny
        inx
        cpx #4
        bne pg_5
        jmp bank_back
pg_r    rts
pic_now dta $ff

; ---------------------------------------------------------- pictures on the whole screen
; 192 lines of ANTIC E straight from the cartridge; each line has its three colours from
; PT0-PT2, which the processor writes while the picture is shown
PT0     = SETU                  ; (the fields' pictures are not in sight then)
PT1     = SETU+$100
PT2     = SETU+$200
PDL     = SETU+$300
PTXT    = SETL
pk_bank dta 0
pk_n    dta 0                   ; lines of the picture
; show it for one frame and return in the blank lines below.  A change of its shade is made
; in the blank lines too, one of the three tables per frame.
pic_frame
        ldx pk_t
        beq pf_0
        dec pk_t
        jsr ps_table
pf_0    lda VCOUNT              ; (not in the middle of it)
        cmp #15
        bcc pf_2
        cmp #112
        bcc pf_0
pf_2    ldx pk_bank
        stx hwb
        sta CART,x
pf_1    lda VCOUNT
        cmp #15
        bne pf_1
        sta WSYNC               ; line 31 at the latest
        ldx #0
pf_l    lda PT0,x
        sta WSYNC
        sta COLPF0
        lda PT1,x
        sta COLPF1
        lda PT2,x
        sta COLPF2
        inx
        cpx pk_n
        bne pf_l
        jmp bank_back
pk_t    dta 0                   ; tables still to do
pk_p    dta 0
; the picture's colours as dark as fade_k says, from the next three frames on
pic_shade
        sta pk_p
        lda fade_k
        sta faded
        lda #3
        sta pk_t
        rts
; table X-1 of picture pk_p: six pictures of 1K per bank, then a table for each shade
ps_table
        dex
        txa
        clc
        adc #>PT0
        sta ps_o+2
        lda ps_lo,x
        sta ps_i+1
        lda ps_hi,x
        sta zt
        lda pk_p
        ldy pals
ps_t2   cmp #6
        bcc ps_t3
        sbc #6
        iny
        bne ps_t2
ps_t3   sty hwb
        sta CART,y
        asl
        asl
        adc #$a0
        adc zt
        sta ps_i+2
        lda faded
        ora #$b8
        sta ps_s+2
        ldx #0
ps_i    lda $a000,x
        tay
ps_s    lda $b800,y
ps_o    sta PT0,x
        inx
        cpx #192
        bne ps_i
        jmp bank_back
ps_lo   dta 0,192,128
pals    dta BANK_PALS
ps_hi   dta 0,0,1
; the picture is over: its display list lies where the fields' pictures go, so ANTIC must
; not read it any more
pic_bank_off
        lda #0
        sta vdma
        lda rtclok
pbo_1   cmp rtclok
        beq pbo_1
        rts
