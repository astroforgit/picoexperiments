; Extended bank 1, immediately after the room art. Entry points are
; invoked from resident code with PORTB=$e7. Never switch banks here.
passmode = $84ec
cursor = $84ed
passdigits = $84ee
menukey = $84f3
passhold = $84f4
resume = $84f5
attackrate = $84f6
 .ifndef XE_MODE
; The feature code executes from ROM. Its variables need real RAM.
romvars = $0600
paintone = romvars
painttwo = romvars+1
sparkink = romvars+2
radius = romvars+3
sourcex = romvars+4
sourcey = romvars+5
predictx = romvars+6
predicty = romvars+7
radii = romvars+8
 .endif
defaults
 .ifndef XE_MODE
 lda #0
 ldx #15
clearvars
 sta romvars,x
 dex
 bpl clearvars
 .endif
 lda #0
 ldx #$21
resetplus
 sta difficulty,x
 dex
 bpl resetplus
 inc difficulty
 lda #255
 sta startat
 sta $2fc
 rts
newrun
 lda resume
 bne retrygame
 lda #3
 sta continues
retrygame
 lda #0
 sta resume
 sta reserve+1
 sta reserve+2
 sta bubble
 sta dropseq
 sta droneaim
 ldx difficulty
 lda recovery,x
 sta safety
 lda hostilemask,x
 sta firerate
 lda attackdelay,x
 sta attackrate
 rts
recovery dta 66,40,28,21
hostilemask dta 127,63,31,31
attackdelay dta 18,0,246,240
checkpoint
 lda startat
 bmi beginning
 sta room
 lda #255
 sta startat
beginning rts

; Four decimal digits with a checksum. The last two digits encode
; the room and the first pair distinguish real checkpoints.
makepass
 ldy #0
 sty tmp
 tax
 inx
 txa
divide10
 cmp #10
 bcc passtail
 sbc #10
 inc tmp
 bne divide10
passtail
 sta passdigits+3
 lda tmp
 sta passdigits+2
 txa
 asl
 clc
 adc tmp
 adc #7
 jsr digitmod
 sta passdigits
 txa
 clc
 adc passdigits+3
 adc #3
 jsr digitmod
 sta passdigits+1
 rts
digitmod
 cmp #10
 bcc reduced
 sbc #10
 bcs digitmod
reduced rts
printpass
 ldx #0
passloop
 lda passdigits,x
 clc
 adc #16
 sta hud,y
 iny
 inx
 cpx #4
 bne passloop
 rts
pausecode
 lda room
 jsr makepass
 ldy #32
 jmp printpass

showoptions
 lda #0
 sta songpos
 sta songbeat
 sta passmode
 sta passhold
 sta menukey
 sta chime
 lda phase
 cmp #1
 beq optionline
 lda hund
 cmp record
 bcc lowrun
 bne highrun
 lda score
 cmp record+1
 bcc lowrun
highrun
 lda hund
 sta record
 lda score
 sta record+1
lowrun
 lda phase
 cmp #2
 bne optionline
 lda room
 jsr makepass
optionline
 ldx #39
linecopy
 lda titleline,x
 ldy phase
 cpy #1
 beq putline
 lda endline,x
 cpy #3
 beq putline
 lda continues
 beq outoftries
 lda retryline,x
 jmp putline
outoftries
 lda lostline,x
putline
 sta hud,x
 dex
 bpl linecopy
 lda phase
 cmp #2
 bne titleorwon
 lda continues
 beq noleft
 clc
 adc #16
 sta hud+17
noleft
 ldy #5
 jmp printpass
titleorwon
 lda record
 ldx #33
 jsr digits
 lda record+1
 ldx #35
 jsr digits
 lda phase
 cmp #1
 bne menuok
 lda sector
 clc
 adc #17
 sta hud+7
 lda difficulty
 asl
 asl
 asl
 tay
 ldx #0
rankcopy
 lda ranks,y
 sta hud+10,x
 iny
 inx
 cpx #8
 bne rankcopy
