; XE uses PORTB with BASIC off. Game and display RAM are outside $4000..7fff.
; The following scratch variables live only while a room is being prepared.
outptr = $d0
maskptr = $d2
inkptr = $d4
plist = $d6
sourcewidth = $d8
pitch = $d9
frameid = $da
alignment = $db
scanline = $dc
yoffset = $dd
previous = $de
lastink = $df
savedbyte = $e0
cacheptr = $e1
frameindex = $e5
shifts = $e7
frameset = $8880
masks = $9100
paints = $a000
; Compile only frames used by this encounter. No code generation during play.
compile
 lda #<cache0
 sta cacheptr
 lda #>cache0
 sta cacheptr+1
 lda #<cache1
 sta cacheptr+2
 lda #>cache1
 sta cacheptr+3
 lda #0
 sta frameindex
moreframes
 ldx frameindex
 lda frameset,x
 bne getframe
 rts
getframe
 inc frameindex
 sta frameid
 tax
 lda heights,x
 sta high
 txa
 sec
 sbc #35
 tax
 lda #$e7
 sta $d301
 lda foedatalo,x
 sta src
 lda foedatahi,x
 sta src+1
 ldy #0
 lda (src),y
 sta sourcewidth
 clc
 adc #1
 sta pitch
 inc src
 bne getmask
 inc src+1
getmask
 lda sourcewidth
 cmp #11
 bcs nomask
 lda #>masks
 ldx #255
 jsr plane
nomask
 lda #>paints
 ldx #0
 jsr plane
 lda #0
 sta alignment
nextalign
 lda frameid
 asl
 asl
 ora alignment
 tax
 bcs upperdesc
 lda desc,x
 sta wide
 lda desc+$100,x
 sta $d301
 jsr loadptr
 lda outptr
 sta desc+$200,x
 lda outptr+1
 sta desc+$300,x
 jmp generate
upperdesc
 lda desc+$400,x
 sta wide
 lda desc+$400+extra_stride,x
 sta $d301
 jsr loadptr
 lda outptr
 sta desc+$400+2*extra_stride,x
 lda outptr+1
 sta desc+$400+3*extra_stride,x
generate
 lda #0
 sta maskptr
 sta inkptr
 sta scanline
 sta yoffset
 lda #>masks
 sta maskptr+1
 lda #>paints
 sta inkptr+1
buildrow
 lda #0
 sta fullbyte
 lda #$ff
 sta previous
 sta lastink
 ldy #0
buildbyte
 lda wide
 cmp #11
 bcc cutout
 lda #0
 jmp hasmask
cutout
 lda (maskptr),y
 cmp #255
 jeq nextbyte
hasmask
 sta savedbyte
 tya
 cmp previous
 bne setindex
 lda #$c8           ; INY
 jsr emit
 jmp setink
setindex
 lda #$a0           ; LDY #offset
 jsr emit
 tya
 clc
 adc yoffset
 jsr emit
setink
 tya
 clc
 adc #1
 sta previous
 lda savedbyte
 beq solid
 lda #$b1           ; LDA (dst),Y / AND #mask
 jsr emit
 lda #dst
 jsr emit
 lda #$29
 jsr emit
 lda savedbyte
 jsr emit
 lda #$ff
 sta lastink
 lda #0
 sta fullbyte
 lda (inkptr),y
 beq dostore
 lda #$09           ; ORA #ink
 jsr emit
 lda (inkptr),y
 jsr emit
 jmp dostore
solid
 lda (inkptr),y
 cmp lastink
 bne loadink
 lda fullbyte
 bne dostore
loadink
 lda #1
 sta fullbyte
 lda #$a9           ; LDA #ink
 jsr emit
 lda (inkptr),y
 sta lastink
 jsr emit
dostore
 lda #$91           ; STA (dst),Y
 jsr emit
 lda #dst
 jsr emit
nextbyte
 iny
 cpy wide
 jcc buildbyte
 ; Prepare the next alignment by shifting both planes two bits.
 lda alignment
 cmp #3
 beq rowdone
 ldx #2
shiftrow
 ldy #0
 lda pitch
 sta shifts
 sec
maskshift
 lda (maskptr),y
 ror
 sta (maskptr),y
 iny
 dec shifts
 bne maskshift
 ldy #0
 lda pitch
 sta shifts
 clc
inkshift
 lda (inkptr),y
 ror
 sta (inkptr),y
 iny
 dec shifts
 bne inkshift
 dex
 bne shiftrow
rowdone
 clc
 lda maskptr
 adc pitch
 sta maskptr
 sta inkptr
 bcc pageok
 inc maskptr+1
 inc inkptr+1
pageok
 inc scanline
 lda scanline
 cmp high
 beq endroutine
 clc
 lda yoffset
 adc #40
 sta yoffset
 cmp #240
 jne buildrow
 lda #$20           ; JSR add240
 jsr emit
 lda #<add240
 jsr emit
 lda #>add240
 jsr emit
 lda #0
 sta yoffset
 jmp buildrow
endroutine
 lda #$60
 jsr emit
 lda alignment
 and #2
 tax
 lda outptr
 sta cacheptr,x
 lda outptr+1
 sta cacheptr+1,x
 inc alignment
 lda alignment
 cmp #4
 jne nextalign
 jmp moreframes
fullbyte dta 0
loadptr
 lda alignment
 and #2
 tay
 lda cacheptr,y
 sta outptr
 lda cacheptr+1,y
 sta outptr+1
 rts
emit
 ldx #0
 sta (outptr,x)
 inc outptr
 bne emitted
 inc outptr+1
