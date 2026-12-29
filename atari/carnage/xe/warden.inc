; XE boss encounters. Only the XE builds have bank-independent
; ANTIC access to the unused tail of the main sprite page for PM graphics.
warden = $84c0
wclock = $84c1
wperiod = $84c2
wphase = $84c3
wcore = $84c4
wlaser = $84c5
wstep = $84c6
wrow = $84c7
wcycle = $84c8
wlabel = $84c9
wdir = $84ca
wcollapse = $84cb
wtype = $84cc
wleft = $84cd
wright = $84ce
wspawn = $84cf
wpattern = $84d0
wmirror = $84d1
pmring = $7a00
pmgem = $7a80
pmaim = $7b00
pmray = $7b80

; Called before any menu or playfield is set up. The slot check also
; excludes revisits to rooms with an unlocked gate.
clearwarden
 lda #0
 sta warden
 sta wcollapse
 sta $d207
 sta $d01d
 sta $26f
 ldy #3
hidepm
 sta $d000,y
 sta $d008,y
 dey
 bpl hidepm
 rts
initwarden
 lda room
 cmp #36
 bne checkguardian
 lda left
 beq checkguardian
 lda #0
 sta bossidx
checkguardian
 lda bossidx
 jne nowarden
 .ifdef XE_MODE
 lda #$ff
 sta $d301
 .endif
 ldy #127
 lda #0
blankpm
 sta pmring,y
 sta pmgem,y
 sta pmaim,y
 sta pmray,y
 sta $7980,y
 dey
 bpl blankpm
 sta wstep
 sta wphase
 sta wclock
 sta wcycle
 sta wrow
 .ifdef STATION
 sta heroline
 .endif
 sta beamshape
 sta wlabel
 lda #1
 sta wdir
 sta warden
 sta $26f
 sta $d008
 sta $d009
 lda #$78
 sta $d407
 lda #$0e
 sta $2c0
 lda #$ac
 sta $2c1
 lda #$2e
 sta $2c2
 lda #$4c
 sta $2c3
 ; Frame starts 20 scanlines after the top of the PM image.
 ldy #18
rayrows
 tya
 and #7
 tax
 lda aimdots,x
 sta pmaim,y
 lda raybits,x
 sta pmray,y
 iny
 cpy #102
 bne rayrows
 jsr setupboss
 lda #17
 sta xspan
 lda #27
 sta yspan
 jsr aimcore
nowarden rts
aimdots dta $18,$18,0,0,$18,0,0,0
raybits dta $3c,$7e,$ff,$7e,$3c,$3c,$7e,$3c

; The face is armoured. Contact still uses the normal body radius.
; Only player projectiles use the smaller, lit shoulder target.
corebounds
 lda wcore
 sec
 sbc #8
 sta xmin
 lda ey
 clc
 adc #3
 sta ymin
 rts
aimcore
 ldx wtype
 ldy #0
 lda life
 cmp stage2,x
 bcs corepos
 iny
 cmp stage3,x
 bcs corepos
 iny
 cmp stage4,x
 bcs corepos
 iny
corepos
 cpy wphase
 beq sameside
 jsr switchflank
 ; Break the old node before exposing the next one.
 lda wcore
 sta fx
 lda ey
 clc
 adc #16
 sta fy
 lda #8
 sta ft
 lda #12
 sta sfx
sameside
 sty wphase
 lda offsetcore,x
 sta tmp
 tya
 and #1
 bne nodeeast
 lda ex
 sec
 sbc tmp
 jmp nodepos
nodeeast
 lda ex
 clc
 adc tmp
nodepos
 sta wcore
 rts
periods dta 150,128,108,94
; A triangular strafe, a diving pass and a fan from the mouth, followed
; by a lock-on. A phase change never skips an already announced attack.
wardenai
 inc wstep
 ldx wtype
 ldy wphase
 tya
 cmp rushphase,x
 bcs fastpass
 lda wstep
 and #1
 bne dive
fastpass
 lda ex
 cmp wright
 bcc testleft
 lda #255
 sta wdir
testleft
 lda ex
 cmp wleft
 bcc gowestend
 bne glide
gowestend
 lda #1
 sta wdir
glide
 lda ex
 clc
 adc wdir
 sta ex
