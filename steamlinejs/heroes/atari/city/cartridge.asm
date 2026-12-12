; AtariMax 8 Mbit. Startup banks 0 and 127 contain identical code.
; RAM $0600-$08ff loader, $0900 session save, $0a00-$0fff block
; directory, $1000-$1fff decompressed cache. OS ROM stays enabled.
        opt h-
        icl 'symbols.inc'
src=$80
dst=$82
ref=$84
length=$86
token=$88
slot=$0900
        org $0600
start   cld
        lda #0
        sta $022f
        sta $d400
        sta $41
        sta slot
        lda $d301
        ora #2
        sta $d301
        lda #1
        sta $03f8

; Apply each XEX segment and honor INITAD before reusing staging RAM.
segment lda #<done
        sta $02e2
        lda #>done
        sta $02e3
header  jsr get
        sta store+1
        jsr get
        sta store+2
        and store+1
        cmp #$ff
        beq header
        lda store+1
        ora store+2
        jeq run_game
        jsr get
        sta last
        jsr get
        sta last+1
copy    jsr get
store   sta $ffff
        lda store+1
        cmp last
        lda store+2
        sbc last+1
        inc store+1
        bne advanced
        inc store+2
advanced
        bcc copy
        jsr init
        jmp segment
init    jmp ($02e2)
last    dta a(0)
get     lda fetch+2
        cmp #$20
        bne fetch
block   ldx #0
        jsr progress
        inc block+1
        lda $0a00,x
        sta src
        lda $0b00,x
        sta src+1
        lda $0c00,x
        jsr unpack
        lda #$10
        sta fetch+2
fetch   lda $2000
        inc fetch+1
        bne done
        inc fetch+2
done    rts

; Advance the bar as blocks load. Restore this screen after the intro
; has temporarily taken over ANTIC. No OS display memory is needed.
progress
        lda #<display
        sta $0230
        lda #>display
        sta $0231
        lda #$22
        sta $022f
        lda #$0e
        sta $02c5
        lda #$82
        sta $02c6
        lda #0
        sta $02c8
        txa
        ldy #0
        sec
divide  sbc #bar_stride
        bcc mark
        iny
        bne divide
mark    lda #$80
        sta bar,y
        rts
display :12 dta $70
        dta $42,a(title),$30,$42,a(meter),$41,a(display)
title   :6 dta 0
        dta d'LOADING  PRINCE AND THE NYMPH'
        :5 dta 0
meter   :6 dta 0
bar     :28 dta d'.'
        :6 dta 0

; Redirect only the cartridge's in-memory sector routines.
run_game
        lda #$4c
        sta read_entry
        sta write_entry
        lda #<read
        sta read_entry+1
        lda #>read
        sta read_entry+2
        lda #<save
        sta write_entry+1
        lda #>save
        sta write_entry+2
        lda #1
        sta boot_flag
        jmp ($02e0)

save    ldy #0
loop    lda $8400,y
        sta slot,y
        iny
        bne loop
        sec
        rts
read    lda sector+1
        cmp #>save_sector
        bne picture
        lda sector
        cmp #<save_sector
        bne picture
        lda #>slot
        bne page
picture lda sector
        sec
        sbc #3
        sta lowbyte
        lda sector+1
        sbc #0
        asl
        asl
        asl
        asl
        sta index
        lda lowbyte
        lsr
        lsr
        lsr
        lsr
        ora index
        cmp cached
        beq hit
        sta cached
        tax
        lda $0d00,x
        sta src
        lda $0e00,x
        sta src+1
        lda $0f00,x
        jsr unpack
hit     lda lowbyte
        and #15
        ora #$10
page    sta from+2
        ldy #0
from    lda $1000,y
        sta $8400,y
        iny
        bne from
        sec
        rts
cached  dta $ff
lowbyte dta 0
index   dta 0

; Stream LZ4 across 8 KiB banks. Suppress VBI while
; $A000 RAM is hidden, then sync the OS cartridge interlock to TRIG3.
unpack  sta banknum
        tax
        lda #0
        sta $d40e
        sta $d500,x
        sta dst
        lda #$10
        sta dst+1
        ldy #0
sequence
        jsr next
        sta token
        lsr
        lsr
        lsr
        lsr
        beq offset
        jsr count
literal jsr next
        jsr emit
        bne literal
        lda dst+1
        cmp #$20
        beq finish
offset  jsr next
        sta ref
        jsr next
        sta ref+1
        sec
        lda dst
        sbc ref
        sta ref
        lda dst+1
        sbc ref+1
        sta ref+1
        lda token
        and #15
        jsr count
        lda length
        clc
        adc #4
        sta length
        bcc match
        inc length+1
match   lda (ref),y
        inc ref
        bne advance
        inc ref+1
advance jsr emit
        bne match
        jmp sequence
finish  sta $d580
        lda $d013
        sta $03fa
        lda #$40
        sta $d40e
        rts
next    lda (src),y
        inc src
        bne ready
        inc src+1
        pha
        lda src+1
        cmp #$c0
        bne same
        lda #$a0
        sta src+1
        inc banknum
        ldx banknum
        sta $d500,x
same    pla
ready   rts
banknum dta 0
emit    sta (dst),y
        inc dst
        bne decrement
        inc dst+1
decrement
        lda length
        bne dec_low
        dec length+1
dec_low dec length
        lda length
        ora length+1
        rts
count   sta length
        sty length+1
        cmp #15
        bne counted
extra   jsr next
        tax
        clc
        adc length
        sta length
        bcc check
        inc length+1
check   cpx #255
        beq extra
counted rts
        ert *>$0900
        :($0a00-*) dta 0
        ins 'directory.bin'
        :($2500-*) dta $ff
        org $bf00
boot    ldx #0
again   .rept 10
        lda $a000+#*$100,x
        sta $0600+#*$100,x
        .endr
        inx
        bne again
        jmp start
cart_init rts
        :($bffa-*) dta $ff
        dta a(boot),0,4,a(cart_init)