menuok rts
titleline dta d'SECTOR 1  NORMAL   OPTION CODE HI000000 '
retryline dta d'CODE 0000  RETRY 3  FIRE YES  LEFT MENU '
lostline dta d'CODE 0000     NO RETRIES     FIRE MENU  '
endline dta d'ALL SECTORS CLEAR   FIRE MENU  HI000000 '
ranks dta d'EASY    NORMAL  HARD    MAYHEM  '
passwordline dta d'PASSWORD  0000   FIRE GO   OPTION BACK  '

choices
 jsr soundtrack
 lda $d01f
 and #4
 bne releasedopt
 lda passhold
 jne menuloop
 inc passhold
 lda phase
 cmp #1
 jne menuloop
 lda passmode
 eor #1
 sta passmode
 jeq redraw
 lda #0
 sta cursor
 jsr makepass
 jmp passshow
releasedopt
 lda #0
 sta passhold
 lda passmode
 jne editpass
 lda $d01f
 and #2
 jeq guide
 lda $d010
 and #1
 bne releasedfire
 lda prev
 jne menuloop
 inc prev
 lda phase
 cmp #1
 jeq newgame
 cmp #2
 jne title
 lda continues
 jeq title
 dec continues
 inc resume
 lda room
 sta startat
 jmp newgame
releasedfire
 lda #0
 sta prev
 lda $d300
 eor #255
 and #15
 bne picked
 sta menukey
 jmp menuloop
picked
 ldx menukey
 jne menuloop
 inc menukey
 ldx phase
 cpx #1
 jne title
 cmp #4
 bcs movestart
 and #1
 bne easier
 inc difficulty
 inc difficulty
easier
 dec difficulty
 lda difficulty
 and #3
 sta difficulty
 jmp redraw
movestart
 and #4
 bne backward
 inc sector
 inc sector
backward
 dec sector
 lda sector
 and #7
 sta sector
redraw
 jsr optionline
 jmp menuloop

editpass
 lda $d010
 and #1
 beq submit
 lda #0
 sta prev
 lda $d300
 eor #255
 and #15
 bne editkey
 sta menukey
 jmp menuloop
editkey
 ldx menukey
 jne menuloop
 inc menukey
 ldx cursor
 cmp #4
 bcs shiftkey
 and #1
 beq digitdown
 inc passdigits,x
 lda passdigits,x
 cmp #10
 bcc passshow
 lda #0
 beq writedigit
digitdown
 dec passdigits,x
 bpl passshow
 lda #9
writedigit
 sta passdigits,x
 jmp passshow
shiftkey
 and #4
 bne backkey
 inx
 inx
backkey
 dex
 txa
 and #3
 sta cursor
passshow
 ldx #39
passcopy
 lda passwordline,x
 sta hud,x
 dex
 bpl passcopy
 ldy #10
 jsr printpass
 ldx cursor
 lda hud+10,x
 ora #128
 sta hud+10,x
 jmp menuloop
submit
 lda prev
 jne menuloop
 inc prev
 ldx #3
safeinput
 lda passdigits,x
 sta hud+48,x
 dex
 bpl safeinput
 lda passdigits+2
 asl
 asl
 adc passdigits+2
 asl
 adc passdigits+3
 sec
 sbc #1
 cmp #94
 bcs invalidcode
 sta startat
 jsr makepass
 ldx #3
matchpass
 lda passdigits,x
 cmp hud+48,x
 bne invalidcode
 dex
 bpl matchpass
 ldx #7
findsector
 lda startat
 cmp sectors,x
 bcs foundsector
 dex
 bpl findsector
foundsector
 stx sector
 jmp newgame
invalidcode
 lda #255
 sta startat
 ldx #3
recoverpass
 lda hud+48,x
 sta passdigits,x
 dex
 bpl recoverpass
 lda #$81
 sta hud+15
 jmp menuloop

; A short two-voice title tune and a low boss ostinato. Voice three
; yields to pickup and exit cues, voice four to the laser warning.
soundtrack
 lda $2fc
 cmp #37
 bne checkmusic
 lda #255
 sta $2fc
 lda soundoff
 eor #1
 sta soundoff
checkmusic
 lda chime
 bne musicdone
 lda soundoff
 bne muteplus
 lda phase
 ora warden
 beq muteplus
 dec songbeat
 bpl musicdone
 lda #6
 sta songbeat
 inc songpos
 lda songpos
 and #31
 tax
 lda phase
 beq bassline
 lda theme,x
 sta $d204
 txa
 and #7
 tax
 lda dronebass,x
 sta $d206
 lda #$a2
 sta $d207
 lda #$a4
 sta $d205
 rts
