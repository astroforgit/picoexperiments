; Common stock ANTIC front end, controls and race management.
outptr = $a0
inptr = $a2
workptr = $a4
        org $1000
; Four XEX segments temporarily occupy the road buffers. Park the art in
; the stock XL RAM underneath the OS. Interrupts stay off only during copies.
bankcopy
        php
        sei
        lda #0
        sta $d40e
        sta inptr
        sta outptr
        lda $d301
        pha
        and #$fe
        sta $d301
        ldy #0
bcpage  lda (inptr),y
        sta (outptr),y
        iny
        bne bcpage
        inc inptr+1
        inc outptr+1
        dex
        bne bcpage
        pla
        sta $d301
        lda #$40
        sta $d40e
        plp
        rts
park1   lda #$c0
        bne park
park2   lda #$d8
        bne park
park3   lda #$e8
park    ldx #16
        bne send
parkskin lda #$f8
        ldx #8
send    sta outptr+1
        lda #>screen
        sta inptr+1
        jmp bankcopy
        org screen
        ins 'build/cards',0,4096
        ini park1
        org screen
        ins 'build/cards',4096,4096
        ini park2
        org screen
        ins 'build/cards',8192,4096
        ini park3
        .if stock
        org screen
        ins 'build/skins'
        ini parkskin
        .endif
        org $1080
garage  lda #1
        sta level
        jsr newrig
home    lda #0
        beq enter
town    lda #1
enter   sta page
        lda #0
        sta choice
        sta notice
        lda #$ff
        sta card
        lda #$ff
        sta lastpad
        jsr front
refresh jsr draw
readpad jsr vwait
        lda PORTA
        and #15
        ldx TRIG0
        bne idle
        lda #0
idle    ldx lastpad
        cpx #$ff
        bne compare
        cmp #15
        bne readpad
compare cmp lastpad
        beq readpad
        sta lastpad
        cmp #15
        beq readpad
        sta input
        lda #0
        sta notice
        lda initials
        jne naming
        lda page
        cmp #7
        jeq rocking
        lda input
        beq confirm
        and #1
        beq up
        lda input
        and #2
        beq down
        lda page
        jeq configure
        cmp #2
        beq trading
        cmp #3
        bne readpad
trading jmp trade
up      ldx page
        lda choice
        bne up1
        lda counts,x
up1     sec
        sbc #1
        sta choice
        jmp refresh
down    ldx page
        inc choice
        lda choice
        cmp counts,x
        jcc refresh
        lda #0
        sta choice
        jmp refresh
confirm ldx page
        lda actionlo,x
        sta go+1
        lda actionhi,x
        sta go+2
go      jmp $ffff
actionlo dta <configure,<downtown,<trade,<trade,<repair,<home,<again,<rocking,<pitback
actionhi dta >configure,>downtown,>trade,>trade,>repair,>home,>again,>rocking,>pitback
configure ldx choice
        cpx #3
        bcc setting
        cpx #4
        bne tocity
        lda #5
        jmp enter
tocity  lda level
        jeq launch
        jmp town
setting lda input
        jeq down
        cmp #11
        beq decval
        lda #1
        bne addval
decval  lda #3
addval  clc
        adc settings,x
        and #3
        sta settings,x
        lda settings
        sta course
        cpx #2
        bne donecfg
        jsr newrig
donecfg lda input
        jeq down
        jmp refresh
downtown lda choice
        cmp #2
        beq launch
        bcc shop
        jsr newrig
        jmp home
shop    clc
        adc #2
        jmp enter
again   lda choice
        bne newgame
        ldx #17
copyback lda original,x
        sta items,x
        dex
        bpl copyback
        jmp launch
newgame jsr newrig
        jmp home
newrig  lda #0
        ldx #17
cleanrig sta items,x
        dex
        bpl cleanrig
        sta cargo
        sta mass
        inc items+3
        ldx truck
        lda limit,x
        sta capacity
        lda budget,x
        sta cash
        cpx #1
        bne rigok
        inc items+2
rigok   rts
launch  ldx #17
backup  lda items,x
        sta original,x
        dex
        bpl backup
        jsr leave
        jmp reset
