; XE bank, drive-through edition. Only genuine 9/9 failures force service.
; IMPACT has already excluded Beginner and slow bumps.
xeimpact
        lda kind
        cmp #18
        beq rivalwear
        ldx #1                  ; rock or slow pothole: tyres
        lda surface
        cmp #2
        bne notrail
        ldx #2                  ; barrier: cooling
        bne hitpoints
notrail cmp #7
        bne hitpoints
        lda speed
        cmp #56
        bcc hitpoints
        ldx #5                  ; sharp driveline shock
hitpoints
        lda #1
        ldy speed
        cpy #50
        bcc protection
        adc #0                  ; carry set
        cpy #65
        bcc protection
        adc #0
; One step tougher per class, less wear with stronger armour.
protection
        clc
        adc level
        adc weakness
        ldy truck
        sec
        sbc armor,y
        bcc smallhit
        beq smallhit
        cmp #4
        bcc xerecord
        lda #3
        bne xerecord
smallhit lda #1
xerecord stx lastpart
        jmp severity

; Count only qualifying contacts. Glancing blows just cost momentum.
rivalwear
        lda level
        cmp #1
        bne skilled
        lda speed
        cmp #55
        bcc noextra
        ldy #3
        bne countcars
skilled lda speed
        cmp #44
        bcc noextra
        ldy #2
countcars inc sidehits
        cpy sidehits
        bne noextra
        lda #0
        sta sidehits
        tax                     ; engine
        lda #1
        bne xerecord
noextra rts

; Minor wear gets its own HUD timer. It must not grant crash immunity.
minorwear lda #24
        sta wearflash
        lda #1
        bne xerecord
deepmud lda level
        beq noextra
        lda speed
        cmp #50
        bcc noextra
        ldx #3                  ; fast entry into mud wets the electrics
        bne minorwear

; Tick once per displayed race frame. Use takeoff speed for landing load.
terrainwear
        lda wearflash
        beq checkair
        dec wearflash
checkair lda flight
        beq dirtwear
        dec flight
        bne noextra
        lda level
        beq noextra
        lda takeoff
        cmp #56
        bcc noextra
        inc hardjumps
        lda hardjumps
        and #1
        bne noextra
        ldx #1
        bne minorwear
dirtwear lda level
        beq cleanroad
        lda rough
        beq cleanroad
        lda speed
        cmp #16
        bcc cleanroad
        inc dirtframes
        lda dirtframes
        cmp #75                 ; three continuous seconds on the verge
        bcc noextra
        lda #0
        sta dirtframes
        lda dirtpart
        eor #4
        sta dirtpart
        tax                     ; alternate oil and engine
        jmp minorwear
cleanroad lda #0
        sta dirtframes
        rts