bassline
 lda drive,x
 sta $d204
 lda #$a2
 sta $d205
musicdone rts
muteplus
 lda #0
 sta $d205
 ldx phase
 beq musicdone
 sta $d207
 rts
theme dta 71,53,47,35,53,47,35,31,79,59,53,39,59,53,39,35
 dta 94,71,59,47,71,59,47,39,79,53,47,39,35,39,47,53
dronebass dta 143,143,143,143,107,107,107,107
drive dta 143,143,107,143,127,143,95,107,143,143,107,143,127,143,85,95
 dta 161,161,121,161,143,161,107,121,161,161,121,161,143,127,107,95

roomplus
 ; A room of our own may offer a pickup from the start.
 lda entry+6
 beq nogiven
 ldx left
 beq nogiven
 sta pick
 lda entry+7
 and #$f0
 clc
 adc #10
 sta gx
 lda entry+7
 asl
 asl
 asl
 asl
 clc
 adc #12
 sta gy
nogiven
 lda room
 cmp #36
 bne noring
 lda warden
 beq noring
 ldx #10
ringinit
 lda #4
 sta life,x
 lda #1
 sta ai,x
 jsr ringmotion
 dex
 bne ringinit
noring
 lda #0
 ldx #blasts
clearblasts
 sta blasttime,x
 dex
 bpl clearblasts
 sta shock
 sta songbeat
 sta songpos
 sta $d207
 lda bubble
 beq ordinaryguard
 sta inv
ordinaryguard
 lda room
 cmp #93
 bne roomok
 lda warden
 beq roomok
 ; Small detachable guns use the 3W star frame instead of three
 ; half-hidden full-sized tanks. Their hit areas track their mounts.
 ldx #3
guntower
 lda #37
 sta kind,x
 lda #6
 sta rx,x
 lda #11
 sta ry,x
 sta xspan,x
 lda #21
 sta yspan,x
 dex
 bne guntower
 jsr dockguns
roomok rts
dockguns
 ldx #3
docknext
 lda ex
 clc
 adc podmount-1,x
 sta ex,x
 lda ey
 clc
 adc podheight-1,x
 sta ey,x
 dex
 bne docknext
 rts
podmount dta 224,0,32
podheight dta 28,4,28

; Nobody waits in an empty room. Bring the next source forward to
; 32 frames, which leaves time for its warning lights to flash.
hurry
 lda slots
 bne hurried
 ldx wavecount
 beq hurried
 lda #255
 sta tmp
soonest
 dex
 lda waveleft,x
 beq notsooner
 lda wavehi,x
 bne notsooner
 lda wavelo,x
 cmp tmp
 bcs notsooner
 sta tmp
notsooner
 cpx #0
 bne soonest
 lda tmp
 sec
 sbc #32
 bcc hurried
 beq hurried
 sta tmp
 ldx wavecount
forward
 dex
 lda waveleft,x
 beq forwarded
 sec
 lda wavelo,x
 sbc tmp
 sta wavelo,x
 bcs forwarded
 dec wavehi,x
forwarded
 cpx #0
 bne forward
hurried rts

; The top bit of a source's strength marks a formation. Its members
; cross the room in a straight line before they start to hunt.
setmarch
 lda life,x
 bpl marchset
 and #127
 sta life,x
 lda #220
 sta emerge,x
marchset rts
; Carry set while marching. Then contact and shooting count as usual.
marching
 lda emerge,x
 cmp #12
 bcc marchset
 lda tick
 clc
 adc enemyphase,x
 sta delay
 sec
 rts

; A new explosion replaces the newest slot. Keep the one already burning
; there. Its place picks the slot, so a bomb lights up the whole room
; instead of the last few neighbours.
keepblast
 ; Stopping the last delivery on its way pays 1,000 points.
 lda emerge,x
 cmp #12
 bcc nocourier
 lda kind,x
 cmp #10
 bne nocourier
 clc
 lda score
 adc #10
 cmp #100
 bcc couriersum
 sbc #100
 inc hund
