        icl 'game.asm'
        org $4000
bootfx  sei
        lda #0
        sta NMIEN
        sta DMACTL
        sta $ee
        lda $d640
        cmp #$10
        beq page6
        lda $d740
        cmp #$10
        beq page7
        lda #$4c
        sta overlay
        lda #<XITVBV
        sta overlay+1
        lda #>XITVBV
        sta overlay+2
        ldx #3
        stx SKCTL
        rts
page7   lda #$d7
        bne found
page6   lda #$d6
found   sta $ef
        sta go+2
        sta busy+2
        .macro reg
        ldy #:1
        lda #:2
        sta ($ee),y
        .endm
        reg $40,0
        reg $5e,$98
        reg $45,1
        reg $44,0
        ldx #0
palnext ldy #$46
        lda palette,x
        sta ($ee),y
        iny
        lda palette+256,x
        sta ($ee),y
        iny
        lda palette+512,x
        sta ($ee),y
        inx
        bne palnext
        ; Clear two 64K banks for the padded overlay, then upload graphics.
        ldx #$90
banklp  ldy #$5f
        txa
        sta ($ee),y
        ldy #0
        lda #0
zero    sta $9000,y
        iny
        bne zero
        inc zero+2
        lda zero+2
        cmp #$a0
        beq bankend
        lda #0
        beq zero
bankend lda #$90
        sta zero+2
        inx
        cpx #$b0
        bne banklp
copybk  ldy #$5f
        txa
        sta ($ee),y
        ldy #0
copy    lda sprites,y
put     sta $9000,y
        iny
        bne copy
        inc copy+2
        inc put+2
        lda put+2
        cmp #$a0
        bne copy
        lda #$90
        sta put+2
        inx
        cpx #$b3
        bne copybk
        reg $5f,$80
        ldx #0
initlp  lda template,x
        sta $9000,x
        lda xd,x
        sta $9100,x
        inx
        bne initlp
        reg $50,0
        reg $51,0
        reg $52,0
        reg $41,0
        reg $42,1
        reg $43,0
        reg $40,1
        ldx #3
        stx SKCTL
        rts

; XDL starts at PM line 8. Normal width, overlay palette 1, transparent index zero.
xd      dta $24,0,19
        dta $62,$08,163,$60,$38,1,0,2,$11,$ff
        dta $24,$80,47
template
        .rept 12
        dta 0,0,3,1,0,1,0,0,1,0,2,1,0,0,0,0,0,0,0,0,8
        .endr
        dta 0,0,0,0
go      sta $d653
        rts
busy    lda $d653
        and #1
        bne busy
        rts
; Previous descriptors are reused with AND=0 to clear just the old footprints.
; A 512-byte pitch makes the destination address $10000 + 512*y + 2*x.
overlay
        jsr busy
        lda #0
        .rept 12
        sta $900f+21*#
        .endr
        sta $90fb
        lda #1
        jsr go
        jsr busy
        ldx #0
        lda playfield_ready
        bne ready
        jmp XITVBV
ready
        ldy first_object
objloop cpy #11
        bcs crossing
        lda object_frame,y
        cmp #7
        bcc skip
        cmp #16
        bcs skip
        ora #16
        sta shape
        lda object_flags,y
        and #8
        asl
        clc
        adc shape
        sta shape
        sty slot
        lda object_y,y
        sec
        sbc #65
        ldy shape
        sec
        sbc adjust,y
        ldy slot
        sta ypos
        lda object_x,y
        jsr draw
skip    iny
        jmp objloop
; Reserve the last of the 12 descriptors for the player.
crossing cpx #210
        bcs plane
        lda aircraft_frame
        and #$7f
        cmp #4
        bcc plane
        cmp #8
        bcs plane
        clc
        adc #6
        sta shape
        lda aircraft_y
        cmp #188
        bcs plane
        sta ypos
        lda aircraft_x
        jsr draw
plane   lda player_frame
        cmp #2
        bcc launch
        cmp #10
        bcs launch
        sta shape
        lda #169
        sta ypos
        lda player_x
        jsr draw
launch  cpx #0
        beq done
        lda #0
        sta $8fff,x
        lda #1
        jsr go

done    jmp XITVBV

draw    sty saved
        ldy shape
        asl
        sta $9006,x
        lda ypos
        rol
        sta $9007,x
        lda #1
        adc #0
        sta $9008,x
        lda slo,y
        sta $9000,x
        lda shi,y
        sta $9001,x
        lda widths,y
        sta $900c,x
        clc
        adc #1
        sta $9003,x
        lda heights,y
        sta $900e,x
        lda #255
        sta $900f,x
        lda #8
        sta $9014,x
        txa
        clc
        adc #21
        tax
        ldy saved
        rts
slot    dta 0
adjust  dta 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
        .rept 2
        dta 0,0,0,0,0,0,0,1,1,1,1,1,0,1,0,0
        .endr
shape   dta 0
ypos    dta 0
saved   dta 0
slo     ins 'tables.bin'
shi = slo+48
widths = shi+48
heights = widths+48
palette ins 'pal.bin'
        org $6000
sprites ins 'sprites.bin'
        run Start
