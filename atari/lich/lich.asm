; Curse of the Lich King (Johan Peitz / Gruber, PICO-8) - Atari XL/XE + VBXE port
; MADS 2.x.  See README.md for the design.
;
; The OS ROM is switched off once the program has loaded: the game runs
; its own NMI (vertical blank) handler and uses the RAM under the ROM.
; World coordinates are pixels (tile * 8), 16 bit; the screen is the
; 128x128 PICO-8 screen drawn into VBXE framebuffers by the blitter.

LOCKED_EXIT = 0                 ; 1: the stairs are in the locked chamber of the mission (vanilla/)

; ------------------------------------------------------------ hardware
TRIG0   = $d010
COLPF2  = $d018
COLBK   = $d01a
PRIOR   = $d01b
GRACTL  = $d01d
CONSOL  = $d01f
PAL     = $d014
AUDF1   = $d200
AUDC1   = $d201
POT0    = $d200
AUDCTL  = $d208
KBCODE  = $d209
RANDOM  = $d20a
POTGO   = $d20b
IRQEN   = $d20e
SKSTAT  = $d20f
SKCTL   = $d20f
PORTA   = $d300
PORTB   = $d301
DMACTL  = $d400
NMIEN   = $d40e
NMIST   = $d40f
NMIRES  = $d40f
SDMCTL  = $022f             ; OS shadows (only while the OS is on)
NOCLIK  = $02db
MEMW    = $9000             ; MEMAC window (4K)

; VBXE register offsets from the detected base ($d600 or $d700)
VB_VCTL = $40
VB_XDL0 = $41
VB_CSEL = $44
VB_PSEL = $45
VB_CR   = $46
VB_BLAD = $50
VB_BLIT = $53
VB_MEMC = $5e
VB_BANK = $5f

; ------------------------------------------------------------ VRAM map
; $00000 / $04000 / $30000  framebuffers 128x128 (stride 128)
; $08000 title picture 128x128, palette entries 64..159
; $0c000 font masks (glyph g at +g*4, stride 512)   $0d000/$0d400/$0d800 XDLs
; $0dc00 colours of the lairs; their packed tiles: $36800, $37400, end of $3e000-$3ffff,
; and $10c00, $1cc00 (walls of the plain and flash sheets, never shown)
; $0e000 / $0f000 alternating blitter lists
; $34000 intro pages (4K), $35000 junk item lines, $35a00 more verses, $36000 window pages (8 of 512)
; $37000 character sprites (8 plain, 8 dark; stride 128); ($37980-$37fff is the off-screen HUD)
; $10000 sprite sheet, $14000 lit (14->1), $18000 dark (dpal), $1c000 flash (lpal)
; $20000 text cache, 18 slots of 128x8, two side by side (stride 256); $24800 more verses; $25000 the floor
; left last (src/floors.asm); $29000 code of the characters (src/people.asm); $2a000 verses; $2b000 three visitors (32x32, stride 128; their map
; sprites at x 96, dark ones 8 rows below); $2c000 eight event pictures, $2e000 eight portraits
; (32x32, stride 256); $0df00 colours of both, palette entries 32..63 and 176..207
; $40000 level map baked with fog, 1024x256
VR_TITLE = $08000
VR_FONT  = $0c000
VR_SHEET = $10000
VR_TEXT  = $20000
VR_MAP   = $40000

SOUND   = 1
USE_POT = 0         ; 1 = second joystick button on POT 0
MAXENT  = 224
MAXPART = 48
MAXFLT  = 12
MAXWIN  = 8
NSLOT   = 18            ; text cache slots
SLOTLEN = 48            ; glyphs stored per slot (incl. terminator)

