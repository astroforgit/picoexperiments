; One picture of the game: still picture, things and people from back to
; front, bar, scene and text panels.

; animations of the hero and of the goal: first frame, number, steps per
; frame, left edge of the frame against the cell, repeats
        .macro anim             ; first frame, frames, steps, x offset, loop
        dta <[:1],>[:1],:2,:3,:4,:5,0,0
        .endm
A_IDLE   = 0
A_HIC    = 1
A_DOWN   = 2
A_UP     = 3
A_SIDE   = 4
A_BUMP   = 5
A_KEYS   = 6
A_FALL   = 7
A_FIGHT  = 8
A_BEATEN = 9
A_ENTERD = 10
A_ENTERC = 11
A_DOORI  = 12
A_CARI   = 13
A_COPW   = 14
A_COPK   = 15
A_COPA   = 16
anims   anim F_HERO_IDLE,8,4,4,1
        anim F_HERO_HIC,6,3,4,0
        anim F_HERO_DOWN,8,2,4,1
        anim F_HERO_UP,8,2,4,1
        anim F_HERO_SIDE,8,2,4,1
        anim F_HERO_BUMP,4,3,4,0
        anim F_HERO_KEYS,6,4,4,0
        anim F_HERO_FALL,10,4,12,0
        anim F_FIGHT,8,2,12,1
        anim F_BEATEN,6,4,12,1
        anim F_DOOR_ENTER,10,5,12,0
        anim F_CAR_ENTER,8,5,12,0
        anim F_DOOR,4,8,12,1
        anim F_CAR,4,8,12,1
        anim F_COP_WALK,8,3,4,1
        anim F_COP_KNOCK,6,5,4,0
        anim F_COP_ARREST,8,3,12,1

; frame of animation A after X steps -> fid, t3 = x offset; C = 1: at its end
anim_at asl
        asl
        asl
        tay
        txa
        ldx #0                  ; X = steps / steps per frame
anim_d  cmp anims+3,y
        bcc anim_n
        sbc anims+3,y
        inx
        bne anim_d
anim_n  txa
anim_m  cmp anims+2,y
        bcc anim_ok
        ldx anims+5,y
        bne anim_loop
        lda anims+2,y           ; played once: stays at the last frame
        sbc #1
        jsr anim_ok
        sec
        rts
anim_loop
        sbc anims+2,y
        jmp anim_m
anim_ok clc
        adc anims,y
        sta fid
        lda anims+1,y
        adc #0
        sta fid+1
        lda anims+4,y
        sta t3
        clc
        rts

; steps + 1; loops start again after 240 steps (all loops fit into 240)
count_up
        inc 0,x
        lda 0,x
        cmp #240
        bcc count_x
        lda #0
        sta 0,x
count_x rts

; fx = column A, fy = row Y (top of the cell + 24)
cell_pos
        tax
        lda colx,x
        sta fx
        lda colxh,x
        sta fx+1
        lda rowy,y
        sta fy
        rts
