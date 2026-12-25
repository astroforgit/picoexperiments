shot_dx dta 0,0,0,0,$ff,$ff,$ff,$ff,1,1,1,1
deltax dta $ff,0,1
 .ifdef STOCK_ATARI
 dta $fe,2,$fd,3
 .endif
pot_rest dta 0,0
lastframe dta 0
mode dta 0
back dta 0
latch dta 0
ticks dta 0
state
px dta 0
py dta 0
lives dta 0
iframes dta 0
cooldown dta 0
volley dta 0
charge dta 0
score dta 0,0,0
 .ifndef STOCK_ATARI
 dta 0
 .endif
chain dta 0
chain_timer dta 0
enx :NEN dta 0
eny :NEN dta 0
ehp :NEN dta 0
hitflash :NEN dta 0
hitx :NEN dta 0
hity :NEN dta 0
hitw :NEN dta 0
hith :NEN dta 0
etype :NEN dta 0
 .ifdef STOCK_ATARI
epat :NEN dta 0
 .else
shot_link :NEN dta 0
shot_head dta 255
 .endif
sx :NS dta 0
sy :NS dta 0
endstate
bx :NB dta 0
by :NB dta 0
bdx :NB dta 0