; ------------------------------------------------------------ zero page
vb      = $80       ; VBXE register base pointer
ptr     = $82
ptr2    = $84
bcbp    = $86       ; next BCB in the MEMAC window
tmp     = $88       ; tmp..tmp+7 scratch (leaf routines)
bx      = $90       ; blit: x,y (signed 16), w,h (16), source, steps, masks
by      = $92
bw      = $94
bh      = $96
bsrc    = $98       ; 3 bytes
bssx    = $9b       ; source step x (1, $ff, 0)
bssy    = $9c       ; source step y as a shift: 0 none, 7, 8, 10
band    = $9d
bxor    = $9e
bmode   = $9f
cx0     = $a0       ; clip rectangle (x1/y1 exclusive)
cy0     = $a1
cx1     = $a2
cy1     = $a3
camx    = $a4       ; camera (world pixels, signed 16)
camy    = $a6
rng     = $a8       ; 4 bytes
self    = $ac       ; current entity
other   = $ad
m_a     = $ae
m_b     = $af
m_r     = $b0       ; 2 bytes
sp      = $b2       ; string pointer
sp2     = $b4
a0      = $b8       ; arguments a0..a7
a1      = $b9
a2      = $ba
a3      = $bb
a4      = $bc
a5      = $bd
a6      = $be
a7      = $bf
t0      = $c0       ; temporaries t0..t7 (non-leaf routines)
t1      = $c1
t2      = $c2
t3      = $c3
t4      = $c4
t5      = $c5
t6      = $c6
t7      = $c7
u0      = $c8       ; u0..u7: more temporaries (level generator, logic)
u1      = $c9
u2      = $ca
u3      = $cb
u4      = $cc
u5      = $cd
u6      = $ce
u7      = $cf
end_ptr = $d0       ; control byte of the last command of the running list
w_i     = $d2       ; current window
p_i     = $d3       ; current particle
i_i     = $d4       ; current item
lp      = $d5       ; loop index (outer loops)
lp2     = $d6
snd_t   = $e0       ; sound scratch (VBI only) 8 bytes
snd_p   = $e8       ; 2 bytes (VBI only)
nmi_a   = $ea
hwb     = $eb       ; the cartridge bank that is switched on, $80 none: the interrupt brings it back

; ------------------------------------------------------------ RAM map
; $0400-$07ff particles, floaters
; $0800-$17ff tile map 128x32
; $1800-$1cff text cache keys, $1d00-$1e7f zeroed scratch of the src modules, $1e80-$1fff free
; $a000-$bfff entities (also the XEX staging area while loading)
; $c000-$cfff windows, inventory, rooms, globals
; $d800-$e7ff fog 128x32, $e800-$f7ff occupancy (first entity per tile)
TMAP    = $0800
FOG     = $d800
OCC     = $e800
at_zero = $fa00               ; 128 zero bytes (a map row outside the map)
sq_lo   = $fb00               ; squares 0..127
sq_hi   = $fc00
lent    = $fef8               ; per voice: a sound effect has it
MUSRAM  = $ff00               ; variables of the music, the first is mus_on

; particles
pa_xf   = $0400
pa_xl   = pa_xf+MAXPART
pa_xh   = pa_xl+MAXPART
pa_yf   = pa_xh+MAXPART
pa_yl   = pa_yf+MAXPART
pa_dxl  = pa_yl+MAXPART
pa_dxh  = pa_dxl+MAXPART
pa_dyl  = pa_dxh+MAXPART
pa_dyh  = pa_dyl+MAXPART
pa_life = pa_dyh+MAXPART
pa_c    = pa_life+MAXPART     ; colour list (index into pcol_*)
pa_uf   = pa_c+MAXPART        ; 0 none, 1 gravity, 2 rise
pa_end  = pa_uf+MAXPART
; floaters
fl_e    = pa_end
fl_dyl  = fl_e+MAXFLT
fl_dyh  = fl_dyl+MAXFLT
fl_oyl  = fl_dyh+MAXFLT
fl_oyh  = fl_oyl+MAXFLT
fl_c    = fl_oyh+MAXFLT
fl_life = fl_c+MAXFLT
fl_dly  = fl_life+MAXFLT
fl_on   = fl_dly+MAXFLT
fl_str  = fl_on+MAXFLT        ; 16 bytes each
fl_end  = fl_str+16*MAXFLT
        .if fl_end > $0800
        .error "particles/floaters overflow"
        .endif

