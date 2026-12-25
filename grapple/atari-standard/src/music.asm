;==============================================================================
; The two original songs and the effects, once every 1/50 s
;==============================================================================
.proc play_song                 ; A = 0 none, 1 caves, 2 boss
        sta m_song
        lda #0
        sta m_order
        sta m_row
        sta m_rows
        sta m_acc
        sta m_lead
        sta m_bass
        sta m_drum
        rts
.endp

.proc sound_tick
        lda #%01010000          ; channels 1+2 as one 16-bit voice at 1.79 MHz
        sta AUDCTL
        lda m_song
        beq ?quiet
        lda music_on
        beq ?quiet
        ldx m_song
        clc
        lda m_acc
        adc row_speed-1,x
        sta m_acc
        bcc ?held
        jsr next_row
?held   lda m_lead
        beq ?l
        lda frames              ; the lead fades slowly from 7 to 4
        and #7
        bne ?l
        lda m_lead
        cmp #5
        bcc ?l
        dec m_lead
?l      lda m_lead
        ora #$A0
        sta AUDC3
        lda m_bass
        ora #$A0
        sta AUDC2
        lda #0
        sta AUDC1
        jmp ?drums
?quiet  lda #0
        sta AUDC1
        sta AUDC2
        sta AUDC3
        sta m_drum
?drums  ; channel 4: effects first, then drums
        ldx fx_id
        bmi ?playing
        lda sfx_lo,x
        sta fx_lo
        lda sfx_hi,x
        sta fx_hi
        lda sfx_len,x
        sta fx_n
        lda #$FF
        sta fx_id
?playing
        lda fx_n
        beq ?drum
        dec fx_n
        lda fx_lo
        sta vp
        lda fx_hi
        sta vp+1
        ldy #0
        lda (vp),y
        sta AUDF4
        iny
        lda (vp),y
        sta AUDC4
        clc
        lda fx_lo
        adc #2
        sta fx_lo
        bcc ?done
        inc fx_hi
?done   rts
?drum   ldx m_drum
        beq ?silent
        dec m_drum
        lda m_dtype
        cmp #2
        beq ?clap
        lda kick_f-1,x
        sta AUDF4
        lda kick_c-1,x
        sta AUDC4
        rts
?clap   lda clap_f-1,x
        sta AUDF4
        lda clap_c-1,x
        sta AUDC4
        rts
?silent sta AUDC4
        rts
.endp
row_speed dta 61,68             ; 12 and 13.3 rows a second
kick_f  dta 255,240,180,120
kick_c  dta $A3,$A7,$AA,$8A     ; read backwards
clap_f  dta 9,7,5,4
clap_c  dta $82,$84,$87,$88

.proc next_row
        lda m_row
        cmp m_rows
        bcc ?row
        ldx m_order             ; next pattern
        lda m_song
        cmp #2
        beq ?boss
        lda song_caves+2,x
        bne ?caves
        tax
?caves  lda song_caves,x
        sta m_pat
        lda song_caves+1,x
        sta m_pat+1
        lda song_caves+2,x
        jmp ?set
?boss   lda song_boss+2,x
        bne ?boss2
        tax
?boss2  lda song_boss,x
        sta m_pat
        lda song_boss+1,x
        sta m_pat+1
        lda song_boss+2,x
?set    sta m_rows
        inx
        inx
        inx
        stx m_order
        lda #0
        sta m_row
?row    lda m_pat
        sta vp
        lda m_pat+1
        sta vp+1
        lda m_row
        inc m_row
        asl
        tay
        lda (vp),y
        sta v0
        and #$1F
        beq ?nolead
        tax
        dex
        beq ?leadoff
        lda lead_note+1,x
        sta AUDF3
        lda #7
        sta m_lead
        bne ?nolead
?leadoff
        stx m_lead
?nolead iny
        lda (vp),y
        beq ?nobass
        tax
        dex
        beq ?bassoff
        lda bass_note_lo+1,x
        sta AUDF1
        lda bass_note_hi+1,x
        sta AUDF2
        lda #5
        sta m_bass
        bne ?nobass
?bassoff
        stx m_bass
?nobass lda v0
        bmi ?kick
        and #$40
        beq ?done
        lda #2
        bne ?hit
?kick   lda #1
?hit    sta m_dtype
        lda #4
        sta m_drum
?done   rts
.endp
m_pat   dta a(0)
