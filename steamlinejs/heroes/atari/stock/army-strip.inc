; Four text rows and 16 ANTIC D rows fill exactly the same 64 scanlines
; as the normal eight-row panel. Only change the tail of the target list.
icons   dta 0
.proc layout
        ldx #0
        lda page
        cmp #$a2
        beq ?first
        ldx #96
?first  lda icons
        beq ?text
        lda #13
        ldy #16
        bne ?fill
?text   lda #2
        ldy #4
?fill   sta list_a+73,x
        inx
        dey
        bne ?fill
        mva #65 list_a+73,x
        mva #$40 list_a+74,x
        lda page
        cmp #$a2
        beq ?ready
        mva #$a0 list_a+74,x
?ready  mva #$af list_a+75,x
        rts
.endp

.proc army_strip
        mva #1 icons
        say 3 1 keys
        at 4 0
        lda #0
        ldy #0
?clear  sta (dst),y
        iny
        bne ?clear
        inc dst+1
        ldy #0
?again  sta (dst),y
        iny
        bne ?again
        inc dst+1
        ldy #127
?tail   sta (dst),y
        dey
        bpl ?tail
        mva #0 slot
?box    lda slot
        asl
        asl
        asl
        sta offset
        lda selected_plot
        sec
        sbc #6
        cmp slot
        bne ?plain
        mva #$aa shade
        jmp ?frame
?plain  mva #$ff shade
?frame  lda offset
        ldy #68
        jsr position
        ldx #14
        lda #7
        jsr border
        lda offset
        clc
        adc #2
        ldy #70
        jsr position
        ldx slot
        lda army_units,x
        cmp #255
        beq ?vacant
        tay
        mva fighter_lo,y src
        mva fighter_hi,y src+1
        jmp ?icon
?vacant mwa #empty_icon src
        cpx army_capacity
        bcc ?icon
        mwa #lock_icon src
?icon   lda #4
        ldx #12
        jsr sprite
        inc slot
        lda slot
        cmp #5
        jcc ?box
        mva #$aa shade
        lda selected_plot
        sec
        sbc #6
        cmp #5
        bcs ?guide
        tax
        lda army_units,x
        cmp #255
        jne troop_info
        at 1 2
        mwa #empty text_src
        cpx army_capacity
        bcc ?name
        mwa #locked text_src
?name   jmp print
?guide  say 1 1 army
        say 1 14 guide
        rts
guide   dta c'UP: GATE   DOWN: TROOPS',0
empty_icon
        :5 dta 0,0,0,0
        dta 0,3,$c0,0
        dta 0,$3f,$fc,0
        dta 0,3,$c0,0
        :4 dta 0,0,0,0
lock_icon
        :2 dta 0,0,0,0
        dta 0,5,$50,0
        :3 dta 0,$14,$14,0
        dta 0,$55,$55,0
        :2 dta 0,$54,$15,0
        dta 0,$55,$55,0
        :2 dta 0,0,0,0
.endp