; text cache keys
tc_str  = $1800               ; NSLOT * SLOTLEN
tc_hash = tc_str+NSLOT*SLOTLEN
tc_c    = tc_hash+NSLOT       ; c1 | c2<<5 packed? no: two arrays
tc_c2   = tc_c+NSLOT
tc_w    = tc_c2+NSLOT         ; pixel width
tc_age  = tc_w+NSLOT
tc_gen  = tc_age+NSLOT        ; bumped when a slot is re-rendered
tc_end  = tc_gen+NSLOT
mm_lo   = $f800               ; pointer memo for static strings (64)
mm_hi   = mm_lo+64
mm_c1   = mm_hi+64
mm_c2   = mm_c1+64
mm_slot = mm_c2+64
mm_gen  = mm_slot+64
; what belongs to the floor: swapped with it (src/floors.asm)
FV      = $1bd0
ent_n   = FV        ; entities in ent_list
alloc_e = FV+1      ; next entity slot to try
q_st    = FV+2      ; mission: 0 none, 1 not met, 2 asked, 3 paid, $80 no room for one
q_kind  = FV+3      ; 1 pots, 2 monsters, 3 junk, 4 food, 5 a rhyme, 6 a thing a monster has,
                    ; 7 a race, 8 two heads, 9 a thief, 10 a lost name
q_cnt   = FV+4
q_npc   = FV+5
q_key   = FV+6      ; the hero holds the key of the first chamber
q_key2  = FV+7      ; and of the second
q_trait = FV+8      ; 3: the next found item is blessed
q_open  = FV+9      ; chambers opened: 1, 2
q_var   = FV+10     ; which riddle
q_race  = FV+11     ; 1 to the gate, 2 back
q_pat   = FV+12     ; more steps after every failure
vis_n   = FV+13     ; visitor on this floor (1..5), where and how far
vis_x   = FV+14
vis_y   = FV+15
vis_st  = FV+16     ; 0 not met, 1 asked, $80 paid
v_n     = FV+17     ; locked chambers and their middles
v_x     = FV+18
v_y     = FV+20
gv_x    = FV+22     ; gravestones 1..3
gv_y    = FV+25
st_x    = FV+28     ; the stairs the hero has just come by
st_y    = FV+29
tr_x    = FV+30     ; where the hero stood a turn ago
tr_y    = FV+31
FV_END  = FV+32
; not swapped
mem_depth = FV_END  ; depth of the remembered floor, 0 none
q_carry = mem_depth+1   ; key for the second chamber of the floor above
q_moth  = q_carry+1     ; the moth has reached the stairs
q_ask   = q_moth+1      ; whose answers: 0 the character's, 1 the stairs
go_up   = q_ask+1
fl_lev  = go_up+1       ; how hard this floor is (1..8)
cf_new  = fl_lev+1
cf_i    = cf_new+1
cf_t    = cf_i+1
hero_buf = cf_t+1       ; 33 bytes
ov_cur  = hero_buf+33   ; window of the running overlay, 0 none
        .if tc_end > FV || ov_cur >= $1d00
        .error "floor variables overlap"
        .endif
        .if tc_end > $2000
        .error "text cache keys overflow"
        .endif

; entities
e_id    = $a000
e_tx    = e_id+MAXENT
e_ty    = e_tx+MAXENT
e_oxl   = e_ty+MAXENT
e_oxh   = e_oxl+MAXENT
e_oyl   = e_oxh+MAXENT
e_oyh   = e_oyl+MAXENT
e_hp    = e_oyh+MAXENT
e_hpmax = e_hp+MAXENT
e_atk   = e_hpmax+MAXENT
e_fl    = e_atk+MAXENT
e_pois  = e_fl+MAXENT
e_conf  = e_pois+MAXENT
e_para  = e_conf+MAXENT
e_t     = e_para+MAXENT
e_mt    = e_t+MAXENT          ; move timer in eighths (0..9)
e_dx    = e_mt+MAXENT
e_dy    = e_dx+MAXENT
e_odist = e_dy+MAXENT
e_dir   = e_odist+MAXENT
e_hitc  = e_dir+MAXENT
e_fc    = e_hitc+MAXENT
e_fs    = e_fc+MAXENT
e_frame = e_fs+MAXENT
e_fbase = e_frame+MAXENT
e_fmode = e_fbase+MAXENT      ; 0 normal, 1 dying hero, 2 defeated lich
e_logic = e_fmode+MAXENT
e_gx    = e_logic+MAXENT
e_gy    = e_gx+MAXENT
e_next  = e_gy+MAXENT         ; next entity on the same tile ($ff = none)
e_nfr   = e_next+MAXENT       ; number of animation frames
e_pg    = e_nfr+MAXENT        ; sprite page of the frames (0 / 1)
e_chg   = e_pg+MAXENT         ; ability state: 1 used, 2 moved, $30 summon wait
ent_list = e_chg+MAXENT       ; draw/update order
e_end   = ent_list+MAXENT
        .if e_end > $bdc0
        .error "entity arrays overlap scenery helpers"
        .endif
