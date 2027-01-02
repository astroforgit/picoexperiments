; Names shared with the VBXE version (../lich.asm): the same rules run on the same variables,
; only the entity arrays have moved, because the cartridge covers $a000-$bfff.
LOCKED_EXIT = 1                 ; the stairs are in the locked chamber of the mission
SOUND   = 1
USE_POT = 0         ; 1 = second joystick button on POT 0
MAXENT  = 224
MAXPART = 48
MAXFLT  = 12
MAXWIN  = 8

; ------------------------------------------------------------ zero page
ptr     = $82
ptr2    = $84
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
w_i     = $d2       ; current window
p_i     = $d3       ; current particle
i_i     = $d4       ; current item
lp      = $d5       ; loop index (outer loops)
lp2     = $d6
snd_t   = $e0       ; sound scratch (VBI only) 8 bytes
snd_p   = $e8       ; 2 bytes (VBI only)

TMAP    = $0800
FOG     = $d800
OCC     = $e800
at_zero = PMG+$300             ; 128 zero bytes (a map row outside the map)
sq_lo   = $fb00               ; squares 0..127
sq_hi   = $fc00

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

tc_end  = $1800                 ; (the modules check that their scratch lies above)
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

; entities
e_id    = ENTS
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
        .if e_end > TXT
        .error "the entities overlap the window text"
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
itp_w   = $1e80     ; window with the picture of a thing, zeroed by clear_ram
itp_id  = itp_w+1   ; the thing just found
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

