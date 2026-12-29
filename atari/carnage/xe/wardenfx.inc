; The four double-line GTIA players draw independently of the ANTIC D
; buffers. Main RAM at $7800 is visible to ANTIC even in an XE bank.
; P0/P1 are the white centre and animated rim. P2/P3 project the sight
; and the surge. Only the small moving core changes in vertical blank.
wardenframe
 .ifdef XE_MODE
 lda #255
 sta $d301
 .endif
 lda #2
 sta $d01d
 lda wcore
 clc
 adc #40
 sta $d000
 ldy wtype
 lda wingpos,y
 clc
 adc wcore
 sta $d001
 ldx wrow
 ldy #12
 lda #0
clearorb
 sta pmring,x
 sta pmgem,x
 inx
 dey
 bne clearorb
 lda ey
 lsr
 clc
 adc #12
 sta wrow
 tax
 lda wstep
 and #8
 beq pulse
 lda #12
pulse
 ldy wtype
 cpy #3
 beq wingform
 cpy #6
 bcc paintnormal
 cpy #8
 bcs paintnormal
wingform
 clc
 adc #24
 cpy #7
 bne paintnormal
 clc
 adc #24
paintnormal
 tay
 lda #12
 sta tmp
paintorb
 lda rimart,y
 sta pmgem,x
 lda jewel,y
 sta pmring,x
 iny
 inx
 dec tmp
 bne paintorb
 ldy wphase
 .ifdef STATION
 ldx wtype
 lda stagetone,y
 bne stagefloor
 lda floortone-1,x
stagefloor
 sta floorcol
 .else
 lda arena,y
 ldx wtype
 eor tint,x
 sta $2c6
 .endif
 lda glow,y
 cpx #7
 bne normalglow
 lda #$5a
normalglow
 ldx hit
 beq corelit
 lda #$0e
corelit
 sta $2c1
 lda wlabel
 bne sight
 sta $d002
 sta $d003
 jmp corelabel
sight
 lda wlaser
 clc
 adc #44
 sta $d002
 jsr mirrorray
 lda wmirror
 clc
 adc #44
 ldx wlabel
 cpx #16
 beq surge
 ldy wtype
 cpy #8
 beq doublewarn
 lda #0
doublewarn
 sta $d003
 lda #$2c
 sta $2c3
 lda wstep
 and #4
 beq brighter
 lda #$28
 bne reticle
brighter
 lda #$2e
reticle
 sta $2c2
 jmp corelabel
surge
 sta $d003
 lda #$0e
 sta $2c2
 lda wstep
 and #2
 beq hot
 lda #$3a
 bne burning
hot
 lda #$4c
burning
 sta $2c3
corelabel
 ldy wlabel
 ldx #0
cueletter
 lda orders,y
 sta hud+72,x
 iny
 inx
 cpx #8
 bne cueletter
 rts
; A late tunnel wave can reuse slot zero before the wreck disappears.
shellx = $84d3
shelly = $84d4
shellkind = $84d5
finishwarden
 lda ex
 sta shellx
 lda ey
 sta shelly
 lda kind
 sta shellkind
 jsr clearwarden
 lda #48
 sta wcollapse
 .ifdef STATION
 lda #$3e
 sta $22f
 jsr roomcolours
 jsr bankplus
 jmp prepareroom
 .else
 lda #$22
 sta $22f
 ldy wtype
 lda tones-1,y
 sta $2c6
 rts
 .endif
tint dta 0,0,$10,$30,$f0,$20,$e0,$d0,0
arena dta $96,$86,$66,$46
glow dta $ba,$ca,$da,$ea
orders dta d'HIT CORE'*,d'MOVE!   '*,d'BEAM!   '*
rimart
 dta $18,$3c,$66,$c3,$81,$81,$81,$81,$c3,$66,$3c,$18
 dta $00,$18,$3c,$66,$42,$c3,$c3,$42,$66,$3c,$18,$00
 dta $81,$c3,$e7,$ff,$ff,$ff,$ff,$7e,$66,$42,$81,$81
 dta $00,$81,$42,$e7,$ff,$ff,$7e,$ff,$ff,$e7,$c3,$81
 dta $18,$3c,$7e,$ff,$ff,$7e,$3c,$66,$c3,$81,$81,$42
 dta $18,$3c,$7e,$ff,$ff,$7e,$3c,$66,$66,$42,$24,$18
jewel
 dta $00,$00,$00,$18,$18,$3c,$3c,$18,$18,$00,$00,$00
 dta $00,$00,$00,$00,$18,$3c,$3c,$18,$00,$00,$00,$00

 dta $18,$3c,$7e,$c3,$81,$99,$99,$81,$c3,$7e,$3c,$18
 dta $00,$18,$3c,$66,$c3,$99,$99,$c3,$66,$3c,$18,$00

 dta $18,$3c,$66,$c3,$99,$bd,$bd,$99,$c3,$66,$3c,$18
 dta $00,$18,$3c,$66,$c3,$bd,$bd,$c3,$66,$3c,$18,$00