; entity flags
F_MOB   = $01
F_PROP  = $02
F_TRAP  = $04
F_WALK  = $08
F_BLOS  = $10
F_USED  = $20
F_ITEM  = $40   ; hasitem
F_ATKD  = $80   ; attacked this turn
; logic routines
L_NONE  = 0
L_PLAYER = 1
L_WAIT  = 2
L_CHASE = 3
L_FLEE  = 4
L_CONF  = 5
L_PARA  = 6
L_TRAP  = 7

; windows
WL      = 12                  ; max lines
wn_on   = $c000
wn_x    = wn_on+MAXWIN        ; signed
wn_yl   = wn_x+MAXWIN         ; y, 8.8
wn_yh   = wn_yl+MAXWIN
wn_w    = wn_yh+MAXWIN
wn_hl   = wn_w+MAXWIN         ; h, 8.8
wn_hh   = wn_hl+MAXWIN
wn_dly  = wn_hh+MAXWIN
wn_life = wn_dly+MAXWIN       ; signed
wn_haslife = wn_life+MAXWIN
wn_btn  = wn_haslife+MAXWIN
wn_close = wn_btn+MAXWIN      ; on_close: 0 none, 1 to title (death), 2 to title (win)
wn_cur  = wn_close+MAXWIN     ; 0 = no cursor, 255 = cursor gone
wn_sel  = wn_cur+MAXWIN       ; on_select: 0 none, 1 inventory, 2 item menu
wn_head = wn_sel+MAXWIN       ; header window or $ff
wn_hud  = wn_head+MAXWIN
wn_hdr  = wn_hud+MAXWIN
wn_n    = wn_hdr+MAXWIN       ; number of lines
wn_inv  = wn_n+MAXWIN         ; lines come from the inventory
wn_lo   = wn_inv+MAXWIN       ; line pointers WL*MAXWIN
wn_hi   = wn_lo+WL*MAXWIN
wn_buf  = wn_hi+WL*MAXWIN     ; 2 line buffers of 48 bytes per window
wn_end  = wn_buf+96*MAXWIN
win_list = wn_end             ; windows in drawing order
modal_stack = win_list+MAXWIN
; inventory (8 slots, it_on = 0 empty; slot 8 holds a new item)
it_on   = modal_stack+MAXWIN
it_id   = it_on+9
it_type = it_id+9
it_spr  = it_type+9
it_atk  = it_spr+9
it_heal = it_atk+9
it_hpmax = it_heal+9
it_trait = it_hpmax+9
it_stat = it_trait+9
it_idf  = it_stat+9
it_eq   = it_idf+9
it_end  = it_eq+9
; rooms
MAXROOM = 32
rm_x    = it_end
rm_y    = rm_x+MAXROOM
rm_w    = rm_y+MAXROOM
rm_h    = rm_w+MAXROOM
rm_oob  = rm_h+MAXROOM
rm_typ  = rm_oob+MAXROOM
rm_flr  = rm_typ+MAXROOM
rm_pool = rm_flr+MAXROOM      ; room_pool (types)
room_bg = rm_pool+MAXROOM     ; saved tiles under a room being placed (128)
strbuf  = room_bg+128         ; string builder (64)
inv_text = strbuf+64          ; 8 inventory lines of 48
G       = inv_text+8*48       ; globals
        .if G+256 > $d000
        .error "globals overflow"
        .endif

