; Single-density boot disk, five boot sectors. The level reader stays
; resident below the game. Use OS DSKINV with drive 1, read-only.
 org $0700
 dta 0,5,a($0700),a(diskboot)
diskboot
 cld
 cli
 lda #0
 sta $22f
 sta $d400
 sta block
 sta $2c8
 lda #$96
 sta $2c6
 lda #$0e
 sta $2c5
 lda #$e0
 sta $2f4
 lda #<bootdl
 sta $230
 lda #>bootdl
 sta $231
 lda #$22
 sta $22f
 lda #6
 sta sectorlo
 lda #0
 sta sectorhi
nextblock
 ldx block
 lda table,x
 beq loaded
 sta $d301
 lda table+1,x
 sta bufhi
 lda #0
 sta buflo
 lda table+2,x
 sta remaining
 txa
 clc
 adc #3
 sta block
 jsr readsectors
 jmp nextblock
loaded
 lda #$ff
 sta $d301
 ldx #93
 lda #0
bootclear
 sta $8e00,x
 dex
 bpl bootclear
 jmp $1ff0
; Load a pair of SD sectors into the inactive screen scratch area.
 org $0780
levelread
 lda #0
 sta buflo
 lda #$91
 sta bufhi
 lda $8b
 asl
 clc
 adc #<533
 sta sectorlo
 lda #>533
 adc #0
 sta sectorhi
 lda #2
 sta remaining
readsectors
 lda #1
 sta $301
 lda #$52
 sta $302
 lda buflo
 sta $304
 lda bufhi
 sta $305
 lda sectorlo
 sta $30a
 lda sectorhi
 sta $30b
 jsr $e453
 tya
 bmi ioerror
 jsr progress
 inc sectorlo
 bne sectorok
 inc sectorhi
sectorok
 lda buflo
 eor #128
 sta buflo
 bne bufready
 inc bufhi
bufready
 dec remaining
 bne readsectors
 rts
ioerror
 lda #$34
 sta $2c8
 jsr errormsg
retry
 lda $d01f
 and #1
 bne retry
 lda #0
 sta $2c8
 jsr restoremsg
 jmp readsectors
buflo dta 0
bufhi dta 0
sectorlo dta 0
sectorhi dta 0
remaining dta 0
block dta 0
 .if *>$0840
 .error "boot table collision"
 .endif
table = $0840

 org $0860
progress
 lda sectorhi
 cmp #2
 bcs progressed
 lsr
 lda sectorlo
 ror
 lsr
 lsr
 lsr
 tax
 lda #128
 sta progressbar+7,x
progressed rts
errormsg
 lda $230
 sta oldlist
 lda $231
 sta oldlist+1
 lda #<errordl
 sta $230
 lda #>errordl
 sta $231
 rts
restoremsg
 lda oldlist
 sta $230
 lda oldlist+1
 sta $231
 rts
oldlist dta 0,0
bootdl
 :12 dta $70
 dta $42,a(disklabel),$70,$42,a(progressbar),$41,a(bootdl)
errordl
 :12 dta $70
 dta $42,a(retrymsg),$41,a(errordl)
disklabel dta d'        MASZYNKA DO MIESA  130XE        '
progressbar dta d'       ..........................       '
retrymsg dta d'   CHECK DISK IN D1 - START TO RETRY    '
 .if *>$0980
 .error "loader overflow"
 .endif