couriersum
 sta score
 lda #12
 sta notice
 lda #55
 sta noticetime
nocourier
 lda ft
 beq blastkept
 lda fy
 lsr
 clc
 adc fx
 lsr
 lsr
 lsr
 lsr
 and #blasts-1
 tay
 lda ft
 sta blasttime,y
 lda fx
 sta blastx,y
 lda fy
 sta blasty,y
blastkept rts

; Weapon reserves survive switching, room changes and partial refills.
inventory
 lda $d01f
 and #4
 bne optoff
 lda gunkey
 bne invdone
 inc gunkey
 ldx gun
 inx
 cpx #3
 bcs cannonback
 lda reserve,x
 bne useammo
 inx
 cpx #3
 bcs cannonback
 lda reserve,x
 bne useammo
cannonback
 ldx #0
 lda #0
useammo
 stx gun
 sta ammo
 rts
optoff
 lda #0
 sta gunkey
invdone rts
stash
 ldx gun
 lda ammo
 sta reserve,x
 rts

rollitem
 inc dropseq
 lda dropseq
 and #15
 tay
 lda supplies,y
 rts
supplies dta 11,5,2,9,6,1,3,7,10,5,8,6,12,4,1,9

takeitem
 lda pick
 cmp #5
 bcc simple
 cmp #7
 beq onebomb
 cmp #8
 beq shieldplus
 cmp #9
 beq deploybot
 cmp #10
 beq megabomb
 cmp #11
 beq onelife
 cmp #12
 beq bonus
 sec
 sbc #4
 tax
 lda reserve,x
 clc
 adc #60
 cmp #100
 bcc newstock
 lda #99
newstock
 sta reserve,x
 jsr useammo
 jmp taken
onebomb
 lda bombs
 cmp #9
 jcs taken
 inc bombs
 jmp taken
shieldplus
 lda #0
 sta power
 sta timer
 lda #250
 sta inv
 sta bubble
 jmp taken
megabomb
 jsr detonate
 jmp taken
onelife
 lda lives
 cmp #9
 jcs taken
 inc lives
 jmp taken
bonus
 clc
 lda score
 adc #25
 cmp #100
 bcc pointsok
 sbc #100
 inc hund
pointsok
 sta score
 jmp taken
simple
 sec
 sbc #1
 bne install
 lda #10
 sta hp
 jmp taken
deploybot
 lda #4
install
 sta power
 lda bubble
 beq nofield
 lda #0
 sta bubble
 sta inv
nofield
 lda #255
 sta timer
 jmp taken

; Flame projectiles neutralise approaching hostile shots. The
; two radii cover crossing paths between consecutive updates.
deflect
 ldy #23
screenfire
 lda age,y
 beq otherfire
 lda bx,y
 sec
 sbc xx
 clc
 adc #6
 cmp #13
 bcs otherfire
 lda by,y
 sec
 sbc yy
 clc
 adc #12
 cmp #25
 bcs otherfire
 lda #0
 sta age,y
otherfire
 dey
 cpy #15
 bne screenfire
 rts

; The satellite originates its own short bursts, never consumes the
; player's fuel, and rotates independently of the joystick heading.
gadgets
 lda bubble
 beq norim
 dec bubble
norim
 lda tick
 lsr
 lsr
 and #15
 sta orbit
 lda power
 cmp #4
 bne quietbot
 ldy orbit
 lda px
 clc
 adc circlex,y
 sta drx
 lda py
 clc
 adc circley,y
 sta dry
 lda tick
 and #7
 bne quietbot
 ldx #15
botspace
 lda age,x
 beq botfire
 dex
 bpl botspace
quietbot rts
botfire
 lda drx
 cmp #160
 bcs quietbot
 sta bx,x
 lda dry
 cmp #190
 bcs quietbot
 sta by,x
 lda droneaim
 clc
 adc #3
 and #7
 sta droneaim
 tay
 lda dx,y
 asl
 asl
 sta vx,x
 lda dy,y
 asl
 asl
 sta vy,x
 lda #2
 sta payload,x
 lda #0
 sta picture,x
 lda #28
 sta age,x
 rts
