; Shared VBXE detection and XEX asset loading.
detect
 lda #0
 sta vb
 lda #$d6
 sta vb+1
 ldy #$40
 lda (vb),y
 cmp #$10
 beq detected
 inc vb+1
 lda (vb),y
 cmp #$10
detected
 rts
disable_basic
 lda $d301
 ora #2
 sta $d301
 .ifndef CARTRIDGE_HULLS
 lda $d01f
 and #2               ; Sample SELECT once for the entire XEX load.
 sta fleet_select
 .endif
 rts
 .ifndef CARTRIDGE_HULLS
fleet_select dta 2
upload_primary
 lda fleet_select
 bne upload
 rts
upload_alternate
 lda fleet_select
 bne upload_done
 .endif
upload
 jsr detect
 bne upload_done
 ldy #$5e
 lda #$98
 sta (vb),y
 iny
 lda banknum
 ora #$80
 sta (vb),y
 mwa #$a000 ptr
 mwa #$9000 list
 ldx #16
 ldy #0
upload_byte
 lda (ptr),y
 sta (list),y
 iny
 bne upload_byte
 inc ptr+1
 inc list+1
 dex
 bne upload_byte
 ldy #$5f
 lda #0
 sta (vb),y
upload_done
 rts
banknum dta 0

