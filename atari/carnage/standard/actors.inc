draw
 lda warden
 sta skipbody
 jsr restore
 lda #0
 sta skipbody
 lda left
 bne monsters
 lda wcollapse
 beq showgates
 jsr fragments
 jmp afterfoes
showgates
 ldx #0
gate1
 lda info,x
 beq monsters
 sec
 sbc #4
 sta xx
 lda info+1,x
 sec
 sbc #8
 sta yy
 lda tick
 and #8
 beq gateplain
 lda #gateflash
 bne gatepic
gateplain lda #gate
gatepic jsr actor
 inx
 inx
 inx
 cpx #9
 bne gate1
monsters
 lda wcollapse
 beq liveactors
 jsr fragments
liveactors
 ldx #0
 cpx slots
 beq afterfoes
drawenemy
 lda life,x
 beq nextenemy
 lda hit,x
 beq nohit
 dec hit,x
 cpx bossidx
 beq nohit
 lda tick
 and #1
 bne nextenemy
nohit
 ldy kind,x
 lda ex,x
 sec
 sbc halfx,y
 sta xx
 lda ey,x
 sec
 sbc halfy,y
 sta yy
 lda tick
 lsr
 lsr
 lsr
 and animated,y
 clc
 adc picid,y
monsterpic
 jsr actor
nextenemy
 inx
 cpx slots
 bne drawenemy
afterfoes
 lda pick
 beq playerpic
 cmp #9
 bcc usualicon
 jsr bankplus
 jsr specialicon
 jmp playerpic
usualicon
 lda gx
 sec
 sbc #5
 sta xx
 lda gy
 sec
 sbc #10
 bcs clampgift
 lda #0
clampgift
 cmp #171
 bcc insidegift
 lda #170
insidegift
 sta yy
 lda tick
 and #16
 beq plainitem
 lda pick
 clc
 adc #glints-1
 bne itempic
plainitem
 lda pick
 clc
 adc #gifts-1
itempic
 jsr actor
playerpic
 lda inv
 beq visible
 and #7
 beq shots
visible
 lda px
 sec
 sbc #4
 sta xx
 lda py
 sec
 sbc #8
 sta yy
 lda tick
 and moving
 ora aim
 jsr actor
shots
 ldx #23
shotpic
 lda age,x
 beq nextpic
 lda by,x
 lsr
 tay
 lda bx,x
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
 lda bx,x
 and #3
 cpx #16
 bcs hostile
 ora picture,x
 jmp shade
hostile ora #4
shade
 tay
 lda beamtail,y
 sta tmp
 lda beamink,y
 ldy #0
 ora (dst),y
 sta (dst),y
 lda tmp
 ldy #40
 ora (dst),y
 sta (dst),y
nextpic
 dex
 bpl shotpic
 jsr bankplus
 jsr sparks
 ldy #255
 lda beamcount
 sta (beam),y
 ldx #blasts
drawblast
 lda blasttime,x
 beq noblast
 dec blasttime,x
 lda blastx,x
 sec
 sbc #5
 sta xx
 lda blasty,x
 sec
 sbc #10
 sta yy
 lda blasttime,x
 lsr
 eor #3
 clc
 adc #boom
 jsr actor
noblast
 dex
 bpl drawblast
drawn
 ldy #255
 lda used
 sta (dirty),y
 rts

; Two-row projectiles, indexed by class then horizontal alignment.
; White cannon, amber hostile round, blue plasma, orange flame.
beamink  dta $80,$20,$08,$02, $50,$14,$05,$05, $e0,$38,$0e,$0b, $64,$19,$19,$16
beamtail dta $80,$20,$08,$02, $60,$18,$06,$06, $b0,$2c,$0b,$0e, $54,$15,$15,$15