circlex dta 0,4,7,9,10,9,7,4,0,252,249,247,246,247,249,252
circley dta 236,238,242,248,0,8,14,18,20,18,14,8,0,248,242,238

; X is the current actor. A set carry means movement has been
; handled but contact and firing still run in the common loop.
tactics
 lda room
 cmp #36
 bne nextspecies
 lda warden
 beq nextspecies
 jmp ringmotion
nextspecies
 lda room
 cmp #93
 bne wild
 lda warden
 beq wild
 cpx #3
 bne mounted
 jsr dockguns
 ldx #3
mounted
 lda tick
 clc
 adc enemyphase,x
 sta delay
 sec
 rts
wild
 lda kind,x
 tay
 lda behaviour,y
 beq defaultmove
 sta tmp2
 lda tick
 clc
 adc enemyphase,x
 sta delay
 and #1
 bne intercept
 lda delay
 and #63
 cmp #40
 bcc defaultmove
 lda tmp2
 cmp #2
 beq withdraw
 cmp #3
 beq surgefast
 ; Flankers sidestep on both sides of their pursuit line.
 lda delay
 and #64
 beq sidestep
 lda ex,x
 cmp #143
 bcs changeback
 inc ex,x
 sec
 rts
sidestep
 lda ex,x
 cmp #17
 bcc changeback
 dec ex,x
 sec
 rts
withdraw
 lda ex,x
 sec
 sbc px
 jsr absval
 cmp #25
 bcs defaultmove
 lda ey,x
 cmp py
 bcc retreatup
 cmp #156
 bcs changeback
 inc ey,x
 sec
 rts
retreatup
 cmp #35
 bcc changeback
 dec ey,x
 sec
 rts
surgefast
 ; Accelerate in bursts rather than moving through the target.
 lda ex,x
 cmp px
 beq defaultmove
 bcc advanceeast
 cmp #16
 bcc defaultmove
 dec ex,x
 clc
 rts
advanceeast
 cmp #144
 bcs defaultmove
 inc ex,x
defaultmove
 clc
 rts
intercept
 lda tmp2
 cmp #2
 bne changeback
 lda delay
 and #31
 cmp #15
 bne changeback
 lda py
 sec
 sbc ey,x
 jsr absval
 cmp #60
 bcs changeback
 jsr leadshot
changeback
 sec
 rts
behaviour
 dta 0,0,0,0,0,0,0,0,0,3,2,2,2,1,1,0
 dta 3,0,1,2,1,3,1,0,2,2,2,2,2,2,2,0
 dta 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
 dta 0,0,0,0,0,0,0,0,0

; Short masked effects share the existing two-line restore queue.
; It accommodates 127 spans per frame. The busiest case uses under 90.
specialicon
 lda pick
 sec
 sbc #9
 asl
 asl
 asl
 asl
 tax
 lda gx
 sec
 sbc #4
 bcs iconleft
 lda #0
iconleft
 cmp #153
 bcc iconx
 lda #152
iconx
 sta xx
 lda gy
 sec
 sbc #8
 bcs icontop
 lda #0
icontop
 cmp #177
 bcc icony
 lda #176
icony
 sta yy
drawicon
 lda #4
 sta count
iconrow
 jsr glyphpair
 inc xx
 inc xx
 inc xx
 inc xx
 jsr glyphpair
 sec
 lda xx
 sbc #4
 sta xx
 clc
 lda yy
 adc #4
 sta yy
 dec count
 bne iconrow
 rts
glyphpair
 lda icons,x
 sta paintone
 lda icons+2,x
 sta painttwo
 jsr locatepair
 jsr writepair
 inx
 txa
 and #1
 bne glyphend
 inx
 inx
glyphend rts
icons
 ; Drone with outstretched rotors, detonator, extra life, star.
 dta $3f,$fc,$ea,$ab,$c3,$c3,$dd,$77,$cd,$73,$c3,$c3,$ea,$ab,$3f,$fc
 dta $3f,$fc,$ea,$ab,$c4,$13,$d1,$47,$c5,$13,$d0,$47,$ea,$ab,$3f,$fc
 dta $3f,$fc,$ea,$ab,$d4,$57,$d5,$57,$c5,$53,$c1,$43,$ea,$ab,$3f,$fc
 dta $3f,$fc,$ea,$ab,$c2,$83,$da,$a7,$c6,$93,$c8,$23,$ea,$ab,$3f,$fc