emitted rts
plane
 sta dst+1
 lda #0
 sta dst
 lda high
 sta count
planerow
 ldy #0
planebyte
 lda (src),y
 sta (dst),y
 iny
 cpy sourcewidth
 bne planebyte
 txa
 sta (dst),y
 clc
 lda src
 adc sourcewidth
 sta src
 bcc planesrc
 inc src+1
planesrc
 clc
 lda dst
 adc pitch
 sta dst
 bcc planedst
 inc dst+1
planedst
 dec count
 bne planerow
 rts

; LZ stream: positive literal count, negative match length + signed offset,
; zero for end. Overlapping matches handle repeated pixels and empty areas.
unpack
 ldy #0
 lda (src),y
 beq finished
 bmi match
 tax
copylit
 iny
 lda (src),y
 dey
 sta (dst),y
 iny
 dex
 bne copylit
 jmp copied
match
 and #127
 clc
 adc #3
 tax
 iny
 lda (src),y
 clc
 adc dst
 sta plist
 iny
 lda (src),y
 adc dst+1
 sta plist+1
 clc
 lda src
 adc #2
 sta src
 bcc matchead
 inc src+1
matchead
 ldy #0
copyrun
 lda (plist),y
 sta (dst),y
 iny
 dex
 bne copyrun
 tya
 jsr incdest
 lda #1
 bne incsource
copied
 tya
 jsr incdest
 iny
 tya
incsource
 clc
 adc src
 sta src
 bcc unpack
 inc src+1
 jmp unpack
incdest
 clc
 adc dst
 sta dst
 bcc finished
 inc dst+1
finished rts

preparexe
 jsr clearwarden
 lda #$91
 sta back
 lda #$e3
 sta $d301
 lda phase
 beq preparegame
 lda #0
 sta dst
 lda #$91
 sta dst+1
 ldx #0
 lda roomrom
 cmp #121
 beq menuframe
 inx
 jsr menuframe
 lda phase
 cmp #1
 beq menudone
 lda #<($9100+menucut)
 sta dst
 lda #>($9100+menucut)
 sta dst+1
 ldx phase
menuframe
 lda menudatalo,x
 sta src
 lda menudatahi,x
 sta src+1
 jmp unpack
menudone rts
preparegame
 lda #0
 sta $d201
 sta $d203
 sta $d205
 sta loadingmsg+25
 sta loadingmsg+26
 jsr bankplus
 jsr banner
 lda #$e3
 sta $d301
 lda #<loadingdl
 sta $230
 lda #>loadingdl
 sta $231
 lda #$22
 sta $22f
 .ifdef XE_DISK
 jsr fetchroom
 .endif
 ldx room
 lda roomdatalo,x
 sta src
 lda roomdatahi,x
 sta src+1
 lda #<walls
 sta dst
 lda #>walls
 sta dst+1
 jsr unpack
 clc
 lda entry+3
 adc #16
 sta loadingmsg+25
 clc
 lda entry+4
 adc #32
 sta loadingmsg+26
 jsr compile
 lda #$e7
 sta $d301
 jsr texture
 jsr landscape
 jsr hangar
 ldx #0
duplicate
 .rept 15
 lda $a000+#*$100,x
 sta $9100+#*$100,x
 sta $b100+#*$100,x
 .endr
 inx
 jne duplicate
 lda #0
 sta $22f
 sta $d400
 rts
 .ifdef XE_DISK
; The extended bank has an initially empty slot for every packed room.
; Keep D1: idle on a cache hit, even when starting a new game.
fetchroom
 ldx room
 lda $8e00,x
 bne levelreadyxe
 lda #$ff
 sta $d301
 jsr $0780
 lda #0
 sta $d208
 sta $d201
 sta $d203
 sta $d205
 lda #3
 sta $d20f
 lda #$e3
 sta $d301
 ldx room
 inc $8e00,x
 lda roomdatalo,x
 sta dst
 lda roomdatahi,x
 sta dst+1
 ldy #0
roomcopy
 lda $9100,y
 sta (dst),y
 iny
 tya
 cmp packedlength,x
 bne roomcopy
levelreadyxe rts
 .endif

loadingmsg dta d'            LOADING ROOM                '
loadingdl
 :12 dta $70
 dta $42,a(hud),$10,$42,a(loadingmsg),$41,a(loadingdl)
; Test the last unused byte of each bank, including main RAM. A 64K
; machine aliases these addresses, so stop before executing a bad sprite.
xecheck
 lda #0
 sta $22f
 sta $d400
 sta $2c8
 ldx #4
writeprobe
 lda xebanks,x
 sta $d301
 sta $7fff
 dex
 bpl writeprobe
 ldx #4
readprobe
 lda xebanks,x
 sta $d301
 cmp $7fff
 bne needxe
 dex
 bpl readprobe
 lda #$ff
 sta $d301
 jmp main
xebanks dta $e3,$e7,$eb,$ef,$ff
needxe
 lda #$ff
 sta $d301
 lda #$e0
 sta $2f4
 lda #$34
 sta $2c6
 lda #$0e
 sta $2c5
 lda #<needlist
 sta $230
 lda #>needlist
 sta $231
 lda #$22
 sta $22f
badmem jmp badmem
needlist
 :12 dta $70
 dta $42,a(needtext),$41,a(needlist)
needtext dta d'    REQUIRES 128K RAM - ATARI 130XE     '

 icl '../xe/warden.inc'
 .if *>$1ff0
 .error "XE low-code overflow"
 .endif
 org $1ff0
 jmp xecheck