trade   ldx page
        lda choice
        clc
        adc #1
        cmp counts,x
        jeq town
        lda choice
        cpx #2
        beq custom
        clc
        adc #6
        bne chosen
custom  cmp #3
        bcs tires
        cmp #2
        bne chosen
        ldx truck
        cpx #1
        bne chosen
        lda #16
        jmp report
tires   tax
        lda input
        cmp #11
        bne fit
        ldx #3
fit     stx part
        ldy #3
old     lda items,y
        bne exchange
        iny
        bne old
exchange lda cash
        clc
        adc prices,y
        sec
        sbc prices,x
        bcc nomoney
        sta cash
        lda #0
        sta items,y
        inc items,x
        jmp refresh
chosen  tax
        lda input
        cmp #11
        beq refund
        lda items,x
        cmp maxima,x
        bcs owned
        lda cash
        sec
        sbc prices,x
        bcc nomoney
        pha
        lda capacity
        cmp cargo
        lda cargo
        clc
        adc volume,x
        cmp capacity
        beq fits
        bcs noroom
fits    sta cargo
        pla
        sta cash
        lda mass
        clc
        adc weight,x
        sta mass
        inc items,x
        cpx #2
        jne refresh
        lda capacity
        clc
        adc #24
        sta capacity
        jmp refresh
noroom  pla
        lda #2
        bne report
nomoney lda #1
        bne report
owned   lda #3
        bne report
refund  lda items,x
        beq empty
        cpx #2
        bne sell
        lda capacity
        sec
        sbc #24
        cmp cargo
        bcc unload
        sta capacity
sell    dec items,x
        lda cash
        clc
        adc prices,x
        sta cash
        lda cargo
        sec
        sbc volume,x
        sta cargo
        lda mass
        sec
        sbc weight,x
        sta mass
        jmp refresh
unload  lda #5
        bne report
empty   lda #4
report  sta notice
        jmp refresh

; Race entry, off-road wear, field repairs and timing.
setuptruck lda #0
        ldx #fields_end-fields-1
clearfields sta fields,x
        dex
        bpl clearfields
        lda #3
        sta lives
        ldx truck
        lda tank,x
        ldy items+1
        beq tankok
        clc
        adc #25
tankok  sta fullfuel
        sta fuel
        lda mass
        lsr
        lsr
        lsr
        sta burden
        lda tops,x
        sec
        sbc burden
        sta basev
        lda #22
        ldy items+5
        beq notat
        lda #34
notat   ldy items+4
        beq tireok
        ldy course
        cpy #2
        bcc tireok
        lda #42
tireok  sta dirtmax
        ldy level
        lda opponents,y
        sta strength
        lda #16
        sta checkpoint
        lda #1
        sta pitlock
        .if stock
        .ifndef xe
        txa
        asl
        clc
        adc #$f8
        sta inptr+1
        lda #$70
        sta outptr+1
        ldx #2
        jsr bankcopy
        .endif
        .else
        lda cabids,x
        sta cab
        jsr palette
        .endif
        jmp tune
tune    lda damage
        clc
        adc damage+1
        adc damage+5
        sta loss
        lda damage+2
        clc
        adc damage+3
        adc damage+4
        lsr
        clc
        adc loss
        sta loss
        lda basev
        sec
        sbc loss
        cmp #20
        bcs fast
        lda #20
fast    sta vmax
        cmp speed
        bcs tuned
        sta speed
tuned   rts
        .if stock
        icl 'handling.asm'
        .else
impact  lda level
        jeq nohit
        lda speed
        cmp #44
        bcc soft
        inc crashes
        lda crashes
        cmp #6
        bcc soft
        lda #2
        sta wreck
soft
        lda dist+1
        lsr
        lsr
        lsr
        clc
        adc course
        adc place
which   cmp #6
        bcc breakit
        sbc #6
        jmp which
breakit tax
wear    lda level
        beq nohit
        clc
        adc damage,x
        adc weakness
        ldy truck
        sec
        sbc armor,y
        cmp damage,x
        bcc minor
        beq minor
        jmp apply
minor   lda damage,x
        clc
        adc #1