; Signs beside the doors: a cleaver for the hard way, a loaf for the quiet one.
 dta $3f,$f0,$3f,$f0,$3a,$b0,$3f,$f0,$3f,$f0,$00,$14,$00,$05,$00,$05
 dta $00,$00,$05,$50,$17,$54,$5d,$75,$75,$d5,$55,$55,$2a,$a8,$00,$00
signs
 lda entry+5
 beq signsdone
 sta oldx
 ldx #0
nextsign
 lda info,x
 beq signsdone
 stx oldy
 lda oldx
 and #3
 beq nosign
 asl
 asl
 asl
 asl
 clc
 adc #48
 sta tmp
 lda info,x
 cmp #80
 bcc signeast
 sbc #14
 jmp signx
signeast
 adc #6
signx
 sta xx
 lda info+1,x
 sec
 sbc #8
 bcs signhigh
 lda #0
signhigh
 cmp #177
 bcc signlow
 lda #176
signlow
 sta yy
 ldx tmp
 jsr drawicon
nosign
 lsr oldx
 lsr oldx
 lda oldy
 clc
 adc #3
 tax
 cpx #9
 bne nextsign
signsdone rts
 .ifdef XE_MODE
paintone dta 0
painttwo dta 0
 .endif
locatepair
 lda yy
 lsr
 tay
 lda xx
 lsr
 lsr
 clc
 adc rowlo,y
 sta dst
 lda rowhi,y
 adc back
 sta dst+1
 ldy beamcount
 lda dst
 sta (beam),y
 iny
 lda dst+1
 sta (beam),y
 iny
 sty beamcount
 rts
writepair
 ldy #0
 lda paintone
 sta (dst),y
 ldy #40
 lda painttwo
 sta (dst),y
 rts

flare
 lda xx
 cmp #160
 bcs extinguish
 lda yy
 cmp #188
 bcs extinguish
 jsr locatepair
 lda xx
 and #3
 ora sparkink
 tay
 lda beamink,y
 sta tmp
 .ifdef STATION
 lda beamkeep,y
 sta keepbits
 lda beamtail,y
 sta inkbits
 ldy #40
 lda (dst),y
 and keepbits
 ora inkbits
 sta (dst),y
 ldy #0
 lda (dst),y
 and keepbits
 ora tmp
 .else
 lda beamtail,y
 ldy #40
 ora (dst),y
 sta (dst),y
 ldy #0
 lda tmp
 ora (dst),y
 .endif
 sta (dst),y
extinguish rts
 .ifdef XE_MODE
sparkink dta 0
 .endif
sparks
 lda power
 cmp #4
 bne testshield
 lda drx
 sta xx
 lda dry
 sta yy
 lda #8
 sta sparkink
 jsr flare
 lda xx
 sec
 sbc #2
 sta xx
 lda #0
 sta sparkink
 jsr flare
 lda xx
 clc
 adc #4
 sta xx
 jsr flare
testshield
 lda bubble
 beq spray
 lda #0
 sta sparkink
 ldx orbit
 txa
 and #1
 tax
shieldring
 lda px
 clc
 adc circlex,x
 sta xx
 lda py
 clc
 adc circley,x
 sta yy
 jsr flare
 inx
 inx
 cpx #16
 bcc shieldring
spray
 lda shock
 beq debris
 dec shock
 lda #15
 sec
 sbc shock
 asl
 asl
 sta radius
 lda px
 sta sourcex
 lda py
 sta sourcey
 lda #8
 sta sparkink
 jsr expanding
debris
 lda ft
 beq beams
 lda #9
 sec
 sbc ft
 asl
 sta radius
 lda fx
 sta sourcex
 lda fy
 sta sourcey
 lda #4
 sta sparkink
 jsr expanding
beams
 lda gun
 beq floorlights
 ldx #15
muzzletrail
 lda age,x
 beq nexttrail
 lda picture,x
 beq nexttrail
 sta sparkink
 lda vx,x
 cmp #128
 ror
 sta tmp
 sec
 lda bx,x
 sbc tmp
 sta xx
 lda vy,x
 cmp #128
 ror
 sta tmp
 sec
 lda by,x
 sbc tmp
 sta yy
 lda tick
 eor age,x
 and #2
 beq drawtrail
 lda #4
 sta sparkink