; The dead shell is purely decorative. Keep surviving escorts active.
downtext dta d'CORE DESTROYED '
falldown
 dec wcollapse
 beq collapseover
 lda wcollapse
 and #7
 bne falldone
 lda #12
 sta sfx
falldone rts
collapseover
 lda #255
 sta laststatus
 lda left
 bne falldone
 lda #32
 sta chime
 rts

fragments
 lda #48
 sec
 sbc wcollapse
 lsr
 clc
 adc shelly
 sta wrecky
 lda wcollapse
 cmp #12
 bcc splinters
 ldy shellkind
 lda shellx
 sec
 sbc halfx,y
 sta xx
 lda wcollapse
 and #2
 beq wobble
 inc xx
 inc xx
wobble
 lda wrecky
 sec
 sbc halfy,y
 sta yy
 lda picid,y
 jsr actor
splinters
 ldx #3
nextburst
 lda wcollapse
 clc
 adc bursttime,x
 and #63
 sta burstclock
 lsr
 lsr
 lsr
 tay
 lda shellx
 clc
 adc burstx,y
 sta xx
 lda wrecky
 clc
 adc bursty,y
 sta yy
 lda burstclock
 and #7
 lsr
 eor #3
 clc
 adc #boom
 jsr actor
 dex
 bpl nextburst
 rts
wrecky dta 0
burstclock dta 0
bursttime dta 0,17,34,51
burstx dta 224,6,22,244,20,228,251,237
bursty dta 251,224,5,11,232,224,248,234

mirrorray
 lda wlaser
 ldy wtype
 cpy #8
 bne singlebeam
 lda #160
 sec
 sbc wlaser
singlebeam
 sta wmirror
 rts

; The small airborne bosses attack from alternating flanks. Their
; engine glow uses a wide hardware player behind the white target.
setupboss
 ldx entry+3
 stx wtype
 lda durability,x
 sta life
 sta bossmax
 lda ceiling,x
 sta ey
 lda #80
 sta ex
 lda #78
 sta px
 lda #0
 sta aim
 lda runway,x
 sta wleft
 lda #160
 sec
 sbc wleft
 sta wright
 lda #154
 cpx #8
 bne spawnok
 lda #132
spawnok
 sta py
 sta wspawn
 cpx #3
 beq swarmbody
 cpx #6
 bcc setupdone
 cpx #8
 bcs setupdone
swarmbody
 lda #3
 sta $d009
 lda #48
 sta ex
 lda #60
 sta wright
setupdone
 rts
durability dta 0,200,100,80,160,120,80,120,250
runway dta 0,64,76,30,65,74,36,24,61
wingpos dta 0,40,40,32,40,40,32,32,40

; The sector 2 elevators enter above the player. Keep escorts within
; cannon range and leave all wave timers and enemy counts intact.
escort
 lda room
 cmp #22
 bne crew
 lda info+2,y
 cmp #45
 bne escortdone
 txa
 and #3
 asl
 asl
 asl
 asl
 clc
 adc #26
 sta ey,x
 lda #5
 sta life,x
 rts
crew
 cpx #0
 beq escortdone
 lda bossidx
 bne escortdone
 lda life,x
 cmp #10
 bcc escortdone
 lda #10
 sta life,x
escortdone rts

; Change the patrol limits, so the drone flies across the arena
; instead of teleporting to the opposite side.
switchflank
 cpx #3
 beq flankstar
 cpx #6
 bcc flankdone
 cpx #8
 bcs flankdone
flankstar
 tya
 and #1
 beq leftflank
 lda #100
 sta wleft
 lda #160
 sec
 sbc runway,x
 sta wright
 rts
leftflank
 lda runway,x
 sta wleft
 lda #60
 sta wright
flankdone rts


; In 8L both mirrored cannons show the same dotted warning and
; thicken together on ignition. Only rebuild on an attack edge.
beamshape = $84d2
twinbeam
 lda wtype
 cmp #8
 bne shapeok
 lda wlabel
 beq shapeok
 cmp beamshape
 beq shapeok
 sta beamshape
 .ifdef XE_MODE
 lda #255
 sta $d301
 .endif
 ldy #18
raypair
 tya
 and #7
 tax
 lda beamshape
 cmp #16
 beq pairhot
 lda aimdots,x
 jmp plotpair
pairhot
 lda raybits,x
plotpair
 sta pmaim,y
 sta pmray,y
 iny
 cpy #102
 bne raypair
shapeok rts