apply   cmp #9
        bcc savewear
        lda #9
        sta critical
        inc wreck
savewear sta damage,x
        jsr tune
nohit   rts
        .endif
manager
        .if stock
        jsr requestpit
        bne pitdown
        .else
        lda PORTA
        and #2
        beq pitdown
        .endif
        lda #0
        sta pitlock
        beq runcheck
pitdown lda pitlock
        .if stock
        jeq optionalpit
        .else
        jeq fieldstop
        .endif
runcheck lda wreck
        cmp #2
        jcs totalled
        lda critical
        jne fieldstop
        lda level
        jeq nohit
        .if stock
        jsr routeindex
        .else
        lda dist+2
        lsr
        lda dist+1
        ror
        lsr
        lsr
        .endif
        cmp segment
        jeq nohit
        sta segment
        .if stock
        jsr consume
        .else
        ldx truck
        lda drain,x
        ldx mass
        cpx #30
        bcc light
        clc
        adc #1
light   ldx speed
        cpx #57
        bcc easyfuel
        clc
        adc #1
easyfuel sta loss
        lda fuel
        sec
        sbc loss
        bcs gotfuel
        lda #0
gotfuel sta fuel
        .endif
        lda segment
        cmp checkpoint
        beq freepit
        lda fuel
        .if stock
        jeq reserve
        .else
        jeq fieldstop
        .endif
        lda rough
        beq regular
        lda course
        cmp #2
        bcc regular
        lda items+4
        bne regular
        lda #5
        sta rocks
        lda #7
        jmp pitentry
regular
        .ifdef xe
        rts                     ; XE measures continuous off-road time
        .else
        .if stock
        lda rough
        jeq nohit
        .endif
        lda segment
        and #3
        jne nohit
        lda segment
        lsr
        lsr
        clc
        adc course
        and #7
        cmp #6
        bcc chosenpart
        lda #2
chosenpart tax
        jmp wear
        .endif
freepit lda checkpoint
        clc
        adc #16
        sta checkpoint
        .if stock
        jmp flyingfill
        .else
        lda #1
        bne parkpit
        .endif
fieldstop lda #0
parkpit sta free
        lda #0
        .if stock
        sta pitwindow
        .endif
        sta spent
        sta overtaken
        lda #4
pitentry sta page
        lda #0
        sta speed
        sta choice
        ldx page
        cpx #6
        beq keepnotice
        sta notice
keepnotice
        .if stock
        jsr pitfocus
        .endif
        lda #$ff
        sta card
        lda #$ff
        sta lastpad
        jsr front
        jmp refresh
; Entered by jsr manager. Resume returns to the driving loop.
rocking lda input
        jne readpad
        lda items
        beq rockingmanual
        lda #2
        bne pulled
rockingmanual dec rocks
        jne refresh
        ldx #1
        jsr wear
        lda #7
pulled  jsr delay
        lda #128
        sta truckx
        jmp resume
pitback lda #4
        jmp enter
repair  ldx choice
        cpx #6
        bcc component
        jeq refuel
        cpx #7
        jeq quick
        cpx #8
        beq map
        cpx #9
        jeq continue
        pla
        pla
        lda #19
        sta notice
        jmp finishmenu
map     lda items+14
        ora free
        bne view
        lda #10
        jmp report
view    lda #8
        jmp enter
component lda damage,x
        beq healthy
        lda free
        bne fix
        lda items+6,x
        bne usepart
        cpx #2
        bne missing
        lda items+17
        beq missing
        dec items+17
        bpl fix
usepart dec items+6,x
fix     lda #0
        sta damage,x
        ldx truck
        lda labor,x
        sec
        sbc items+15
        sbc items+16
        ldx items+13
        beq laborok
        sec
        sbc #3
laborok jsr delay
        jsr tune
        lda #6
        jmp report
healthy lda #14
        jmp report
missing lda #7
        jmp report
quick   ldx #5
        lda #0
search  cmp damage,x
        bcs nextfix
        lda damage,x
        stx part
nextfix dex
        bpl search
        cmp #0
        beq healthy
        ldx part
patch   lda #0
        sta damage,x
        lda weakness
        cmp #3
        bcs botch
        inc weakness
