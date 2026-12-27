place
 cpx slots
 bcc knownslot
 inc slots
knownslot
 lda info,y
 sta ex,x
 lda info+1,y
 sta ey,x
 lda info+3,y
 sta life,x
 .ifdef XE_MODE
 jsr escort
 .endif
 lda #0
 sta hit,x
 sta emerge,x
 lda info+4,y
 clc
 adc #9
 lsr
 lsr
 sta rx,x
 asl
 sec
 sbc #1
 sta xspan,x
 lda info+5,y
 clc
 adc #7
 lsr
 sta ry,x
 asl
 sec
 sbc #1
 sta yspan,x
 lda info+2,y
 sta kind,x
 sty waveptr
 tay
 lda aitype,y
 .ifdef XE_MODE
 ; The four small sentries in 7F patrol instead of stacking on the hero.
 cpy #54
 bne keeprole
 lda #1
keeprole
 .endif
 sta ai,x
 cmp #2
 bne placed
 stx bossidx
 lda life,x
 sta bossmax
placed
 ldy waveptr
 rts

dispatch
 ldx wavecount
 beq dispatchdone
checkwave
 dex
 lda waveleft,x
 beq following
 lda wavelo,x
 bne countdown
 lda wavehi,x
 beq release
 dec wavehi,x
countdown
 dec wavelo,x
 lda wavelo,x
 ora wavehi,x
 bne following
release
 stx oldx
 ldy waveidx,x
 ldx #0
vacancy
 .ifdef XE_MODE
 ; While the boss is active, queue the next escort when five
 ; (2N) or two (4O) are already flying. No wave is discarded.
 cpx #3
 bcc freeslot
 lda room
 cmp #51
 beq checklimit
 cpx #6
 bne freeslot
 cmp #22
 bne freeslot
checklimit
 lda warden
 bne fullwave
freeslot
 .endif
 lda life,x
 beq deploy
 inx
 cpx #32
 bne vacancy
fullwave
 ; Leave this event due if the actor pool is full.
 ldx oldx
 jmp following
deploy
 jsr place
 lda info+10,y
 sta entryvx,x
 lda info+11,y
 sta entryvy,x
 ora entryvx,x
 beq deployed
 lda #0
 sta fracx,x
 sta fracy,x
 lda #12
 sta emerge,x
deployed
 ldx oldx
 dec waveleft,x
 lda info+7,y
 sta wavelo,x
following
 cpx #0
 bne checkwave
dispatchdone
 rts


; Active high stick masks
orient dta 0,0,4,0,6,7,5,6,2,1,3,2,0,0,4,0
dx dta 0,1,1,1,0,255,255,255
dy dta 254,254,0,2,2,2,0,254
bitmask dta 1,2,4,8,16,32,64,128
; Test centre against the reachable cells of the current room.
valid
 ldy xx
 cpy #160
 jcs blocked
 lda xmask,y
 sta tmp
 lda xbyte,y
 ldy yy
 cpy #192
 jcs blocked
 clc
 adc ybyte,y
 tay
 lda walls,y
 and tmp
 rts