colx    :12 dta <[BX+#*24]
colxh   :12 dta >[BX+#*24]
rowy    :8 dta BY+#*24          ; = y + 24 of a frame that begins 24 higher

; fx = fx - A
fx_sub  sta t2
        sec
        lda fx
        sbc t2
        sta fx
        bcs fx_sub_x
        dec fx+1
fx_sub_x
        rts

render  jsr list_begin
        jsr to_back
        jsr from_clean
        lda #0
        sta mirror
        sta oi
        sta row
render_r
        ldx oi                  ; the things of this row
        cpx nobj
        bcs render_p
        lda orow,x
        cmp row
        bne render_p
        jsr draw_obj
        inc oi
        bne render_r
render_p
        jsr draw_ambient
        lda cop
        beq render_h
        lda copy_
        cmp row
        bne render_h
        lda copx
        sta fx
        lda copx+1
        sta fx+1
        ldy row
        lda rowy,y
        sta fy
        lda copmir
        sta mirror
        lda cop
        ldx copt
        jsr anim_at
        lda t3
        jsr fx_sub
        jsr draw
render_h
        lda hshow
        beq render_n
        lda hrow
        cmp row
        bne render_n
        lda hx
        sta fx
        lda hx+1
        sta fx+1
        lda hy
        sta fy
        lda hmir
        sta mirror
        lda hanim
        ldx hanimt
        jsr anim_at
        lda t3
        jsr fx_sub
        jsr draw
render_n
        lda #0
        sta mirror
        inc row
        lda row
        cmp #8
        bne render_r

        lda running             ; the running step is lit
        beq render_1
        ldx pc_
        jsr step_pos
        ldx pc_
        lda plan,x
        clc
        adc #4+F_STEPS
        jsr draw_a
render_1
        lda menu
        beq render_2
        lda #40
        sta fx
        lda #0
        sta fx+1
        lda #6+24
        sta fy
        lda #F_LOGO
        jsr draw_a
render_2
        lda scene
        beq render_3
        jsr draw_scene
render_3
        lda panel
        beq render_4
        jsr draw_panel
render_4
        jmp list_run

draw_a  sta fid                 ; frames below 256
        lda #0
        sta fid+1
        jmp draw

step_pos
        lda #66
step_pos_l
        dex
        bmi step_pos_x
        clc
        adc #22
        bne step_pos_l
step_pos_x
        sta fx
        lda #0
        sta fx+1
        lda #HUDY+2+24
        sta fy
        rts

; thing X
draw_obj
        cpx hideob
        bne draw_obj1
        rts
draw_obj1
        stx t0
        ldy orow,x
        lda ocol,x
        jsr cell_pos
        ldx t0
        lda okind,x
        cmp #15
        jeq draw_keys
        jcs draw_goal
        tay
        cmp #13
        beq draw_hole
        bcs draw_thug
        cmp #12                 ; right half of a parked car
        bne draw_ob1
        rts
draw_ob1
        lda ob_lo,y             ; people and things: 5 frames, 3 of reaction
        sta fid
        lda ob_hi,y
        sta fid+1
        cpx react
        bne draw_ob2
        lda reactt
        lsr
        lsr
        clc
        adc #5
        bne draw_ob3
draw_ob2
        lda cyc5
        clc
        adc phase,x
        cmp #5
        bcc draw_ob3
        sbc #5
draw_ob3
        jsr fid_add
        lda #4
        jsr fx_sub
        jmp draw
draw_hole
        lda #<F_MANHOLE
        ldy #>F_MANHOLE
        jsr fid_set
        lda cyc6
        clc
        adc phase,x
        cmp #6
        bcc draw_hole1
        sbc #6
draw_hole1
        jsr fid_add
        lda #24
        jsr fy_add
        jmp draw
draw_thug
        lda #<F_THUG_IDLE
        ldy #>F_THUG_IDLE
        jsr fid_set
        cpx react
        bne draw_thug1
        lda #<F_THUG_SWING
        ldy #>F_THUG_SWING
        jsr fid_set
        lda reactt
        lsr
        jmp draw_ob3
draw_thug1
        lda cyc6
        clc
        adc phase,x
        cmp #6
        bcc draw_ob3
        sbc #6
        jmp draw_ob3
draw_keys
        lda haskeys
        bne draw_none
        lda #<F_KEYS_HOME
        ldy home
        bne draw_keys1
        lda #<F_KEYS_CAR
draw_keys1
        ldy #0
        jsr fid_set
        lda cyc8
        jsr fid_add
        lda #26
        jsr fy_add
        clc                     ; 16 pixels wide: 4 to the right
        lda fx
        adc #4
        sta fx
        bcc draw_keys2
        inc fx+1
draw_keys2
        jmp draw
draw_none
        rts
draw_goal
        lda goalan
        ldx goalt
        cmp #$ff
        bne draw_goal1
        ldx tick
        lda #A_CARI
        sec
        sbc home
draw_goal1
        jsr anim_at
        lda #12
        jsr fx_sub
        jsr draw
        lda home                ; an arrow over his car: other cars may stand here
        bne draw_none
        lda goalan
        cmp #$ff
        bne draw_none
        lda cop
        bne draw_none
        lda tick                ; away for a moment: it may cover a manhole
        and #$60
        cmp #$60
        beq draw_none
        lda #<F_MARK
        ldy #>F_MARK
        jsr fid_set
        lda cyc8
        jsr fid_add
        clc
        lda fx
        adc #16
        sta fx
        bcc draw_mark1
        inc fx+1
draw_mark1
        lda #4
        jsr fy_add
        jmp draw

fid_set sta fid
        sty fid+1
        rts
fid_add clc
        adc fid
        sta fid
        bcc fid_add_x
        inc fid+1
fid_add_x
        rts
fy_add  clc
        adc fy
        sta fy
        rts

; ------------------------------------------------------------ street life
NAMB    = 1
draw_ambient
        ldx #NAMB-1
draw_am stx t1
        ldy amtype,x
        beq draw_am_n
        lda amrow,x
        cmp row
        bne draw_am_n
        lda amx,x
        sta fx
        lda amxh,x
        sta fx+1
        lda amdir,x
        sta mirror
        lda amt,x
        lsr
        lsr
        and #7
        cpy #3                  ; the rat has 6 frames
        bne draw_am1
        cmp #6
        bcc draw_am1
        sbc #6
draw_am1
        cpy #1                  ; the pigeon: 4 frames walking, 4 flying
        bne draw_am2
        and #3
        ora amfly,x
draw_am2
        clc
        adc amfirst-1,y
        sta fid
        lda #0
        sta fid+1
        ldy row
        lda rowy,y
        clc
        adc #26
        sec
        sbc amup,x
        sta fy
        txa
        pha
        jsr draw
        pla
        tax
        lda #0
        sta mirror
        jmp draw_am_x
draw_am_n
        ldx t1
draw_am_x
        dex
        bpl draw_am
        rts
amfirst dta F_AM_PIGEON,F_AM_CAT,F_AM_RAT,F_AM_PAPER,F_AM_DRONE
amspeed dta 1,1,4,2,1

; move them, let new ones appear
ambient ldx #NAMB-1
ambient_l
        ldy amtype,x
        bne ambient_m
        lda RANDOM              ; a new one now and then
        cmp #4
        jcs ambient_n
        lda RANDOM
        and #7
        cmp #5
        jcs ambient_n
        adc #1
        sta amtype,x
        lda RANDOM
        and #7
        sta amrow,x
        lda #0
        sta amt,x
        sta amfly,x
        sta amup,x
        sta amdir,x
        lda #<[-20]
        sta amx,x
        lda #$ff
        sta amxh,x
        lda RANDOM
        jmi ambient_n
        lda #$ff                ; from the right
        sta amdir,x
        lda #<319
        sta amx,x
        lda #>319
        sta amxh,x
        jne ambient_n
ambient_m
        inc amt,x
        lda amspeed-1,y
        sta t0
        cpy #1
        bne ambient_f
        lda amfly,x             ; pigeons fly up when the hero comes near
        bne ambient_u
        lda amrow,x
        cmp hrow
        bne ambient_f
        sec
        lda amx,x
        sbc hx
        clc
        adc #30
        cmp #60
        bcs ambient_f
        lda #4
        sta amfly,x
ambient_u
        inc t0
        inc t0
        inc amup,x
        lda amup,x
        cmp #40
        jcs ambient_off
ambient_f
        lda amdir,x
        bmi ambient_left
        clc
        lda amx,x
        adc t0
        sta amx,x
        lda amxh,x
        adc #0
        sta amxh,x
        jeq ambient_n
        jmi ambient_n
        lda amx,x
        cmp #<320
        jcs ambient_off
        jcc ambient_n
ambient_left
        sec
        lda amx,x
        sbc t0
        sta amx,x
        lda amxh,x
        sbc #0
        sta amxh,x
        jpl ambient_n
        lda amx,x
        cmp #<[-24]
        jcs ambient_n
ambient_off
        lda #0
        sta amtype,x
ambient_n
        dex
        bmi ambient_x
        jmp ambient_l
ambient_x
        rts

; ------------------------------------------------------------ panels
; the scene (160 x 96) in a frame; frames 2-6 hold only what moves
draw_scene
        lda #<[PANX-2]
        sta dl
        lda #0
        sta dl+1
        sta rw+1
        lda #164
        sta rw
        lda #100
        sta rh
        ldx #PANY-2
        lda #C_PAPER
        jsr fill
        lda #<F_SCENE_HOME
        ldy scene
        cpy #1
        beq draw_scene1
        lda #<F_SCENE_JAIL
draw_scene1
        sta sbase
        jsr scene_pos
        lda sbase
        jsr draw_a
        lda tick                ; calm: a new picture every 10 steps
        cmp scenet
        beq draw_scene3
        sta scenet
        dec scenec
        bne draw_scene3
        lda #10
        sta scenec
        ldx scenef
        inx
        cpx #6
        bcc draw_scene4
        ldx #0
draw_scene4
        stx scenef
draw_scene3
        lda scenef
        beq draw_scene2
        jsr scene_pos
        lda sbase
        clc
        adc scenef
        jmp draw_a
scene_pos
        lda #PANX
        sta fx
        lda #0
        sta fx+1
        lda #PANY+24
        sta fy
draw_scene2
        rts

draw_panel
        lda #14
        sta dl
        lda #0
        sta dl+1
        lda #<292
        sta rw
        lda #>292
        sta rw+1
        lda #36
        sta rh
        ldx panely
        dex
        dex
        lda #C_PAPER
        jsr fill
        lda #<[V_TEXT+16]
        sta sa0
        lda #>V_TEXT
        sta sa1
        lda #^V_TEXT
        sta sa2
        lda #16
        sta dl
        lda #<288
        sta rw
        lda #>288
        sta rw+1
        lda #32
        sta rh
        ldx panely
        jmp copy

; text A (number) into the text picture: two centred lines
text_set
        tax
        lda text_lo,x
        sta tp
        lda text_hi,x
        sta tp+1
        ldy #0                  ; copy, with the numbers filled in
        ldx #0
text_c  lda (tp),y
        iny
        cmp #253
        beq text_lev
        cmp #252
        beq text_spd
        sta tbuf,x
        inx
        cmp #255
        bne text_c
        beq text_draw
text_spd
        lda speed
        clc
        adc #CH_0
        sta tbuf,x
        inx
        bne text_c
text_lev
        jsr level_digits
        bne text_c
text_draw
        jsr list_begin
        jsr to_text
        lda #0
        sta dl
        sta dl+1
        lda #<320
        sta rw
        lda #>320
        sta rw+1
        lda #32
        sta rh
        ldx #0
        lda #C_PANEL
        jsr fill
        lda #24+2
        sta fy
        lda #0
        sta tpos
text_line
        ldx tpos                ; width of the line
        lda #0
        sta t0
        sta t1
text_w  lda tbuf,x
        cmp #254
        bcs text_w1
        jsr glyph_w
        clc
        adc t0
        sta t0
        bcc text_w2
        inc t1
text_w2 inx
        bne text_w
text_w1 sec                     ; x = (320 - width) / 2
        lda #<320
        sbc t0
        sta fx
        lda #>320
        sbc t1
        lsr
        sta fx+1
        ror fx
text_g  ldx tpos
        inc tpos
        lda tbuf,x
        cmp #254
        beq text_nl
        bcs text_end
        jsr glyph
        jmp text_g
text_nl lda #14
        jsr fy_add
        jmp text_line
text_end
        jmp list_run

; level number into tbuf,x
level_digits
        lda level
        clc
        adc #1
        sta t0
        lda #0
        sta t1
level_d lda t0
        cmp #10
        bcc level_d1
        sbc #10
        sta t0
        inc t1
        bne level_d
level_d1
        lda t1
        beq level_d2
        clc
        adc #CH_0
        sta tbuf,x
        inx
level_d2
        lda t0
        clc
        adc #CH_0
        sta tbuf,x
        inx
        rts

; width of letter A (keeps X)
glyph_w stx t2
        jsr glyph_id
        lda fid
        sta fp
        lda fid+1
        asl fp
        rol
        asl fp
        rol
        asl fp
        rol
        sta fp+1
        clc
        lda fp
        adc #<[ftable+7]
        sta fp
        lda fp+1
        adc #>[ftable+7]
        sta fp+1
        ldy #0
        lda (fp),y
        ldx t2
        rts
glyph_id
        clc
        adc #<F_GLYPH
        sta fid
        lda #>F_GLYPH
        adc #0
        sta fid+1
        rts
; draw letter A at fx, fy and move on
glyph   pha
        jsr glyph_id
        jsr draw
        pla
        jsr glyph_w
        clc
        adc fx
        sta fx
        bcc glyph_x
        inc fx+1
glyph_x rts

; string A (low), Y (high) at fx, fy
string  sta tp
        sty tp+1
        lda #0
        sta tpos
string_l
        ldy tpos
        inc tpos
        lda (tp),y
        cmp #254
        bcs string_x
        jsr glyph
        jmp string_l
string_x
        rts

        ; variables that need no zero page
tpos    dta 0
sbase   dta 0
panely  dta 0
cyc5    dta 0
cyc6    dta 0
scenet  dta 0
scenec  dta 10
scenef  dta 0
cyc8    dta 0
tbuf    .rept 160
        dta 0
        .endr
okind   .rept MAXOBJ
        dta 0
        .endr
ocol    .rept MAXOBJ
        dta 0
        .endr
orow    .rept MAXOBJ
        dta 0
        .endr
phase   .rept MAXOBJ
        dta 0
        .endr
amtype  .rept NAMB
        dta 0
        .endr
amrow   .rept NAMB
        dta 0
        .endr
amx     .rept NAMB
        dta 0
        .endr
amxh    .rept NAMB
        dta 0
        .endr
amdir   .rept NAMB
        dta 0
        .endr
amt     .rept NAMB
        dta 0
        .endr
amfly   .rept NAMB
        dta 0
        .endr
amup    .rept NAMB
        dta 0
        .endr