botch   lda #9
        jsr delay
        jsr tune
        lda #15
        jmp report
refuel  lda fuel
        cmp fullfuel
        beq already
        lda free
        bne fill
        lda items+12
        bne can
        lda fuel
        bne missing
        lda #15
        jsr delay
        lda #13
        sta notice
        lda fullfuel
        sta fuel
        jmp refresh
can     dec items+12
fill    lda fullfuel
        sta fuel
        .if stock
        jsr focusdamage
        .endif
        lda #2
        jsr delay
        lda #8
        jmp report
already lda #9
        jmp report
continue lda fuel
        beq dry
        ldx #5
checkd  lda damage,x
        cmp #9
        bcs blocked
        dex
        bpl checkd
        lda #0
        sta critical
        sta wreck
        sta crashes
resume  jsr leave
        lda #1
        sta pitlock
        rts
dry     lda #12
        jmp report
blocked lda #11
        jmp report
delay   pha
        clc
        adc spent
        sta spent
        pla
        pha
        clc
        adc secs
        cmp #60
        bcc same_min
        sbc #60
        inc mins
same_min sta secs
        pla
        clc
        adc debt
        sta debt
pay     lda debt
        cmp #6
        bcc paid
        sbc #6
        sta debt
        lda place
        cmp #17
        bcs pay
        inc place
        inc overtaken
        jmp pay
paid    rts
totalled dec lives
        beq gameover
        lda #0
        sta wreck
        sta critical
        sta weakness
        sta crashes
        ldx #5
newengine sta damage,x
        dex
        bpl newengine
        lda #12
        jsr delay
        jsr tune
        jmp fieldstop
gameover pla
        pla
        lda #22
        sta notice
        jmp finishmenu

ranking lda level
        asl
        asl
        clc
        adc course
        tax
        rts
results lda #0
        sta notice
        lda level
        beq finishmenu
        jsr ranking
        lda records,x
        beq best
        cmp mins
        bcc finishmenu
        bne best
        lda records+16,x
        cmp secs
        bcc finishmenu
best    lda mins
        sta records,x
        lda secs
        sta records+16,x
        lda #21
        sta notice
        lda #1
        sta initials
        lda #33
        sta tag
        sta tag+1
        sta tag+2
finishmenu lda #6
        jmp pitentry
vwait   lda $14
vloop   cmp $14
        beq vloop
        rts
front   jsr vwait
        lda #0
        sta $22f
        sta $d400
        sta AUDC1
        sta $d203
        .if stock
        sta $d205
        .ifdef xe
        sta $d207
        .endif
        lda #$40
        sta $d40e
        .else
        vset VB_VCTL
        .endif
        lda #$9c
        sta $2c4
        lda #$4e
        sta $2c5
        lda #$82
        sta $2c6
        lda #0
        sta $2c8
        lda #<menudl
        sta $230
        lda #>menudl
        sta $231
        rts
leave   jsr vwait
        lda #0
        sta $22f
        sta $d400
        sta $2c6
        lda #14
        sta $2c5
        .if stock
        lda #0
        sta stage
        lda #$40
        sta $d40e
        lda #<dli
        sta $200
        lda #>dli
        sta $201
        lda #<dl
        sta $230
        lda #>dl
        sta $231
        .endif
        rts

draw    ldx page
        .if stock
        cpx #4
        beq redraw
        .endif
        lda artid,x
        cmp #$ff
        bne uploadart
        lda page
        beq setupart
showmap lda course
        clc
        adc #4
        bne uploadart
setupart lda choice
        beq showmap
        cmp #2
        beq showtruck
        lda #0
        beq uploadart
showtruck lda truck
        clc
        adc #8
uploadart cmp card
        beq redraw
        sta card
        tax
        lda cards,x
        sta inptr+1
        lda #>(screen+$400)
        sta outptr+1
        ldx #4
        jsr bankcopy
redraw  lda #0
        tax
wipe    sta screen,x
        sta screen+256,x
        sta screen+512,x
        inx
        bne wipe
        ldx page
        lda #0
        ldy #1
        jsr say
        ldx page
        lda lists,x
        sta string
        lda #0
        sta idx
