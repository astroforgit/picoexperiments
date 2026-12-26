; ------------------------------------------------------------------
; SPACE: a small window about a monster in sight - picture (cartridge),
; name, health, attack and one line per ability.  SPACE again shows the
; next monster, any other button closes it (update_windows).
; ------------------------------------------------------------------
look_w  = $1e84                 ; zeroed by clear_ram: the window + 1, 0 none
look_e  = look_w+1              ; the monster
look_i  = look_e+1              ; next place in ent_list
look_n  = look_i+1              ; places left to try / rows of abilities
look_k  = look_n+1
look_ab = look_k+1              ; 3 bytes: ability bits
look_px = look_ab+3             ; left edge of the picture
anim_id = $1f00                 ; map code -> entity id (made at the start)
LOOK_TOP = 33                   ; upper row of the window: room for the picture
LOOK_END = 114                  ; or its bottom row

look_shut
        ldx look_w
        beq ls_r
        jsr close_modal_top
        jsr win_delete
        lda #0
        sta look_w
ls_r    rts

look_next
        lda look_w
        bne ln_0
        sta look_i              ; a new look starts at the top of the screen
ln_0    jsr look_shut
        lda ent_n
        sta look_n
ln_l    lda look_n
        beq ln_none
        dec look_n
        ldy look_i
        cpy ent_n
        bcc ln_1
        ldy #0
ln_1    ldx ent_list,y
        iny
        sty look_i
        cpx pl
        beq ln_l
        lda e_fl,x
        and #F_PROP
        bne ln_l
        lda e_hp,x
        beq ln_l
        bmi ln_l
        lda e_id,x              ; a mimic that still passes for a chest
        cmp #P_MIMIC_ID
        bne ln_2
        lda e_logic,x
        cmp #L_WAIT
        beq ln_l
ln_2    jsr ent_seen
        tay
        bne ln_l
        stx look_e
        jmp look_show
ln_none lda #37
        jsr sfx
        mwa #s_look_none sp
        lda #0
        ldx #40
        jmp show_alert_str