xmask
 :160 dta 1<<((#/4)&7)
xbyte
 :160 dta #/32
ybyte
 :192 dta [#/8]*5
blocked lda #0
 rts
controls
 .ifdef XE_MODE
 jsr bankplus
 jsr inventory
 .else
 lda $d01f
 and #4
 bne optionup
 lda gunkey
 bne gunset
 inc gunkey
 lda ammo
 beq gunset
 lda gun
 eor savedgun
 sta gun
 jmp gunset
optionup
 lda #0
 sta gunkey
 .endif
gunset
 lda inv
 beq safe
 dec inv
safe
 lda timer
 beq plain
 dec timer
 bne plain
 lda #0
 sta power
plain
 lda #0
 sta moving
 lda pad
 beq fire
 lda #8
 sta moving
 ldx pad
 ldy orient,x
 sty dir
 lda prev
 bne locked
 sty aim
locked
 lda px
 clc
 adc dx,y
 sta xx
 lda py
 sta yy
 jsr valid
 beq vertical
 lda xx
 sta px
vertical
 lda px
 sta xx
 ldy dir
 lda py
 clc
 adc dy,y
 sta yy
 jsr valid
 beq fire
 lda yy
 sta py
fire
 lda cool
 beq ready
 dec cool
 jmp bombcheck
ready
 lda prev
 beq bombcheck
 lda #5
 sta cool
 lda power
 cmp #3
 bne regular
 lda #2
 sta cool
regular
 lda gun
 cmp #2
 bne regularshot
 lda #1
 sta cool
regularshot
 lda aim
 jsr launch
 lda power
 cmp #1
 bne spend
 lda aim
 clc
 adc #1
 jsr launch
 lda aim
 sec
 sbc #1
 jsr launch
spend
 lda gun
 beq bombcheck
 dec ammo
 .ifdef XE_MODE
 jsr stash
 .endif
 bne bombcheck
 lda #0
 sta gun
bombcheck
 lda $d01f
 and #2
 beq bombing
 lda $d20f
 and #8
 beq bombing
 lda #0
 sta lastkey
 rts
bombing
 lda lastkey
 bne donebomb
 inc lastkey
 lda bombs
 beq donebomb
 dec bombs
detonate
 .ifdef XE_MODE
 lda #14
 sta shock
 .endif
 ldx #23
 lda #0
killshots
 sta age,x
 dex
 cpx #15
 bne killshots
 ldx slots
 beq blasted
blast
 dex
 lda life,x
 beq spared
 lda #6
 jsr damage
spared
 cpx #0
 bne blast
blasted
 lda #16
 sta sfx
donebomb rts
launch
 and #7
 tay
 ldx #15
findslot
 lda age,x
 beq freebullet
 dex
 bpl findslot
 rts
freebullet
 lda px
 sta bx,x
 lda py
 sta by,x
 lda dx,y
 asl
 asl
 sta vx,x
 lda dy,y
 asl
 asl
 sta vy,x
 ldy gun
 lda shotlife,y
 sta age,x
 lda shotpicid,y
 sta picture,x
 lda shotdamage,y
 ldy power
 cpy #2
 bne unpowered
 clc
 adc #2
unpowered
 sta payload,x
 lda #4
 sta flash
 rts
shotlife dta 42,42,6
shotpicid dta 0,8,12
shotdamage dta 1,4,2
savedgun dta 1
absval
 bpl positive
 eor #255
 clc
 adc #1
positive rts
bullets
 ; Only construct the active hit list when at least one shot is in flight.
 ldx #15
checkround
 lda age,x
 bne makebounds
 dex
 bpl checkround
 jmp shotsready
makebounds
 lda #255
 sta targethead
 ldx slots
 beq shotsready
boundloop
 dex
 lda life,x
 beq inactive
 lda targethead
 sta nexttarget,x
 stx targethead
 ; Unsigned range check implements abs(delta)<radius.
 lda ex,x
 sec
 sbc rx,x
 clc
 adc #1
 sta xmin,x
 lda ey,x
 sec
 sbc ry,x
 clc
 adc #1
 sta ymin,x
inactive
 cpx #0
 bne boundloop
 .ifdef XE_MODE
 lda warden
 beq shotsready
 jsr corebounds
 .endif
shotsready
 ldx #23
bulletloop
 lda age,x
 jeq skipbullet
 dec age,x
 clc
 lda bx,x
 adc vx,x
 sta bx,x
 sta xx
 clc
 lda by,x
 adc vy,x
 sta by,x
 sta yy
 jsr valid
 jeq expire
 cpx #16
 bcc friendly
 lda bx,x
 sec
 sbc px
 jsr absval
 cmp #5
 bcs skipbullet
 lda by,x
 sec
 sbc py
 jsr absval
 cmp #9
 bcs skipbullet
 jsr hurt
 jmp expire
friendly
 .ifdef XE_MODE
 lda picture,x
 cmp #12
 bne coldshot
 jsr deflect
coldshot
 .endif
 ldy targethead
 bmi skipbullet
target
 lda xx
 sec
 sbc xmin,y
 cmp xspan,y
 bcs missed
 lda yy
 sec
 sbc ymin,y
 cmp yspan,y
 bcs missed
 lda life,y
 beq missed
 stx ix
 .ifdef XE_MODE
 lda warden
 beq usualpower
 lda payload,x
 asl
 bne unscaled
usualpower
 .endif
 lda payload,x
 .ifdef XE_MODE
unscaled
 .endif
 pha
 tya
 tax
 pla
 jsr damage
 ldx ix
 jmp expire
missed
 lda nexttarget,y
 tay
 bpl target
 bmi skipbullet
expire
 lda #0
 sta age,x
skipbullet
 dex
 jpl bulletloop
 rts
damage
 sta tmp
 lda #3
 sta hit,x
 lda life,x
 sec
 sbc tmp
 beq killed
 bcc killed
 sta life,x
 rts
killed
 lda #0
 sta life,x
 cpx bossidx
 bne trimslots
 lda #255
 sta bossidx
 .ifdef XE_MODE
 lda warden
 beq trimslots
 jsr finishwarden
 .endif
trimslots
 ldy slots
trimlast
 dey
 lda life,y
 bne trimmed
 sty slots
 cpy #0
 bne trimlast
trimmed
 dec left
 inc score
 lda score
 cmp #100
 bcc adddone
 lda #0
 sta score
 inc hund
adddone
 lda ex,x
 sta fx
 lda ey,x
 sta fy
 lda #8
 sta ft
 sta sfx
 lda pick
 bne nodrop
 lda score
 and #3
 bne nodrop
 .ifdef XE_MODE
 jsr bankplus
 jsr rollitem
 .else
 lda score
 lsr
 lsr
 and #7
 tay
 lda drops,y
 .endif
 sta pick
 lda fx
 sta xx
 lda fy
 sta yy
 jsr valid
 bne accessible
 lda entry
 sta xx
 lda entry+1
 sta yy
accessible
 lda xx
 sta gx
 lda yy
 sta gy
nodrop
 lda left
 bne alive
 ldy room
 lda #1
 sta visited,y
 lda #32
 sta chime
 ldy #23
 lda #0
wipe
 sta age,y
 dey
 cpy #15
 bne wipe
alive rts
hurt
 lda inv
 bne unhurt
 .ifdef XE_MODE
 lda safety
 .else
 lda #40
 .endif
 sta inv
 lda #10
 sta sfx
 dec hp
 bne unhurt
 dec lives
 beq gameover
 jsr recharge
 lda entry
 sta px
 lda entry+1
 .ifdef XE_MODE
 ldy warden
 beq normalentry
 lda #78
 sta px
 lda wspawn
normalentry
 .endif
 sta py
 lda #90
 sta inv
 rts
gameover
 lda #2
 sta phase
unhurt rts

; Air units pursue directly. Heavy units strafe and fire towards the hero.
enemies
 .ifdef XE_MODE
 jsr bankplus
 .endif
 jsr dispatch
 ldx slots
 bne enemyloop
 rts
enemyloop
 dex
 .ifdef XE_MODE
 bne active
 lda warden
 beq active
 jmp wardenai
 .endif
active
 lda life,x
 jeq nextmob
 lda emerge,x
 beq normalai
 jsr leave_tunnel
 jmp nextmob
normalai
 .ifdef XE_MODE
 lda kind,x
 cmp #8
 jeq swarmmove
 jsr tactics
 jcs contact
 .endif
 lda tick
 clc
 adc enemyphase,x
 sta delay
 and #1
 jne contact
 lda ai,x
 beq chase
 lda delay
 and #3
 jne contact
 lda ex,x
 sta xx
 lda ey,x
 sta yy
 jsr valid
 beq approach
 lda delay
 and #64
 beq leftward
 ldy kind,x
 lda #158
 sec
 sbc halfx,y
 cmp ex,x
 bcc contact
 inc ex,x
 jmp contact
leftward
 ldy kind,x
 lda ex,x
 cmp halfx,y
 bcc contact
 beq contact
 dec ex,x
 jmp contact
approach
 lda ai,x
 cmp #2
 bcc chase
 lda ey,x
 cmp #40
 bcs contact
 inc ey,x
 jmp contact
chase
 ldy kind,x
 lda ex,x
 cmp px
 beq movey
 bcc right
 cmp halfx,y
 beq movey
 dec ex,x
 jmp movey
right lda #159
 sec
 sbc halfx,y
 cmp ex,x
 bcc movey
 beq movey
 inc ex,x
movey
 lda ey,x
 cmp py
 beq contact
 bcc down
 cmp halfy,y
 beq contact
 dec ey,x
 jmp contact
down lda #192
 sec
 sbc halfy,y
 cmp ey,x
 beq contact
 bcc contact
 inc ey,x
contact
 lda ex,x
 sec
 sbc px
 jsr absval
 cmp rx,x
 bcs attack
 lda ey,x
 sec
 sbc py
 jsr absval
 cmp ry,x
 bcs attack
 jsr hurt
attack
 lda ai,x
 beq nextmob
 cmp #2
 lda delay
 bcc slow
 and #15
 jmp shootnow
slow
 .ifdef XE_MODE
 and firerate
 .else
 and #63
 .endif
shootnow
 bne nextmob
 jsr enemyshot
nextmob
 cpx #0
 jne enemyloop
 rts
; Signed velocity, 32 substeps horizontally and 16 vertically.
; Clamp the centre to keep the whole blit inside the framebuffer.
leave_tunnel
 dec emerge,x
 ldy kind,x
 lda entryvx,x
 clc
 adc fracx,x
 sta tmp
 and #31
 sta fracx,x
 lda tmp
 cmp #128
 ror
 cmp #128
 ror
 cmp #128
 ror
 cmp #128
 ror
 cmp #128
 ror
 clc
 adc ex,x
 cmp halfx,y
 bcc launchy
 sta tmp
 lda #159
 sec
 sbc halfx,y
 cmp tmp
 bcc launchy
 lda tmp
 sta ex,x
launchy
 lda entryvy,x
 clc
 adc fracy,x
 sta tmp
 and #15
 sta fracy,x
 lda tmp
 cmp #128
 ror
 cmp #128
 ror
 cmp #128
 ror
 cmp #128
 ror
 clc
 adc ey,x
 cmp halfy,y
 bcc launchdone
 sta tmp
 lda #192
 sec
 sbc halfy,y
 cmp tmp
 bcc launchdone
 lda tmp
 sta ey,x
launchdone
 rts
enemyphase dta 0,37,74,111,148,185,222,3,40,77,114,151,188,225,6,43,80,117,154,191,228,9,46,83,120,157,194,231,12,49,86,123
enemyshot
 ldy #23
vacant
 lda age,y
 beq enemyfire
 dey
 cpy #15
 bne vacant
 rts
enemyfire
 lda #80
 sta age,y
 lda ex,x
 sta bx,y
 sec
 sbc px
 jsr absval
 sta tmp
 lda ey,x
 sta by,y
 sec
 sbc py
 jsr absval
 lsr
 sta tmp2
 lsr
 cmp tmp
 bcc hor
 lda #0
 beq storevx
hor
 lda px
 cmp ex,x
 lda #2
 bcs storevx
 lda #254
storevx
 sta vx,y
 lda tmp
 lsr
 cmp tmp2
 bcc vert
 lda #0
 beq storevy
vert
 lda py
 cmp ey,x
 lda #4
 bcs storevy
 lda #252
storevy
 sta vy,y
 rts
drops dta 1,5,2,7,6,3,8,4
collect
 lda pick
 beq nogift
 lda gx
 sec
 sbc px
 jsr absval
 cmp #8
 bcs nogift
 lda gy
 sec
 sbc py
 jsr absval
 cmp #14
 bcs nogift
 lda pick
 sta notice
 lda #55
 sta noticetime
 lda chime
 cmp #13
 bcs keepchime
 lda #12
 sta chime
keepchime
 .ifdef XE_MODE
 jsr bankplus
 jmp takeitem
 .else
 lda pick
 cmp #5
 bcc standard
 cmp #7
 beq extrabomb
 bcs shield
 sec
 sbc #4
 sta gun
 sta savedgun
 lda #60
 sta ammo
 jmp taken
extrabomb
 lda bombs
 cmp #9
 bcs taken
 inc bombs
 jmp taken
shield
 lda #250
 sta inv
 jmp taken
standard
 dec pick
 bne boost
 lda #10
 sta hp
 rts
boost
 lda pick
 sta power
 lda #255
 sta timer
 .endif
taken
 lda #0
 sta pick
nogift rts
escape
 ldx #0
checkgate
 lda info,x
 beq stay
 sec
 sbc px
 jsr absval
 cmp #8
 bcs othergate
 lda info+1,x
 sec
 sbc py
 jsr absval
 cmp #14
 bcs othergate
 lda info+2,x
 sta room
 sec
 rts
othergate
 inx
 inx
 inx
 cpx #9
 bne checkgate
stay clc
 rts
sound
 .ifdef XE_MODE
 jsr bankplus
 jsr soundtrack
 .endif
 jsr cues
 lda flash
 beq quiet
 dec flash
 asl
 asl
 asl
 adc #12
 sta $d200
 lda flash
 ora #$a0
quiet
 sta $d201
 lda sfx
 beq silence
 dec sfx
 asl
 asl
 eor #$ff
 sta $d202
 lda sfx
 and #15
 ora #$80
silence
 sta $d203
 rts