pl      = G+1       ; player entity index
pl_depth = G+2
pl_win  = G+3
pl_lvl  = G+4
pl_xp   = G+5       ; 2 bytes
pl_wpn  = G+7       ; inventory slot of the weapon, $ff = none
inv_n   = G+8       ; inventory.items
sleep   = G+9
phase   = G+10
floater_delay = G+11
camtx   = G+12
camty   = G+13
move_cam = G+14
next_btn = G+15     ; $ff = none
state   = G+16      ; 0 title, 1 level
next_state = G+17
change_state = G+18
fade_p  = G+19      ; fade_progress * 200 (signed)
fade_k  = G+20      ; palette fade steps shown
modal_top = G+21    ; $ff = none
nmodal  = G+22
nwin    = G+23
tried_anvil = G+24
tried_well = G+25
tried_altar = G+26
title_t = G+27      ; clock of the title prompt
s_time  = G+29      ; 2 bytes (turns, 16 bit)
hit_name = G+31     ; 2 bytes: name of what last hurt the hero
num_rooms = G+33
n_rooms = G+34      ; rooms in the list
n_pool  = G+35
mobs_placed = G+36
mobs_to_place = G+37
mobs_per_room = G+38
dropped = G+39
removed = G+40
rcx     = G+41
rcy     = G+42
dc      = G+43
back_bank = G+44
present_req = G+45
ticks   = G+46
tick_acc = G+47
hz      = G+48
bcb_n   = G+49
frame30 = G+50      ; 0..29
last_slot = G+51
tc_clock = G+52
in_held = G+53
in_cnt  = $1e90     ; 7 bytes, zeroed by clear_ram
in_armed = G+60
pal_k_shown = G+61
snd_add = G+62
mus_req = G+63
sfx_q   = G+64      ; 2 bytes
sfx_qn  = G+66
pot_rest = G+68     ; 2 bytes
wpn_slot_tmp = G+70
pl_hitc_seen = G+71
prev_bank = G+72
pl_blind = G+73     ; turns the hero stays blind
; sound state (4 channels)
ch_on   = G+80
ch_note = G+84
ch_accl = G+88
ch_acch = G+92
ch_spd  = G+96
ch_ls   = G+100
ch_le   = G+104
ch_pl   = G+108
ch_ph   = G+112
ch_prev = G+116
ch_pitch = G+120
ch_vol  = G+124
ch_fx   = G+128
ch_noise = G+132
snd_frame = G+142
ch_sfx  = G+144     ; 4 bytes: channel plays a sound effect
snd_addl = G+148
snd_addh = G+149
rtclok  = G+151
fx_dirty = G+152
VARS_END = G+160

        icl 'gen/params.asm'

        opt h+
        org $2000

; ============================================================ main
main
        sei
        lda #0
        sta NMIEN
        sta DMACTL
        sta SDMCTL
        cli
        lda #1
        sta NOCLIK
        jsr detect_vbxe
        bcs vbxe_ok
        jmp no_vbxe
vbxe_ok
        ; OS off: own NMI/IRQ vectors, RAM under the ROM
        sei
        lda #0
        sta NMIEN
        sta IRQEN
        lda PORTB
        and #$fe
        ora #$82
        sta PORTB
        jsr clear_ram
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #<irq
        sta $fffe
        lda #>irq
        sta $ffff
        lda #0
        sta COLBK
        sta PRIOR
        sta GRACTL
        lda #$ff
        sta next_btn
        sta modal_top
        sta pl_wpn
        sta mus_req
        lda #$7f
        sta in_armed            ; inputs count after a release
        lda #$ff
        sta pot_rest
        sta pot_rest+1
        lda RANDOM
        sta rng
        lda RANDOM
        sta rng+1
        lda RANDOM
        sta rng+2
        lda RANDOM
        ora #1
        sta rng+3
        ; PAL or NTSC pacing
        lda PAL
        and #$0e
        bne is_ntsc
        lda #50
        sta hz
        lda #<617
        sta snd_add
        jmp hz_done
is_ntsc lda #60
        sta hz
        lda #<514
        sta snd_add
hz_done
        jsr sound_init
        lda #$80
        sta hwb
        ldx #$7f                ; no music without the cartridge
        lda #0
mu_clr  sta lent,x
        dex
        bpl mu_clr
        jsr make_squares
        jsr vbxe_setup
        jsr pics_pal
        lda #1
        sta prev_bank           ; framebuffer 1 is shown, 0 is drawn next
        lda #$40
        sta NMIEN
        cli
        lda #200
        sta fade_p
        lda #0
        sta state
        jsr swap_title

main_loop
        lda ticks
        beq main_loop
        dec ticks
        jsr bcb_begin           ; level updates may queue map bakes
        jsr game_update
        jsr game_draw
        jsr bcb_kick            ; the blitter draws while the next tick runs
        jsr present
        jmp main_loop

        ; three framebuffers: wait until the previous frame is on screen,
        ; then queue this one; the next is drawn into the third buffer
present lda present_req
        bne present
        lda back_bank
        ora #$80
        sta present_req
        lda #3
        sec
        sbc prev_bank
        sec
        sbc back_bank
        ldx back_bank
        stx prev_bank
        sta back_bank
        rts

