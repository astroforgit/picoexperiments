; Maszynka do miesa for a stock XL/XE. AtariMax 8 Mbit.
 icl 'state.inc'
back = $b8
dirty = $b9
used = $bb
wide = $c0
high = $c1
savedx = $c2
picnum = $c3
column = $c4
roomrom = $c6
targethead = $c7
nexttarget = $8400
xmin = $8420
xspan = $8440
ymin = $8460
yspan = $8480
laststatus = $84a0
beam = $c8
beamcount = $ca
q0 = $8100
q1 = $8200
hud = $8300

 org $1000
 .ifdef XE_MODE
desc ins '../xe/gen/desc.bin'
 icl '../xe/gen/data.inc'
 icl '../xe/gen/xe.inc'
 icl '../xe/compiler.inc'
 .else
 .ifdef STATION
desc ins '../station/gen/desc.bin'
 icl '../station/gen/data.inc'
 .else
desc ins 'gen/desc.bin'
 icl 'gen/data.inc'
 .endif
 icl '../xe/warden.inc'
 .endif
 .if *>$2000
 .error "table overflow"
 .endif
 org $2000
; Entry point called by the compiled sprite routines.
add240
 clc
 lda dst
 adc #240
 sta dst
 bcc skip240
 inc dst+1
skip240 rts
main
 cld
 lda #0
 sta $22f
 sta $d400
 sta $d01d
 sta $26f
 sta $2c8
 sta $d208
 sta $d201
 sta $d203
 sta $d205
 sta chime
 sta tick
 sta prev
 sta lastkey
 sta sector
 jsr bankplus
 jsr defaults
 lda #0
 sta sfx
 sta flash
 sta dirty
 lda #3
 sta $d20f
 lda #$2a
 sta $2c4
 lda #$0e
 sta $2c5
 lda #$96
 sta $2c6
 lda #$e0
 sta $2f4
 lda #<display
 sta $230
 lda #>display
 sta $231
title
 lda #1
 sta phase
menuinit
 lda #$96
 sta $2c6
 .ifdef STATION
 jsr menucolours
 .endif
 lda #0
 sta $d201
 sta $d203
 sta $d205
 sta chime
 sta sfx
 sta flash
 lda phase
 clc
 adc #121
 sta roomrom
 jsr fillboth
 jsr bankplus
 jsr showoptions
 jsr show
menuloop
 jsr waitframe
 jsr bankplus
 jmp choices
guide
 lda #121
 sta roomrom
 jsr fillboth
 jsr show
guideloop
 jsr waitframe
 lda $d01f
 and #2
 beq guideloop
 jmp menuinit
newgame
 jsr bankplus
 jsr newrun
 lda #0
 sta phase
 sta score
 sta hund
 sta power
 sta timer
 sta gun
 sta ammo
 sta gunkey
 sta paused
 sta pausekey
 ldx #93
clearvisits
 sta visited,x
 dex
 bpl clearvisits
 lda #3
 sta lives
 ldx sector
 lda sectors,x
 sta room
 jsr checkpoint
 jsr recharge
 jmp loadroom
recharge
 lda #10
 sta hp
 lda #3
 sta bombs
 rts

loadroom
 lda room
 clc
 adc #1
 sta roomrom
 jsr fillboth
 .ifndef XE_MODE
 ldx #127
loadmeta
 lda $be00,x
 sta walls,x
 lda $be80,x
 sta info,x
 dex
 bpl loadmeta
 .endif
 lda #0
 sta $d201
 sta $d203
 sta $d205
 sta chime
 sta ft
 sta pick
 sta cool
 sta flash
 sta moving
 sta sfx
 ldx #23
clearshot
 sta age,x
 dex
 bpl clearshot
 lda #60
 sta inv
 .ifdef STATION
 jsr roomcolours
 .else
 ldx entry+3
 lda tones-1,x
 sta $2c6
 .endif
 lda #255
 sta laststatus
 jsr startfoes
 jsr initwarden
 jsr bankplus
 .ifdef STATION
 lda warden
 bne herochecked
 jsr prepareroom
