; Dig-Pit Runner - Atari XL/XE + VBXE port
; Graphics, levels and rules of CrankWork Games' Playdate demo; see README.md.
; Build: ./build.sh (tools/build.py) -> digpit.xex

        icl 'src/equ.asm'
        icl 'gen/equ.asm'

        org $2000

; ================================================================ start
start   lda #0
        sta SDMCTL
        sta DMACTL
        sta COLOR4
        lda vb_ok
        bne start_ok
        jsr detect
        bcs start_ok
        jmp no_vbxe
start_ok
        jsr os_off
        lda #0
        sta AUDCTL
        lda #3
        sta SKCTL
        jsr setup_xdl
        jsr init_tables
        lda #0
        sta back
        lda skiptitle
        bne start_nt
        jsr title_screen
start_nt
        lda startlv
        sta lvn
        tax
        lda lv_ep,x
        sta newep
        jsr new_game
start_level
        jsr game_level
        jmp start_level

new_game
        lda #3
        sta henergy
        lda #0
        sta hgold
        sta hpistol
        sta hshells
        sta hweapon
        rts

; ---------------------------------------------------------------- no VBXE
no_vbxe lda #<nv_dl
        sta $230
        lda #>nv_dl
        sta $231
        lda #$22
        sta SDMCTL
        lda #$34
        sta COLOR4
        lda #$0f
        sta $2c5
        lda #$34
        sta $2c6
        jmp *
nv_dl   dta $70,$70,$70,$70,$70,$70,$70,$70,$70,$70,$70
        dta $42,a(nv_txt)
        dta $41,a(nv_dl)
nv_txt  dta d'  DIG-PIT RUNNER NEEDS VBXE (FX CORE)    '

; ---------------------------------------------------------------- OS off
; The OS ROM is switched off after loading: its RAM holds the object state
; ($C000) and the image tables ($D800, copied from VRAM).  Our NMI counts
; frames in FRAMES like the OS did.
NMIEN   = $d40e
NMIRES  = $d40f
os_off
        sei
        lda #0
        sta NMIEN
        lda PORTB
        and #$fe
        sta PORTB
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        ; clear $C000-$CFFF
        lda #0
        tax
os_off_c
        sta $c000,x
        sta $c100,x
        sta $c200,x
        sta $c300,x
        sta $c400,x
        sta $c500,x
        sta $c600,x
        sta $c700,x
        sta $c800,x
        sta $c900,x
        sta $ca00,x
        sta $cb00,x
        sta $cc00,x
        sta $cd00,x
        inx
        bne os_off_c
        ; image tables: 8 KB from VRAM to $D800
        lda #<V_IMGTAB
        sta va0
        lda #>V_IMGTAB
        sta va1
        lda #^V_IMGTAB
        sta va2
        jsr vseek
        lda #<IMG_A0
        sta p1
        lda #>IMG_A0
        sta p1+1
os_off_t
        ldy #0
        jsr vget
        sta (p1),y
        inc p1
        bne os_off_t
        inc p1+1
        lda p1+1
        cmp #>IMGTAB_END
        bne os_off_t
        lda #$40
        sta NMIEN
        rts

nmi     bit NMIST           ; V = bit 6: vertical blank
        bvc nmi_r
        pha
        txa
        pha
        tya
        pha
        inc FRAMES
        bne nmi_s
        inc FRAMES-1
nmi_s
        jsr snd_tick
        pla
        tay
        pla
        tax
        pla
nmi_r
        sta NMIRES
irq     rti
NMIST   = $d40f

; ================================================================ input
read_input
        lda dbg_on              ; tests in Altirra: stick and fire from RAM
        beq read_input_hw
        lda dbg_stick
        eor #$ff
        and #$0f
        tax
        eor joy
        stx joy
        and joy
        sta joyp
        lda dbg_trig
        jmp read_input_tr
read_input_hw
        lda PORTA
        eor #$ff
        and #$0f
        tax
        eor joy
        stx joy
        and joy
        sta joyp                ; newly pressed directions
        lda TRIG0