; wait for the next 30 Hz tick without drawing (PICO-8 flip())
flip    lda ticks
        beq flip
        dec ticks
        rts

clear_ram
        lda #0
        tay
        ldx #$04
cr_lo   stx cr_p+2
cr_p    sta $0400,y
        iny
        bne cr_p
        inx
        cpx #$20
        bne cr_lo
        ldx #$a0
cr_hi   stx cr_h+2
cr_h    sta $a000,y
        iny
        beq cr_next
        cpx #$bd
        bne cr_h
        cpy #$c0
        bne cr_h
        ; $bdc0-$bfff holds the loaded scenery helpers, not entity RAM.
        ldx #$bf
        ldy #0
cr_next inx
        cpx #$c9            ; $c900-$cfff: sound effects (loaded)
        bne cr_hi
        ldx #$d8
cr_os   stx cr_o+2
cr_o    sta $d800,y
        iny
        bne cr_o
        inx
        cpx #$fd            ; $fd00-$fff9: sound effects (loaded)
        bne cr_os
        ldx #NENT               ; map code -> entity id, the first match wins
an_l    ldy m_code,x
        txa
        sta anim_id,y
        dex
        bne an_l
        rts

; ------------------------------------------------------------ NMI
nmi     bit NMIST
        bvs nmi_vbi
        rti
nmi_vbi sta NMIRES
        pha
        txa
        pha
        tya
        pha
        inc rtclok
        lda present_req
        beq vbi_nopresent
        ldy #VB_BLIT            ; show the frame once the blitter is done
        lda (vb),y
        bne vbi_nopresent
        lda present_req
        and #3
        tax
        ldy #VB_XDL0
        lda #0
        sta (vb),y
        iny
        lda xdl_mid,x
        sta (vb),y
        iny
        lda #0
        sta (vb),y
        sta present_req
vbi_nopresent
        jsr apply_fade
        ; 30 Hz game ticks
        lda tick_acc
        clc
        adc #30
        cmp hz
        bcc vbi_noTick
        sbc hz
        ldx ticks           ; at most two ticks of backlog
        cpx #2
        bcs vbi_noTick
        inc ticks
vbi_noTick
        sta tick_acc
        .if SOUND
        jsr sound_tick
        lda cart_on             ; the music is in the cartridge
        beq vbi_nomus
        lda #MUS_BANK
        sta $d500+MUS_BANK
        jsr $a000
        ldx hwb
        sta $d500,x
vbi_nomus
        .endif
        sta POTGO
        pla
        tay
        pla
        tax
        pla
irq     rti
xdl_mid dta $d0,$d4,$d8

; ------------------------------------------------------------ input
; PICO-8 buttons: 0 left, 1 right, 2 up, 3 down, 4 O (close), 5 X (action).
; Joystick 0 + fire (X); keyboard W/A/S/D or the arrow keys, X/SPACE/
; RETURN = X, C/Z/ESC = O; the second button of a 2-button joystick
; (POT 0) = O.  btnp(): a press, then repeats after 15 ticks every 4.
read_buttons
        lda PORTA
        eor #15
        and #15
        tax
        lda stick_bits,x
        sta tmp
        lda TRIG0
        bne rb_nt
        lda tmp
        ora #$20
        sta tmp
rb_nt   lda SKSTAT
        and #4
        bne rb_nk
        lda KBCODE
        and #$3f
        tax
        lda key_bits,x
        ora tmp
        sta tmp
rb_nk   ; second joystick button on POT 0: any change from the rest level
        ; (sampled once the paddle scans have settled)
        .if USE_POT
        lda rtclok
        cmp #30
        bcc rb_np
        lda POT0
        cmp #128
        lda #0
        rol
        ldx pot_rest
        bpl rb_pk
        sta pot_rest
        jmp rb_np
rb_pk   cmp pot_rest
        beq rb_np
        lda tmp
        ora #$10
        sta tmp
        .endif
rb_np   ; tmp = held mask
        ldx #6
rb_loop lda tmp
        and bit_tab,x
        bne rb_held
        lda #0
        sta in_cnt,x
        lda in_armed
        and bit_tab_n,x
        sta in_armed
        jmp rb_next
rb_held lda in_armed
        and bit_tab,x
        bne rb_next             ; not released since start
        lda in_cnt,x
        bne rb_rep
        inc in_cnt,x
        jmp rb_press