herochecked
 .endif
 jsr roomplus
 jsr draw
 jsr status
 .ifdef STATION
 jsr bankplus
 jsr preparepanel
 .endif
 jsr show
 lda $14
 sta lastframe
 jmp input
tones dta $96,$86,$a6,$66,$96,$76,$b6,$94
lastframe dta 0
budget dta 0
startfoes
 icl 'encounter.inc'
loop
 jsr waitframe
 jsr swap
input
 ; Run two logic steps after a missed refresh. Bound catch-up to keep input responsive.
 lda $14
 tax
 sec
 sbc lastframe
 stx lastframe
 cmp #2
 bcc within
 lda #2
within
 cmp #0
 bne setsteps
 lda #1
setsteps
 sta budget
 lda $d01f
 and #1
 bne upkey
 lda pausekey
 bne checkpause
 inc pausekey
 lda paused
 eor #1
 sta paused
 bne pauseon
 lda #255
 sta laststatus
 jmp checkpause
pauseon
 lda #0
 sta $d207
 sta $d201
 sta $d203
 sta $d205
 sta chime
 ldx #39
msgloop
 lda pausemsg,x
 sta hud,x
 dex
 bpl msgloop
 jsr bankplus
 jsr pausecode
 .ifdef STATION
 jsr panelpause
 .endif
 jmp stalled
upkey
 lda #0
 sta pausekey
checkpause
 lda paused
 beq play
stalled
 jsr waitframe
 jmp input
pausemsg dta d' PAUSED   START RESUME     CODE 0000    '
play
 inc tick
 jsr sound
 lda $d300
 eor #255
 and #15
 sta pad
 lda $d010
 eor #1
 and #1
 sta prev
 jsr controls
 jsr gadgets
 jsr bullets
 jsr enemies
 jsr collect
 lda phase
 jne menuinit
 lda wcollapse
 beq normalexit
 jsr falldown
 jmp repaint
normalexit
 lda left
 bne repaint
 jsr escape
 bcc repaint
 lda room
 cmp #94
 bcs won
 ldx #7
testsector
 cmp sectors,x
 beq nextsec
 dex
 bpl testsector
 jmp loadroom
nextsec
 stx sector
 jsr recharge
 jmp loadroom
won
 lda #3
 sta phase
 jmp menuinit
repaint
 dec budget
 jne play
 jsr draw
 jsr status
 jmp loop
waitframe
 lda #0
 sta $4d
 lda $14
sync
 cmp $14
 beq sync
 rts

; Display pages at $4100 and $6100. ANTIC fetch restarts on line 96.
fillboth
 lda #$40
 sta $d40e
 lda #0
 sta $22f
 sta $d400
 sta q0+255
 sta q1+255
 sta beam
 sta $85ff
 sta $86ff
 .ifdef XE_MODE
 jsr preparexe
 .else
 jsr clearwarden
 ldx roomrom
 sta $d500,x
 lda #$a0
 sta fetch+2
 lda #$41
 sta put0+2
 sta back
 lda #$61
 sta put1+2
 ldx #30
 ldy #0
fetch lda $a000,y
put0 sta $4100,y
put1 sta $6100,y
 iny
 bne fetch
 inc fetch+2
 inc put0+2
 inc put1+2
 dex
 bne fetch
 .endif
 lda #>q0
 sta dirty+1
 lda #$85
 sta beam+1
 lda phase
 beq field
 lda #<display
 ldx #>display
 bne setdl
field
 .ifdef STATION
 lda #<stationdli
 sta $200
 lda #>stationdli
 .else
 lda #<accent
 sta $200
 lda #>accent
 .endif
 sta $201
 lda #$c0
 sta $d40e
 lda #<gamedl
 ldx #>gamedl
setdl
 sta $230
 stx $231
 rts
show
 jsr waitframe
 jsr swap
 lda warden
 beq stdvideo
 lda #$2e
 bne setvideo
stdvideo
 .ifdef STATION
 lda phase
 bne menuvideo
 lda #$3e
 bne setvideo
menuvideo
 .endif
 lda #$22
setvideo
 sta $22f
 rts
