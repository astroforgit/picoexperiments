CARTRIDGE_HULLS=1
vb=$80
ptr=$82
list=$84
 org $1800
 icl 'vbxe-loader.asm'
start
 jsr detect
 beq found
 rts
found
 lda #0
 sta $22f
 sta $d400
 sta $d01a
 ldy #$40
 sta (vb),y
 ldy #$5e
 lda #$98
 sta (vb),y
 ldy #$45
 lda #1
 sta (vb),y
 dey
 lda #0
 sta (vb),y
 mwa #palette ptr
 ldx #0
color
 ldy #0
 lda (ptr),y
 ldy #$46
 sta (vb),y
 ldy #1
 lda (ptr),y
 ldy #$47
 sta (vb),y
 ldy #2
 lda (ptr),y
 ldy #$48
 sta (vb),y
 adw ptr #3
 inx
 bne color
 ldy #$50
 lda #0
 sta (vb),y
 iny
 lda #$f0
 sta (vb),y
 iny
 lda #7
 sta (vb),y
 jmp $1900
 org $1900
 ins 'gen/nexus.bin'
 ert *> $9000
 ini disable_basic
 icl 'gen/nexus-load.asm'
 ; BASIC is disabled; the palette temporarily occupies the C work area until startup.
 org $b000
palette ins 'gen/nexus.pal'
 run start