dive
 lda wclock
 bne underway
 inc wcycle
 lda periods,y
 clc
 adc cadence,x
 clc
 adc attackrate
 sta tmp
 lda plunge,x
 asl
 cmp tmp
 bcs longenough
 lda tmp
longenough
 sta wperiod
 sta wclock
 jsr volley
underway
 lda wperiod
 sec
 sbc wclock
 ldx wtype
 cmp plunge,x
 bcs rise
 inc ey
 bne updatecore
rise
 bne returning
 ldy wphase
 beq returning
 jsr volley
returning
 lda ey
 ldx wtype
 cmp ceiling,x
 bcc updatecore
 beq updatecore
 dec ey
updatecore
 jsr aimcore
 lda #0
 sta $d207
 sta wlabel
 lda wclock
 cmp #55
 bcs wcool
 cmp #41
 bcc fixedray
 lda px
 sta wlaser
fixedray
 lda wclock
 cmp #15
 bcc firebeam
 ; Rising pitch during acquisition, then a stationary warning line.
 asl
 clc
 adc #12
 sta $d206
 lda #$a4
 sta $d207
 lda #8
 sta wlabel
 bne wcool
firebeam
 lda #16
 sta wlabel
 lda #28
 sta $d206
 lda #$87
 sta $d207
 lda wphase
 cmp #2
 bcc rayhit
 lda wclock
 and #1
 bne rayhit
 lda wcycle
 and #1
 beq sweepwest
 inc wlaser
 bne rayhit
sweepwest
 dec wlaser
rayhit
 jsr mirrorray
 lda px
 sec
 sbc wmirror
 jsr absval
 cmp #6
 bcc struck
 lda px
 sec
 sbc wlaser
 jsr absval
 cmp #6
 bcs wcool
struck
 jsr hurt
wcool
 jsr twinbeam
 dec wclock
 lda ex
 sec
 sbc px
 jsr absval
 cmp rx
 bcs wdone
 lda ey
 sec
 sbc py
 jsr absval
 cmp ry
 bcs wdone
 jsr hurt
wdone rts

; Fan shots share the eight standard hostile slots. Later passes add
; fast paired streams from the two claws, staggered between volleys.
volley
 ldx wtype
 lda patterns,x
 sta wpattern
 lda wcycle
 and #1
 bne firstfan
 lda wpattern
 eor alternate,x
 sta wpattern
firstfan
 ldx #4
 lda wphase
 beq fanloop
 ldx #6
fanloop
 ldy #23
seekorb
 lda age,y
 beq releaseorb
 dey
 cpy #15
 bne seekorb
 rts
releaseorb
 txa
 pha
 clc
 adc wpattern
 tax
 lda #65
 sta age,y
 lda ex
 clc
 adc muzzle,x
 sta bx,y
 lda ey
 clc
 adc #30
 sta by,y
 lda fanspeed,x
 sta vx,y
 lda fanfall,x
 sta vy,y
 pla
 tax
 dex
 bpl fanloop
 rts
 ; Straight fan, descending curtain, converging crossfire, wide wings.
muzzle dta 0,0,0,0,0,226,30
 dta 216,236,0,20,40,246,10
 dta 224,240,0,16,32,232,24
 dta 240,248,0,8,16,228,28
fanspeed dta 254,255,0,1,2,0,0
 dta 0,0,0,0,0,0,0
 dta 2,1,0,255,254,1,255
 dta 255,0,0,0,1,2,254
fanfall dta 3,3,3,3,3,5,5
 dta 4,3,5,3,4,5,5
 dta 3,3,4,3,3,4,4
 dta 3,4,5,4,3,3,3

; Sector index, 1..8. Sector 3 links the swarm to its lead star.
stage2 dta 0,141,71,61,121,91,61,91,191
stage3 dta 0,81,41,41,81,61,41,61,127
stage4 dta 0,41,21,21,41,31,21,31,63
offsetcore dta 0,30,16,0,28,17,0,0,36
rushphase dta 0,2,4,2,2,3,1,0,2
cadence dta 0,0,12,8,0,240,244,238,240
plunge dta 0,36,15,32,44,38,26,36,22
ceiling dta 0,47,79,28,50,56,24,28,56
patterns dta 0,0,7,21,21,14,0,14,7
alternate dta 0,0,0,18,21,0,21,9,9