swap
 lda back
 sta screen1+2
 sta playscreen+2
 clc
 adc #15
 sta screen2+2
 lda back
 eor #$20
 sta back
 lda beam+1
 eor #3
 sta beam+1
 lda dirty+1
 eor #3
 sta dirty+1
 lda warden
 beq swapped
 .ifdef STATION
 jsr wardenframe
 .else
 jmp wardenframe
 .endif
swapped
 .ifdef STATION
 jmp herostep
 .else
 rts
 .endif

; Dirty spans are separate for the two frames. Restore from banked ROM.
restore
 .ifndef XE_MODE
 ldx roomrom
 sta $d500,x
 .endif
 ; Shots occupy one byte on two scanlines. Restore before other objects.
 ldy #255
 lda (beam),y
 beq emptybeam
 tay
erasebeam
 dey
 lda (beam),y
 sta dst+1
 sec
 sbc back
 clc
 adc #$a0
 sta src+1
 dey
 lda (beam),y
 sta dst
 sta src
 sty beamcount
 ldy #0
 lda (src),y
 sta (dst),y
 ldy #40
 lda (src),y
 sta (dst),y
 ldy beamcount
 bne erasebeam
emptybeam
 lda #0
 sta beamcount
 ldy #255
 sta (beam),y
 ldy #255
 lda (dirty),y
 sta used
 jeq restored
restoreone
 ldy used
 dey
 lda (dirty),y
 sta high
 dey
 lda (dirty),y
 sta wide
 dey
 lda (dirty),y
 sta dst+1
 sec
 sbc back
 clc
 adc #$a0
 sta src+1
 dey
 lda (dirty),y
 sta dst
 sta src
 sty used
 ; The common 7-row sprites never need to advance their pointers.
 lda high
 cmp #7
 bne longspan
 lda wide
 cmp #2
 beq shorttwo
 cmp #3
 bne usual
 jsr erase3
 jmp spanshort
shorttwo
 jsr erase2
spanshort
 ldy used
 bne restoreone
 jmp restored
longspan
 ; Opaque boss art has a black border as wide as its maximum
 ; displacement between draws on this page. Only skip during DRAW.
 lda skipbody
 beq eraseusual
 lda high
 cmp #39
 bcc eraseusual
 lda wide
 cmp #11
 jcs spanend
eraseusual
 ; Seven narrow rows fit in one indexed window. Short enemies dominate the game.
 lda high
 cmp #7
 bcc usual
 lda wide
 cmp #2
 beq seven2
 cmp #3
 beq seven3
 jmp usual
seven2 jsr erase2
 jmp advanced
seven3 jsr erase3
advanced
 sec
 lda high
 sbc #7
 sta high
 jeq spanend
 clc
 lda dst
 adc #24
 sta dst
 sta src
 inc dst+1
 inc src+1
 bcc usual
 inc dst+1
 inc src+1
usual
 ldy wide
 lda copies-1,y
 sta copyspan+1
rrow
 ldy wide
 dey
copyspan jmp copybytes
 .align $100
copybytes
 .rept 28
 lda (src),y
 sta (dst),y
 dey
 .endr
copyend
 clc
 lda dst
 adc #40
 sta dst
 sta src
 bcc rn
 inc dst+1
 inc src+1
rn dec high
 jne rrow
spanend
 lda used
 jne restoreone
 jmp restored