drawtrail
 jsr flare
nexttrail
 dex
 bpl muzzletrail
floorlights
 lda warden
 bne effectdone
 lda left
 beq opening
 jsr floorpulse
 ldx wavecount
 beq effectdone
 lda #4
 sta sparkink
beacons
 dex
 lda waveleft,x
 beq coldvent
 lda wavehi,x
 bne coldvent
 lda wavelo,x
 cmp #28
 bcs coldvent
 and #4
 bne coldvent
 ldy waveidx,x
 lda info,y
 sta xx
 lda info+1,y
 sta yy
 jsr flare
coldvent
 cpx #0
 bne beacons
effectdone rts
opening
 lda wcollapse
 jne effectdone
 jsr signs
 lda #0
 sta sparkink
 ldx #0
eachport
 lda info,x
 beq effectdone
 sta xx
 lda info+1,x
 sta yy
 lda chime
 cmp #16
 bcc portopen
 lda #32
 sec
 sbc chime
 lsr
 jmp portdistance
portopen
 lda tick
 lsr
 and #7
portdistance
 sta tmp2
 lda xx
 sec
 sbc tmp2
 sta xx
 jsr flare
 lda info,x
 clc
 adc tmp2
 sta xx
 jsr flare
 inx
 inx
 inx
 cpx #9
 bne eachport
 rts

 .ifdef XE_MODE
radius dta 0
sourcex dta 0
sourcey dta 0
 .endif
; Four signed coordinates approximate a circular blast in 2:1 pixels.
 .ifdef XE_MODE
radii dta 0,0,0,0,0,0,0,0
 .endif
expandedx dta 0,1,2,3,4,3,2,1,0,5,6,7,0,7,6,5
expandedy dta 0,7,6,5,0,5,6,7,0,1,2,3,4,3,2,1
expanding
 lda radius
 sta radii+4
 lsr
 sta tmp
 lsr
 clc
 adc tmp
 sta radii+2
 lsr
 sta radii+1
 lsr
 clc
 adc radii+2
 sta radii+3
 ldx #3
negative
 lda #0
 sec
 sbc radii,x
 sta radii+4,x
 dex
 bne negative
 ldx #15
particle
 ldy expandedx,x
 lda radii,y
 cpx #12
 bne normalx
 lda #0
 sec
 sbc radius
normalx
 clc
 adc sourcex
 sta xx
 ldy expandedy,x
 lda radii,y
 cpx #0
 bne normaly
 lda #0
 sec
 sbc radius
normaly
 bmi negativey
 asl
 clc
 adc sourcey
 bcs clippedparticle
 bcc visibleparticle
negativey
 asl
 clc
 adc sourcey
 bcc clippedparticle
visibleparticle
 sta yy
 jsr flare
clippedparticle
 dex
 bpl particle
 rts

; Sector three. Ten escorts orbit an open central lane. Integer
; samples approximate an ellipse. Leaving two pairs of gaps gives
; the cannon time to reach the central core between passes.
ringmotion
 lda tick
 lsr
 lsr
 clc
 adc ringstart-1,x
 and #63
 tay
 lda pathx,y
 sta ex,x
 lda pathy,y
 sta ey,x
 lda tick
 clc
 adc enemyphase,x
 sta delay
 and #255
 bne ringmoved
 jsr enemyshot
ringmoved
 ; Suppress the common second shot in the contact handler.
 lda #1
 sta delay
 sec
 rts
ringstart dta 0,5,10,16,22,32,37,42,48,54
pathx
 dta 80,85,90,95,100,105,109,113,117,120,123,126,128,130,131,132
 dta 132,132,131,130,128,126,123,120,117,113,109,105,100,95,90,85
 dta 80,75,70,65,60,55,51,47,43,40,37,34,32,30,29,28
 dta 28,28,29,30,32,34,37,40,43,47,51,55,60,65,70,75
