;==============================================================================
; Start-up, the 50 Hz step and the controls
;==============================================================================
start   sei
        cld
        ldx #$FF
        txs
        lda #0
        sta NMIEN
        sta IRQEN
        sta DMACTL
        lda #$FE                ; RAM under the OS, no BASIC
        sta PORTB
        lda #0
        tax
?zp     sta $00,x
        inx
        bne ?zp
        ldy #2                  ; $0200-$0FFF
?clr    sty p0+1
        ldy #0
?byte   sta (p0),y
        iny
        bne ?byte
        ldy p0+1
        iny
        cpy #$10
        bne ?clr
        jsr make_tables
        lda #3
        sta SKCTL
        lda PAL
        and #$0E
        sta ntsc                ; 0 = PAL
        beq ?pal
        lda #HAIR_NTSC
        sta red
        ldx #DEPTHS-1
?hues   lda depth_ntsc,x
        sta depth_pf2,x
        dex
        bpl ?hues
?pal
        lda #<nmi
        sta $FFFA
        lda #>nmi
        sta $FFFB
        lda #<nothing
        sta $FFFE
        lda #>nothing
        sta $FFFF
        jsr video_init
        lda #$FF
        sta fx_id
        lda #1
        sta music_on
        lda #$C0
        sta NMIEN
        ldx dbg_start           ; poked by tools/altirra.py: no title
        beq again
        dex
        cpx #$40
        bcc ?play
        ldx #$FF
?play   stx flag_now
        lda #0
        sta seenboss
        jsr game
again   jsr title
        ldx #$FF
        lda menu_i
        beq ?play
        cmp #1
        bne ?page
        eor hardmode            ; normal or hard, as in the web game's menu
        sta hardmode
        beq again
        ldy #TALK_h
        bne ?tell
?page   ldy #TALK_s
        cmp #2
        beq ?tell
        ldy #TALK_c
?tell   tya
        jsr full_page
        jmp again

nothing rti

; Test switches, patched or poked by tools/altirra.py
dbg_start dta 0                 ; flag number + 1, $FF = entrance, 0 = title
dbg_god dta 0                   ; nothing kills the hero
red     dta HAIR_PAL          ; hair and thwomp eyes
dbg_joy dta 0                   ; $80 + direction bits replaces the stick

; Wait for the next 1/50 s step and read the controls once.
.proc one_tick
?w      lda ticks
        beq ?w
        dec ticks
        jmp read_controls
.endp

.proc read_controls
        lda joy
        sta joyold
        lda PORTA
        eor #$0F
        and #$0F
        tax
        lda stick_bits,x
        ldx TRIG0
        bne ?nofire
        ora #$80
?nofire sta joy
        lda SKCTL
        and #4
        bne ?keys_done
        lda KBCODE
        and #$3F
        ldx #KEYS-1
?find   cmp key_codes,x
        beq ?found
        dex
        bpl ?find
        bmi ?keys_done
?found  lda key_bits,x
        ora joy
        sta joy
?keys_done
        lda CONSOL
        and #1                  ; START is pause
        bne ?nostart
        lda joy
        ora #$40
        sta joy
?nostart
        lda dbg_joy
        beq ?real
        and #$7F
        sta joy
?real   lda joyold
        eor #$FF
        and joy
        sta joynew
        rts
.endp
; stick bits up=1 down=2 left=4 right=8 -> LEFT=1 RIGHT=2 UP=4 DOWN=8
stick_bits
        dta 0,4,8,12,1,5,9,13,2,6,10,14,3,7,11,15
key_codes dta $3F,$3A,$2E,$3E,$06,$07,$0E,$0F,$21,$1C,$0C
key_bits  dta 1,2,4,8,1,2,4,8,$40,$40,$80
KEYS = *-key_bits