read_input_tr
        eor #1
        tax
        eor fire
        and #1
        beq read_input_np
        txa
read_input_np
        sta firep
        stx fire
        ; SELECT switches weapons
        lda CONSOL
        eor #$ff
        and #2
        tax
        eor consl
        stx consl
        and consl
        beq read_input_x
        jsr weapon_switch
read_input_x
        rts
consl   dta 0

; pistol <-> shotgun (when both are carried)
weapon_switch
        lda hpistol
        beq weapon_switch_x
        lda hshells
        beq weapon_switch_x
        lda hweapon
        eor #1
        sta hweapon
        lda #1
        sta hud_dirty
weapon_switch_x
        rts

; ================================================================ level
game_level
        jsr level_load
        jsr script_reset
        jsr obj_level_init
        lda #$ff
        jsr script_start        ; onInit segments
        lda #0
        sta ending
        lda lvn
        cmp #LV_LAST
        bne game_level_ne
        lda #1                  ; the epilogue: the end card (titles)
        sta ending
        lda #0
        sta endt
game_level_ne
        lda respawn
        beq game_level_ep
        lda #0                  ; after dying: at the restart point
        sta respawn
        lda rsx0
        sta hx0
        lda rsx1
        sta hx1
        lda rsy0
        sta hy0
        lda rsy1
        sta hy1
        jsr hero_reset
        jmp game_level_go
game_level_ep
        ldx newep               ; hero at the enter point
        jsr hero_place
        lda hx0                 ; restart point
        sta rsx0
        lda hx1
        sta rsx1
        lda hy0
        sta rsy0
        lda hy1
        sta rsy1
game_level_go
        lda #3
        sta henergy
        lda #$ff
        sta newlv
        jsr camera_center
        jsr blit_begin
        jsr cache_reset
        jsr picture
        jsr blit_run
        jsr blit_wait
        lda #XDL_FB0
        jsr show_xdl
        jsr vbxe_on
        lda FRAMES
        sta lastf
game_loop
        inc ticks
        bne game_loop_t
        inc ticks+1
game_loop_t
        jsr read_input
        jsr script_tick
        lda sc_hero             ; a cutscene moves the hero
        beq game_loop_in
        lda sc_joy
        sta joy
        lda sc_fire
        sta firep
        lda #0
        sta sc_fire
        sta joyp
game_loop_in
        lda freecam
        beq game_loop_h
        jsr test_camera
        jmp game_loop_c
game_loop_h
        lda ending
        beq game_loop_play
        jsr end_check           ; the end card: camera on the titles
        lda #76
        sta camx0
        lda #0
        sta camx1
        sta camy0
        sta camy1
        jmp game_loop_c
game_loop_play
        jsr hero_tick
        jsr hero_anim
        jsr obj_tick
        jsr light_update
        jsr hero_dead_check
        jsr camera_follow
game_loop_c
        ; finish the previous picture, show it, then draw the next
        jsr blit_wait
        ldy #7
game_loop_rec
        lda dcam,y
        sta pcamx0,y
        dey
        bpl game_loop_rec
        ldx back                ; the picture just drawn
        lda xdl_of,x
        jsr show_xdl
        jsr wait_frame          ; now it is on screen
game_loop_pace
        lda FRAMES
        sec
        sbc lastf
        cmp #2
        bcc game_loop_pace
        lda FRAMES
        sta lastf
        lda back
        eor #1
        sta back
        lda newlv               ; level change: leave the loop
        bmi game_loop_draw
        sta lvn
        jsr blit_wait
        rts
game_loop_draw
        jsr blit_begin
        lda recache
        beq game_loop_f
        lda #0
        sta recache
        jsr cache_reset
        jmp game_loop_p
game_loop_f
        jsr cache_follow
game_loop_p
        jsr picture
        jsr blit_run
        jmp game_loop
recache dta 0