pathy
 dta 128,128,127,126,124,122,120,117,114,110,107,103,98,94,89,85
 dta 80,75,71,66,62,57,53,50,46,43,40,38,36,34,33,32
 dta 32,32,33,34,36,38,40,43,46,50,53,57,62,66,71,75
 dta 80,85,89,94,98,103,107,110,114,117,120,122,124,126,127,128

 .ifdef XE_MODE
; The loading display reads resident HUD RAM even during bank changes.
banner
 ldx #39
 lda #0
blankbanner
 sta hud,x
 dex
 bpl blankbanner
 ldx #7
bannersector
 lda room
 cmp sectors,x
 bcs pickedsector
 dex
 bpl bannersector
pickedsector
 txa
 clc
 adc #17
 sta hud+10
 txa
 asl
 asl
 asl
 asl
 tay
 ldx #0
bannername
 lda sectornames,y
 sta hud+14,x
 iny
 inx
 cpx #16
 bne bannername
 ldx #6
sectitle
 lda sectag,x
 sta hud+3,x
 dex
 bpl sectitle
 rts
sectag dta d'SECTOR '
sectornames
 dta d'OUTER FORTRESS  IRON FOUNDRY    THE HIVE        POWER CONDUITS  '
 dta d'CITY GATES      TRANSIT SHAFTS  SIGNAL TOWERS   REACTOR CORE    '
texture
 ldx entry+3
 dex
 lda themeaddr,x
 sta themeget+1
 lda themehi,x
 sta themeget+2
 ldx #143
themeget
 lda $ffff,x
 sta wallbytes,x
 dex
 cpx #255
 bne themeget
 rts
themeaddr
 :8 dta <(themebank+#*144)
themehi
 :8 dta >(themebank+#*144)
themebank ins 'gen/themes.bin'
 .endif

; Close-range sentries aim at a point eight ticks ahead in the
; current movement direction. Leave the actual player coordinates
; alone for movement, contacts, and every subsequent actor.
leadshot
 lda pad
 beq straightshot
 ldy pad
 lda orient,y
 tay
 lda dx,y
 asl
 asl
 asl
 clc
 adc px
 cmp #160
 bcs straightshot
 sta predictx
 lda dy,y
 asl
 asl
 asl
 clc
 adc py
 cmp #192
 bcs straightshot
 sta predicty
 ldy #23
leadfree
 lda age,y
 beq interceptfire
 dey
 cpy #15
 bne leadfree
 rts
straightshot
 jmp enemyshot
interceptfire
 lda #54
 sta age,y
 lda ex,x
 sta bx,y
 lda ey,x
 sta by,y
 lda predictx
 sec
 sbc ex,x
 jsr leadcomponent
 sta vx,y
 lda predicty
 sec
 sbc ey,x
 jsr leadcomponent
 asl
 sta vy,y
 rts
leadcomponent
 cmp #128
 bcs aimminus
 cmp #5
 bcc zerospeed
 cmp #16
 bcc slowlead
 lda #2
 rts
slowlead
 lda #1
 rts
aimminus
 cmp #252
 bcs zerospeed
 cmp #241
 bcs slowminus
 lda #254
 rts
slowminus
 lda #255
 rts
zerospeed
 lda #0
 rts
 .ifdef XE_MODE
predictx dta 0
predicty dta 0
 .endif

; Pulse a recessed floor lamp only when a clear room cell has an
; existing light. Use the same change list as two-line shots.
floorpulse
 lda tick
 and #8
 bne nopulse
 lda slots
 cmp #12
 bcs nopulse
 lda tick
 lsr
 lsr
 lsr
 lsr
 clc
 adc room
 and #15
 tax
 lda lampsx,x
 sta xx
 lsr
 lsr
 sta tmp
 lda lampsy,x
 tay
 asl
 sta yy
 lda rowlo,y
 clc
 adc tmp
 sta src
 lda rowhi,y
 adc #$a0
 sta src+1
 ldy #0
 .ifdef XE_MODE
 lda (src),y
 .else
 jsr readfloor
 .endif
 cmp #$c0
 bne nopulse
 lda #0
 sta sparkink
 dec xx
 jmp flare
nopulse rts
lampsx dta 12,52,92,32,72,112,132,52,32,72,112,132,92,32,12,72
lampsy dta 14,30,46,62,78,14,30,46,78,14,30,62,78,46,62,30