copies
 :28 dta <(copyend-(#+1)*5)
restored
 ldy #255
 lda #0
 sta (dirty),y
 rts
actor
 stx savedx
 sta picnum
 tay
 lda heights,y
 sta high
 lda xx
 and #3
 sta tmp
 lda picnum
 asl
 asl
 ora tmp
 tay
 bcs extraframe
 lda desc,y
 sta wide
 lda desc+$100,y
 .ifdef XE_MODE
 sta $d301
 .else
 tax
 sta $d500,x
 .endif
 lda desc+$200,y
 sta callpic+1
 lda desc+$300,y
 jmp pointerset
extraframe
 lda desc+$400,y
 sta wide
 lda desc+$400+extra_stride,y
 .ifdef XE_MODE
 sta $d301
 .else
 tax
 sta $d500,x
 .endif
 lda desc+$400+2*extra_stride,y
 sta callpic+1
 lda desc+$400+3*extra_stride,y
pointerset
 sta callpic+2
 lda xx
 lsr
 lsr
 sta column
 clc
 adc wide
 cmp #41
 bcs clipped
 lda yy
 lsr
 sta yy
 clc
 adc high
 bcs clipped
 cmp #97
 bcs clipped
 ldy yy
 clc
 lda rowlo,y
 adc column
 sta dst
 lda rowhi,y
 adc back
 sta dst+1
 ldy used
 lda dst
 sta (dirty),y
 iny
 lda dst+1
 sta (dirty),y
 iny
 lda wide
 sta (dirty),y
 iny
 lda high
 sta (dirty),y
 iny
 sty used
callpic jsr $a000
clipped
 ldx savedx
 rts
erase2
 .rept 7
 ldy #(#*40)
 lda (src),y
 sta (dst),y
 iny
 lda (src),y
 sta (dst),y
 .endr
 rts
erase3
 .rept 7
 ldy #(#*40)
 lda (src),y
 sta (dst),y
 iny
 lda (src),y
 sta (dst),y
 iny
 lda (src),y
 sta (dst),y
 .endr
 rts
 icl 'actors.inc' 
 icl 'logic.inc'
rowlo
 :96 dta <(#*40)
rowhi
 :96 dta >(#*40)
 .align $100
display
 dta $70,$70
screen1 dta $4e,a($4100)
 :95 dta $0e
screen2 dta $4e,a($5000)
 :95 dta $0e
 dta $10,$42,a(hud),$41,a(display)
 .align $100
gamedl
 .ifdef STATION
 dta $70,$b0
playscreen dta $4d,a($4100)
 :94 dta $0d
 dta $8d
 ; Status panel, with another interrupt between its two strips.
 dta $10,$4e,a(panelram)
 :10 dta $0e
 dta $8e
 :14 dta $0e
 dta $41,a(gamedl)
 .else
 dta $70,$30
playscreen dta $4d,a($4100)
 :14 dta $0d
 dta $8d
 :62 dta $0d
 dta $8d
 :17 dta $0d
 dta $10,$42,a(hud),$02,$41,a(gamedl)
 .endif
 icl 'panel.inc'
 .ifdef XE_MODE
 icl '../xe/field.inc'
 .endif
 icl '../xe/wardenfx.inc'
 icl '../xe/plus.inc'
 .ifdef STATION
 icl '../station/hero.inc'
 .endif
 .ifdef XE_MODE
 .if *>$4000
 .error "code overflow"
 .endif
 .else
 .if *>$3f00
 .error "code overflow"
 .endif
 .endif

 .ifdef XE_MODE
 org $6900
 icl '../xe/modules.inc'
 .if *>$7fff
 .error "Feature bank overflow"
 .endif
 .endif
 .ifndef XE_MODE
; Feature code runs in place from its own cartridge bank.
 org $a000
 icl '../xe/modules.inc'
 .ifdef STATION
 icl '../station/herobank.inc'
 icl '../station/gen/hero.inc'
 icl '../station/panel.inc'
 icl '../station/gen/panel.inc'
 .endif
 .if *>$bf00
 .error "Feature bank overflow"
 .endif
; Same bootstrap and reset vectors at the end of every bank.
 org $bf00
boot
 cld
 lda #0
 sta $22f
 sta $d400
 sta $d57d
 ldx #0
tables
 .rept 16
 lda $a000+#*$100,x
 sta $1000+#*$100,x
 .endr
 inx
 bne tables
 sta $d57e
 lda #$a0
 sta src+1
 lda #$20
 sta dst+1
 lda #0
 sta src
 sta dst
 tay
 ldx #31
codecopy
 lda (src),y
 sta (dst),y
 iny
 bne codecopy
 inc src+1
 inc dst+1
 dex
 bne codecopy
 jmp main
initcart rts
 org $bffa
 dta a(boot),0,4,a(initcart)

 .endif