listrow lda idx
        clc
        adc #3
        ldy #2
        ldx string
        jsr say
        inc string
        inc idx
        ldx page
        lda idx
        cmp counts,x
        bcc listrow
        txa
        clc
        adc #s_tips
        tax
        lda #17
        ldy #1
        jsr say
        lda page
        cmp #4
        bcc buying
        jsr racing
        jmp highlight
buying  jsr shopping
highlight lda initials
        jne drawname
        lda choice
        clc
        adc #3
        ldy #0
        jsr locate
        ldy #39
invert  lda (outptr),y
        eor #128
        sta (outptr),y
        dey
        bpl invert
        lda notice
        beq enable
        clc
        adc #s_feedback
        tax
        lda #16
        ldy #1
        jsr say
enable
        .if stock
        jsr bannercolors
        .endif
        lda #$22
        sta $22f
        rts
; A=row, Y=column, X=text index
say     jsr locate
        lda wordslo,x
        sta inptr
        lda wordshi,x
        sta inptr+1
        ldy #0
typech  lda (inptr),y
        cmp #$ff
        beq endstr
        sta (outptr),y
        iny
        bne typech
endstr  rts
locate  stx temp
        tax
        tya
        clc
        adc line0,x
        sta outptr
        lda line1,x
        adc #0
        sta outptr+1
        ldx temp
        rts
; Three digits with leading zero suppression. A=value X=row Y=column.
num     pha
        txa
        jsr locate
        pla
        ldx #0
hundred cmp #100
        bcc tens1
        sbc #100
        inx
        bne hundred
tens1   ldy #0
        cpx #0
        beq blank
        pha
        txa
        ora #16
        sta (outptr),y
        pla
blank   ldx #16
tens2   cmp #10
        bcc print2
        sbc #10
        inx
        bne tens2
print2  ora #16
        ldy #2
        sta (outptr),y
        dey
        txa
        sta (outptr),y
        rts
shopping lda page
        beq settingspage
        ldx #s_info
        lda #1
        ldy #1
        jsr say
        lda cash
        ldx #1
        ldy #7
        jsr num
        lda cargo
        ldy #18
        ldx #1
        jsr num
        lda capacity
        ldy #22
        ldx #1
        jsr num
        lda mass
        ldy #32
        ldx #1
        jsr num
        lda page
        cmp #1
        jne catalog
        ldx #s_extra+14
        lda #9
        ldy #1
        jsr say
        ldx #s_info+10
        lda #12
        ldy #1
        jmp say
settingspage
        lda course
        clc
        adc #s_terrain
        tax
        lda #3
        ldy #21
        jsr say
        lda level
        clc
        adc #s_level
        tax
        lda #4
        ldy #21
        jsr say
        lda truck
        clc
        adc #s_model
        tax
        lda #5
        ldy #21
        jsr say
        lda level
        bne stats
        ldx #s_info+15
        lda #6
        ldy #2
        jsr say
stats   ldx #s_info+2
        lda #10
        ldy #1
        jsr say
        ldx truck
        lda tops,x
        ldx #10
        ldy #5
        jsr num
        lda #3
        sta lives
        ldx truck
        lda tank,x
        ldx #10
        ldy #14
        jsr num
        lda capacity
        ldx #10
        ldy #23
        jsr num
        ldx truck
        lda armor,x
        ldx #10
        ldy #34
        jsr num
        ldx #s_extra+4
        lda #13
        ldy #1
        jmp say
catalog ldx #s_info+3
        lda #2
        ldy #19
        jsr say
        lda #0
        ldx page
        cpx #2
        beq firstpart
        lda #6
firstpart sta part
        lda #3
        sta idx
nextpart ldx part
        lda prices,x
        ldx idx
        ldy #19
        jsr num
        ldx part
        lda volume,x
        ldx idx
        ldy #27
        jsr num
        ldx part
        lda items,x
        ldx idx
        ldy #34
        jsr num
        inc part
        inc idx
        ldx page
        lda idx
        sec
        sbc #2
        cmp counts,x
        bcc nextpart
        rts