rb_rep  inc in_cnt,x
        lda in_cnt,x
        sec
        sbc #16
        bcc rb_next
        and #3
        bne rb_next
rb_press
        lda rb_best             ; buttons are scanned 6..0: the highest wins
        bpl rb_next
        stx rb_best
rb_next dex
        bpl rb_loop
        lda next_btn
        bpl rb_done
        lda rb_best
        sta next_btn
rb_done lda #$ff
        sta rb_best
        rts
rb_best dta $ff
bit_tab   dta 1,2,4,8,16,32,64
bit_tab_n dta $fe,$fd,$fb,$f7,$ef,$df,$bf
; PORTA nibble (inverted: 1 = pressed): up 1, down 2, left 4, right 8
stick_bits
        dta 0,4,8,12,1,5,9,13,2,6,10,14,3,7,11,15
; keyboard code -> buttons: A D W S, + * - = (arrows), X V M RETURN, C Z N ESC, SPACE
key_bits
        dta $00,$00,$00,$00,$00,$00,$01,$02,$00,$00,$00,$00,$20,$00,$04,$08
        dta $20,$00,$10,$00,$00,$00,$20,$10,$00,$00,$00,$00,$10,$00,$00,$00
        dta $00,$40,$00,$10,$00,$20,$00,$00,$00,$00,$00,$00,$00,$00,$04,$00
        dta $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$02,$00,$00,$00,$08,$01

; ------------------------------------------------------------ no VBXE
no_vbxe
        lda #$22
        sta SDMCTL
        ldx #0
        lda #9              ; PUT BINARY
        sta $0342,x
        mwa #nv_text $0344,x
        mwa #nv_len $0348,x
        jsr $e456
        jmp *
nv_text dta $7d,c'DUSIOLEK requires VBXE (FX core) at $D600 or $D700',$9b
nv_len  = *-nv_text

        icl 'src/vbxe.asm'
        icl 'src/draw.asm'
        icl 'src/text.asm'
        icl 'src/util.asm'
        icl 'src/level.asm'
        icl 'src/floors.asm'
        icl 'src/entity.asm'
        icl 'src/items.asm'
        icl 'src/fluff.asm'
        icl 'src/windows.asm'
        icl 'src/game.asm'
        icl 'src/sound.asm'
        icl 'gen/intro.asm'
        icl 'gen/tables.asm'
strings_begin
        icl 'gen/strings.asm'
strings_end
stage_code
        icl 'src/stage.asm'
stage_end
        .if stage_end > $9000
        .error "main segment overlaps the MEMAC window"
        .endif
        ini basic_off

; ============================================================ loading
; The staging area $a000-$bfff is filled while the XEX loads; each INI
; routine copies it into VBXE memory.
        org $a000
        ins 'data/gfx.bin'
        ini stage_gfx
        org $a000
        ins 'data/gfx2.bin'
        ini stage_gfx2
        org $a000
        ins 'data/floors.bin'
        ini stage_floors
        org $a000
        ins 'data/stage.bin'
        ini stage_misc
        org $a000
        ins 'data/sfx.bin'
        ini stage_sfx
        org $a000
        ins 'data/intro.bin',0,8192
        ini stage_intro
        org $a000
        ins 'data/intro.bin',8192,6144
        ini stage_pages
        org $a000
        ins 'data/faces.bin'
        ini stage_faces
        org $a000
        ins 'data/events.bin'
        ini stage_events
        icl 'src/people.asm'            ; at $a000, runs in the window
        org $b800
        ins 'data/verses.bin'
        ini stage_people
        org $a000
        ins 'data/visitors.bin'
        ini stage_visitors
        org $a000
        ins 'data/title.bin',0,8192
        ini stage_title1
        org $a000
        ins 'data/title.bin',8192,8192
        ini stage_title2
        org $a000
        ins 'data/lair2.bin'
        ini stage_lair2
        org stage_code          ; the loading routines are done: game code replaces them
        icl 'src/late.asm'
code_end
        .if code_end > $9000
        .error "late code overlaps the MEMAC window"
        .endif
        .print "main code ends at ", code_end, ", loading code at ", stage_end
        icl 'src/quest.asm'
        org $bdc0
        icl 'src/scenery.asm'
        icl 'src/intro.asm'
        icl 'src/look.asm'
        .if * > $c000
        .error "scenery code overlaps windows"
        .endif
        run main