; hero at enter point X, standing, facing into the level
hero_place
        lda ep_x0,x
        sta hx0
        lda ep_x1,x
        sta hx1
        lda ep_y0,x
        sta hy0
        lda ep_y1,x
        sta hy1
hero_reset
        lda #ST_AIR
        sta hstate
        lda #0
        sta hxf
        sta hyf
        sta hvy0
        sta hvy1
        sta hslide
        sta hshoot
        sta hfall
        sta hdead
        lda #A_PL_IDLE
        sta hanim
        ; outside the level on the left: walk in to the right
        lda hx1
        bpl hero_place_x
        lda #16
        sta hx0
        lda #0
        sta hx1
hero_place_x
        rts

; the end: after the epilogue scene, THE END; fire: the title again
ending  dta 0
endt    dta 0
end_check
        inc endt
        lda endt
        cmp #2
        bne end_check_w
        lda #S_END
        jsr dialog_show
end_check_w
        cmp #75
        bcc end_check_x
        dec endt
        lda firep
        beq end_check_x
        pla                     ; (leave the game loop)
        pla
        jsr blit_wait
        jmp start
end_check_x
        rts

; dead: after the animation and a pause, back at the restart point
hdead   dta 0
hero_dead_check
        lda hstate
        cmp #ST_DEAD
        bne hero_dead_check_x
        inc hdead
        lda hdead
        cmp #30
        bne hero_dead_check_r
        lda #S_FAILED
        jsr dialog_show
hero_dead_check_r
        cmp #90
        bcc hero_dead_check_x
        jsr obj_on_death        ; (replayed checkpoints, scripts off)
        lda #1                  ; the level again, from the restart point
        sta respawn
        lda lvn
        sta newlv
hero_dead_check_x
        rts
respawn dta 0
xdl_of  dta XDL_FB0,XDL_FB1

; the picture: view from the cache, sprites, front layer
picture
        ldx #3
picture_rec
        lda camx0,x             ; camx0..camy1 for tests
        sta dcam,x
        dex
        bpl picture_rec
        ldx #3
picture_rec2
        lda hx0,x
        sta dhx,x
        dex
        bpl picture_rec2
        lda hud_dirty
        beq picture_h
        jsr hud_draw
picture_h
        jsr compose
        jsr obj_draw
        jsr draw_hero
        jsr draw_front
        jmp draw_overlay

; camera and hero of the picture drawn (d) and shown (p), for the tests
dcam    :4 dta 0
dhx     :4 dta 0
pcamx0  dta 0
pcamx1  dta 0
pcamy0  dta 0
pcamy1  dta 0
phx0    dta 0
phx1    dta 0
phy0    dta 0
phy1    dta 0

freecam dta 0                   ; tests: the stick moves the camera
startlv dta 0                   ; tests: first level
ticks   dta 0,0                 ; game ticks (tests)
dbg_on  dta 0                   ; tests: 1 = input from dbg_stick / dbg_trig
dbg_stick dta $0f
dbg_trig dta 1
skiptitle dta 0                 ; tests: no title screen

; camera: follows the hero with a lead in the facing direction
lead    dta 0                   ; signed pixels
camera_follow
        lda hstate
        cmp #ST_DEAD
        beq camera_follow_c
        lda hflip
        bne camera_follow_l
        lda lead
        bmi camera_follow_inc
        cmp #48
        bcs camera_follow_c
camera_follow_inc
        clc
        adc #3
        sta lead
        jmp camera_follow_c
camera_follow_l
        lda lead
        bpl camera_follow_dec
        cmp #256-48
        bcc camera_follow_c
        beq camera_follow_c
camera_follow_dec
        sec
        sbc #3
        sta lead
camera_follow_c
        lda camtime             ; a script points the camera at something
        beq camera_follow_h
        ldx camobj
        cpx #$ff
        beq camera_follow_h
        lda hx0
        pha
        lda hx1
        pha
        lda hy0
        pha
        lda hy1
        pha
        lda ob_x0,x
        sta hx0
        lda ob_x1,x
        sta hx1
        lda ob_y0,x
        sta hy0
        lda ob_y1,x
        sta hy1
        jsr camera_center
        pla
        sta hy1
        pla
        sta hy0
        pla
        sta hx1
        pla
        sta hx0
        rts