racing  lda page
        cmp #5
        jeq hall
        ldx #s_info+1
        lda #1
        ldy #0
        jsr say
        lda fuel
        ldx #1
        ldy #5
        jsr num
        lda place
        ldx #1
        ldy #13
        jsr num
        lda mins
        ldx #1
        ldy #21
        jsr num
        lda secs
        ldx #1
        ldy #24
        jsr num
        .if stock
        jsr routepos
        .else
        lda dist+2
        lsr
        lda dist+1
        ror
        lsr
        .endif
        tax
        lda progress,x
        ldx state
        cpx #2
        bne roadpct
        lda #100
roadpct ldx #1
        ldy #34
        jsr num
        lda page
        cmp #4
        jne other
        lda lives
        ldx #14
        ldy #9
        jsr num
        ldx #s_extra+11
        lda #14
        ldy #1
        jsr say
        .if stock
        jsr servicehint
        .endif
        lda free
        beq field
        ldx #s_extra+6
        lda #0
        ldy #23
        jsr say
field   lda #2
        ldx #s_info+4
        ldy #19
        jsr say
        lda #0
        sta idx
components ldx idx
        lda damage,x
        pha
        txa
        clc
        adc #3
        tax
        pla
        ldy #20
        jsr num
        ldx idx
        lda items+6,x
        pha
        txa
        clc
        adc #3
        tax
        pla
        ldy #30
        jsr num
        inc idx
        lda idx
        cmp #6
        bcc components
        lda items+12
        ldx #9
        ldy #30
        jsr num
        lda #15
        ldy #1
        ldx #s_extra
        jsr say
        lda spent
        ldx #15
        ldy #6
        jsr num
        lda overtaken
        ldy #25
        ldx #15
        jmp num
other   cmp #7
        bne showcourse
        lda rocks
        ldx #6
        ldy #18
        jmp num
showcourse lda page
        cmp #8
        bne recap
        lda #0
        ldx #31
trackbar sta screen+405,x
        dex
        bpl trackbar
        ldx #31
ticks   lda #13
        sta screen+405,x
        dex
        bpl ticks
        lda #10
        sta screen+413
        sta screen+421
        sta screen+429
        lda segment
        lsr
        tax
        lda #158
        sta screen+405,x
recap   lda course
        clc
        adc #s_terrain
        tax
        lda #7
        ldy #3
        jmp say
hall    lda #0
        sta idx
        sta wins
        lda level
        asl
        asl
        sta levelbase
recordloop lda levelbase
        clc
        adc idx
        tax
        stx recordid
        lda records,x
        beq no_record
        inc wins
        pha
        lda idx
        clc
        adc #3
        tax
        pla
        ldy #22
        jsr num
        ldx recordid
        lda records+16,x
        pha
        lda idx
        clc
        adc #3
        tax
        pla
        ldy #25
        jsr num
        ldy #0
        lda #26
        sta (outptr),y
        lda idx
        clc
        adc #3
        ldy #31
        jsr locate
        ldx recordid
        ldy #0
        lda names1,x
        sta (outptr),y
        iny
        lda names2,x
        sta (outptr),y
        iny
        lda names3,x
        sta (outptr),y
        jmp recordnext
no_record lda idx
        clc
        adc #3
        ldx #s_info+7
        ldy #23
        jsr say
recordnext inc idx
        lda idx
        cmp #4
        jcc recordloop
        lda level
        clc
        adc #s_level
        tax
        lda #1
        ldy #1
        jsr say
        lda wins
        cmp #4
        bne notking
        lda #10
        ldy #1
        ldx #s_extra+12
        jmp say
notking rts

drawname lda #10
        ldy #2
        ldx #s_extra+13
        jsr say
        ldx #2
tagcp   lda tag,x
        sta screen+460,x
        dex
        bpl tagcp
        ldx initials
        lda screen+459,x
        ora #128
        sta screen+459,x
        jmp enable
naming  ldx initials
        dex
        lda input
        beq acceptname
        cmp #11
        beq backletter
        cmp #14
        beq backletter
        inc tag,x
        lda tag,x
        cmp #59
        jcc refresh
        lda #33
        bne saveletter
