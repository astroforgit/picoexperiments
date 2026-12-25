; Zero page. Nothing here is loaded; everything is cleared at start.
        org $02
t0      .ds 1
t1      .ds 1
t2      .ds 1
t3      .ds 1
t4      .ds 1
t5      .ds 1
t6      .ds 1
t7      .ds 1
p0      .ds 2
p1      .ds 2
p2      .ds 2
px      .ds 1                   ; collision probe
py      .ds 2
ox      .ds 1                   ; object centre for overlap and drawing
oy      .ds 2
cam     .ds 2                   ; wanted first line
ccam    .ds 2                   ; first line held by the rings
back    .ds 1                   ; ring being drawn, 0 or 1
lcount  .ds 1

; Interrupt side
v0      .ds 1
v1      .ds 1
v2      .ds 1
v3      .ds 1
v4      .ds 1
v5      .ds 1
vp      .ds 2
dli_i   .ds 1
swap    .ds 1                   ; set by present, cleared once shown
ticks   .ds 1                   ; 1/50 s steps waiting to be played
frames  .ds 1
ntsc    .ds 1
ntsc6   .ds 1

; The running actor (hero, or the boss while his turn is played). ACTOR_SIZE
; bytes are exchanged with boss_actor.
actor
ax      .ds 2                   ; 8.8 centre
ay      .ds 3                   ; 16.8 feet
avx     .ds 2
avy     .ds 2
akeys   .ds 1                   ; bit per direction, $10/$20 run left/right
ajump   .ds 1
ghook   .ds 1                   ; 0 none, 1 flying, 2 pulling
gdir    .ds 1
gcool   .ds 1
hx      .ds 1
hy      .ds 2
aflip   .ds 1
awet    .ds 1
awas    .ds 1                   ; wet last time; $FF unknown
adead   .ds 1
aanim   .ds 1                   ; animation number
astep   .ds 1
atime   .ds 1
aframe  .ds 1
isboss  .ds 1
abub    .ds 1
actor_end
ACTOR_SIZE = actor_end-actor
        ert actor_end > $100

        org $0200
linelo  .ds 256                 ; line -> address low byte
linehi  .ds 256                 ; line -> $00-$1F
        org $0400
bufhi   .ds 1

; Rectangles to put back from the clean ring, 32 for each screen ring
MAXRECT = 32
r_line  .ds MAXRECT*2
r_h     .ds MAXRECT*2
r_col   .ds MAXRECT*2
r_w     .ds MAXRECT*2
r_n     .ds 2

; Per ring display list bookkeeping
d_seg   .ds 6                   ; LMS positions, 3 per ring, $FF unused
d_end   .ds 2
d_dli   .ds 16                  ; positions with the DLI bit, $FF unused
c_pf2   .ds 16                  ; colours in screen order, 8 per ring
c_pf1   .ds 16
d_cam   .ds 4                   ; camera of each ring: lo,lo,hi,hi

; What the next shown frame wants from the players
s_hx    .ds 2                   ; hair X, hero then boss
s_hy    .ds 2                   ; first PM line, 0 = hidden
s_hlo   .ds 2
s_hhi   .ds 2
s_rx    .ds 2                   ; vertical ropes: X, first line, end line
s_ra    .ds 2
s_rb    .ds 2
s_en    .ds 1                   ; thwomp eyes
s_ep    .ds 8                   ; player 1..3
s_ey    .ds 8
s_ek    .ds 8                   ; 0 awake, 1 active
s_ex    .ds 4                   ; X per player
s_mode  .ds 1                   ; 0 eyes, 1 water, 2 lava
; What is in player memory now
o_hy    .ds 2
o_ra    .ds 2
o_rb    .ds 2
o_en    .ds 1
o_ep    .ds 8
o_ey    .ds 8
o_mode  .ds 1
o_cam   .ds 2

fade    .ds 1
title_on .ds 1                  ; the title picture is shown
menu_i  .ds 1
page    .ds 1                   ; story or credits: no game behind the text
box_y   .ds 1                   ; ring line of the box
box_h   .ds 1
music_on .ds 1
hardmode .ds 1
flag_now .ds 1                  ; checkpoint to restart from, $FF none
seenboss .ds 1
quit    .ds 1
shake   .ds 1
story   .ds 1
st_time .ds 1
locked  .ds 1                   ; camera held at the boss room

joy     .ds 1                   ; keys as direction bits, $80 fire
joyold  .ds 1
joynew  .ds 1

pl      .ds 1                   ; hero box for the deadly tests
pcy     .ds 2

th_x    .ds 9
th_y0   .ds 9
th_y1   .ds 9
th_f    .ds 9
th_v0   .ds 9
th_v1   .ds 9
th_s    .ds 9
th_t    .ds 9
th_d    .ds 9
mo_xf   .ds 8
mo_x    .ds 8
mo_yf   .ds 8
mo_y0   .ds 8
mo_y1   .ds 8
mo_d    .ds 8
ca_t    .ds 4
BALLS = 5
ba_on   .ds BALLS
ba_xf   .ds BALLS
ba_x    .ds BALLS
ba_yf   .ds BALLS
ba_y0   .ds BALLS
ba_y1   .ds BALLS
ba_vx0  .ds BALLS
ba_vx1  .ds BALLS
ba_vy0  .ds BALLS
ba_vy1  .ds BALLS
bt_s    .ds 4                   ; 0 asleep, 1 flying, 2 stunned, $FF dead
bt_h    .ds 4
bt_t    .ds 4
bt_xf   .ds 4
bt_x    .ds 4
bt_yf   .ds 4
bt_y0   .ds 4
bt_y1   .ds 4
bt_vx0  .ds 4
bt_vx1  .ds 4
bt_vy0  .ds 4
bt_vy1  .ds 4
PUFFS = 10
pf_t    .ds PUFFS
pf_k    .ds PUFFS
pf_xf   .ds PUFFS
pf_x    .ds PUFFS
pf_yf   .ds PUFFS
pf_y0   .ds PUFFS
pf_y1   .ds PUFFS
pf_vx0  .ds PUFFS
pf_vx1  .ds PUFFS
pf_vy0  .ds PUFFS
pf_vy1  .ds PUFFS
pf_next .ds 1

boss_actor .ds ACTOR_SIZE
boss_on  .ds 1
boss_hp  .ds 1
boss_act .ds 1
boss_pc  .ds 1
boss_t   .ds 1
boss_gl  .ds 1

m_song  .ds 1                   ; 0 none, 1 caves, 2 boss
m_order .ds 1
m_row   .ds 1
m_rows  .ds 1
m_acc   .ds 1
m_lead  .ds 1                   ; volumes
m_bass  .ds 1
m_drum  .ds 1
m_dtype .ds 1
m_step  .ds 1
fx_id   .ds 1                   ; effect asked for, $FF none
fx_lo   .ds 1
fx_hi   .ds 1
fx_n    .ds 1
fx_i    .ds 1

text_l  .ds 1
text_x  .ds 1
text_y  .ds 1
text_i  .ds 1
late    .ds 1                   ; frames that needed more than one 1/50 s
vars_end
        ert vars_end > $0800