camera_follow_h
        ; centre on hx + lead
        lda hx0
        pha
        lda hx1
        pha
        lda lead
        bpl camera_follow_p
        dec hx1
camera_follow_p
        clc
        adc hx0
        sta hx0
        bcc camera_follow_q
        inc hx1
camera_follow_q
        jsr camera_center
        pla
        sta hx1
        pla
        sta hx0
        rts

; ---------------------------------------------------------------- test
; the stick scrolls the camera (freecam)
test_camera
        lda joy
        and #4
        beq test_camera_r
        sec
        lda hx0
        sbc #6
        sta hx0
        bcs test_camera_r
        dec hx1
test_camera_r
        lda joy
        and #8
        beq test_camera_u
        clc
        lda hx0
        adc #6
        sta hx0
        bcc test_camera_u
        inc hx1
test_camera_u
        lda joy
        and #1
        beq test_camera_d
        sec
        lda hy0
        sbc #6
        sta hy0
        bcs test_camera_d
        dec hy1
test_camera_d
        lda joy
        and #2
        beq test_camera_x
        clc
        lda hy0
        adc #6
        sta hy0
        bcc test_camera_x
        inc hy1
test_camera_x
        jmp camera_center

; camera: hero at the centre, clamped to the level
camera_center
        sec
        lda hx0
        sbc #<(PFW/2)
        sta camx0
        lda hx1
        sbc #>(PFW/2)
        sta camx1
        bpl camera_center_1
        lda #0
        sta camx0
        sta camx1
camera_center_1
        ; max x = W*32 - PFW
        lda lvw
        sta t0
        lda #0
        sta t1
        ldx #5
camera_center_m
        asl t0
        rol t1
        dex
        bne camera_center_m
        sec
        lda t0
        sbc #<PFW
        sta t0
        lda t1
        sbc #>PFW
        sta t1
        lda camx0
        cmp t0
        lda camx1
        sbc t1
        bcc camera_center_2
        lda t0
        sta camx0
        lda t1
        sta camx1
camera_center_2
        sec
        lda hy0
        sbc #<(PFH/2+30)
        sta camy0
        lda hy1
        sbc #>(PFH/2+30)
        sta camy1
        bpl camera_center_3
        lda #0
        sta camy0
        sta camy1
camera_center_3
        lda lvh
        sta t0
        lda #0
        sta t1
        ldx #5
camera_center_n
        asl t0
        rol t1
        dex
        bne camera_center_n
        sec
        lda t0
        sbc #<PFH
        sta t0
        lda t1
        sbc #>PFH
        sta t1
        lda camy0
        cmp t0
        lda camy1
        sbc t1
        bcc camera_center_4
        lda t0
        sta camy0
        lda t1
        sta camy1
camera_center_4
        rts

; ---------------------------------------------------------------- hero

draw_hero
        ldx hanim
        clc
        lda anim_lo,x
        adc hfrm
        sta img0
        lda anim_hi,x
        adc #0
        sta img1
        sec
        lda hx0
        sbc camx0
        sta sx0
        lda hx1
        sbc camx1
        sta sx1
        sec
        lda hy0
        sbc camy0
        sta sy0
        lda hy1
        sbc camy1
        sta sy1
        lda hflip
        sta flip
        jmp img_screen

        icl 'src/hero.asm'
        icl 'src/objects.asm'
        icl 'src/script.asm'
        icl 'src/chaser.asm'
        icl 'src/title.asm'
        icl 'src/text.asm'
        icl 'src/sound.asm'
        icl 'src/vbxe.asm'
        icl 'src/render.asm'
        icl 'src/level.asm'
        icl 'gen/tables.asm'
        icl 'gen/assets.asm'
code_end
        .print 'code+data end: ', code_end
        ert code_end > STAGE

        run start
