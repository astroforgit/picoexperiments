; Stock XL/XE. Calculate severity before adding it to the old reading.
        icl 'navigator.asm'
impact  lda #$ff
        sta lastpart
        lda level
        beq nohit
        lda speed
        cmp #24
        bcc nohit
; Only actual component failures can wreck a truck. Amateur forgives
; moderate contact even when the obstacle halves the vehicle speed.
        ldx level
        cpx #1
        bne soft
        cmp #36
        bcc nohit
; Use the obstacle lane and distance, independent of the player's rank.
        .ifdef xe
soft    ldy #5
        jmp xecall
        .else
soft    lda lane
        lsr
        lsr
        lsr
        lsr
        clc
        adc segment
        adc course
which   cmp #6
        bcc breakit
        sbc #6
        bcs which
breakit tax
        .endif
        stx lastpart
wear    lda level
        beq nohit
        clc
        adc weakness
        ldy truck
        sec
        sbc armor,y
        bcc minor
        bne severity
minor   lda #1
severity clc
        adc damage,x
        cmp #9
        bcc savewear
        lda #9
        sta critical
        cmp damage,x
        beq nohit
        inc wreck
savewear sta damage,x
        jmp tune
nohit rts

; At most 32 base + 8 high-speed + 4 heavy load per 16-section leg.
; Even the smallest tank can reach a checkpoint from full.
consume ldx truck
        lda drain,x
        ldy segment
        sty loss
        ldy speed
        cpy #57
        bcc loadcost
        lsr loss
        adc #0
loadcost ldy mass
        cpy #30
        bcc burn
        tay
        lda segment
        and #3
        bne light
        iny
light   tya
burn    sta loss
        lda fuel
        sec
        sbc loss
        bcs gotfuel
        lda #0
gotfuel sta fuel
        rts
; Use a carried can only on empty, outside the free checkpoints.
reserve lda items+12
        jeq fieldstop
        dec items+12
        lda fullfuel
        sta fuel
        lda #2
        jsr delay
        lda #75
        sta canflash
        rts