backletter dec tag,x
        lda tag,x
        cmp #33
        jcs refresh
        lda #58
saveletter sta tag,x
        jmp refresh
acceptname inc initials
        lda initials
        cmp #4
        jcc refresh
        lda #0
        sta initials
        jsr ranking
        lda tag
        sta names1,x
        lda tag+1
        sta names2,x
        lda tag+2
        sta names3,x
        jmp refresh

; Every fourth competitor changes lane to intercept the player.
attack  lda #0
        sta doom
        lda level
        beq noattack
        lda place
        and #3
        bne noattack
        inc doom
        lda fine
        cmp #44
        bcs lockedlane
        lda truckx
        ldx #16
        cmp #110
        bcc gotlane
        ldx #32
        cmp #148
        bcc gotlane
        ldx #48
gotlane stx stalk
lockedlane lda stalk
        sta lane
noattack rts
rammed  lda doom
        beq noattack
        lda truckx
        cmp #128
        bcc pushleft
        lda #230
        bne pushed
pushleft lda #26
pushed  sta truckx
        ldx #0
        jmp wear


mainend
        .if *> $2000
        .error "front end space"
        .endif
        org menuorg
        icl 'build/words.asm'
line0   :18 dta <(screen+40*#)
line1   :18 dta >(screen+40*#)
counts  dta 5,4,7,13,11,5,2,1,1
lists   dta s_setup,s_town,s_custom,s_mart,s_service,s_hall,s_finish,s_rock,s_map
artid   dta $ff,1,2,3,$ff,0,0,$ff,$ff
cards   dta $c0,$c4,$c8,$cc,$d8,$dc,$e0,$e4,$e8,$ec,$f0,$f4
prices  dta 30,35,25,0,30,40,5,9,2,8,1,2,4,65,2,3,7,1
volume  dta 0,0,0,0,0,0,5,10,3,5,1,1,5,32,1,1,5,4
weight  dta 4,6,3,0,0,0,2,6,1,4,1,1,3,18,0,1,5,2
maxima  dta 1,1,1,1,1,1,5,4,4,2,4,4,5,1,1,1,1,5
limit   dta 52,80,61,44
budget  dta 170,150,185,190
        .if stock
tops    dta 72,68,76,74
        .else
tops    dta 62,58,64,64
        .endif
tank    dta 50,60,54,44
        .if stock
drain   dta 2,2,2,1
        .else
drain   dta 3,3,3,2
        .endif
armor   dta 1,2,1,0
labor   dta 8,10,9,7
opponents dta 10,11,12,13
cabids  dta 0,136,138,140
settings dta 0
level   dta 1
truck   dta 0
items   :18 dta 0
original :18 dta 0
records :32 dta 0
names1  :16 dta 0
names2  :16 dta 0
names3  :16 dta 0
tag     dta 33,33,33
initials dta 0
levelbase dta 0
recordid dta 0
wins    dta 0
mass    dta 0
cash    dta 0
capacity dta 0
cargo   dta 0
part    dta 0
card    dta 0
page    dta 0
choice  dta 0
notice  dta 0
input   dta 0
lastpad dta 0
string  dta 0
idx     dta 0
temp    dta 0
cab     dta 0
vmax    dta 0
dirtmax dta 0
strength dta 0
basev   dta 0
fields
fuel    dta 0
fullfuel dta 0
burden  dta 0
loss    dta 0
damage  :6 dta 0
free    dta 0
spent   dta 0
overtaken dta 0
debt    dta 0
critical dta 0
segment dta 0
checkpoint dta 0
weakness dta 0
rocks   dta 0
pitlock dta 0
doom    dta 0
stalk   dta 0
wreck   dta 0
lives   dta 3
crashes dta 0
        .if stock
canflash dta 0
lastcar dta 0
lastpart dta 0
        .endif
fields_end
        .align $100
menudl  dta $70,$70,$70,$4d,a(screen+$400)
        :23 dta $0d
        .if stock
        dta $8d
        .else
        dta $0d
        .endif
        dta $42,a(screen)
        :17 dta 2
        dta $41,a(menudl)
menuend
        .if *>menuorg+$bf0
        .error "menu data space"
        .endif
