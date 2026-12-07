; Sound effects on POKEY channels 1 and 2, stepped by the NMI (50 Hz).
; An effect is a list of (AUDF, AUDC) pairs, one per frame, ended by 0,0.
; A new effect takes the channel that is free, else the one closest to
; its end.

snd_p0  dta 0,0                 ; pointer per channel (0 = silent)
snd_p1  dta 0,0
snd_left dta 0,0                ; frames left (for stealing)

; play effect A (index into sfx_lo/hi)
snd_play
        tax
        lda sfx_lo,x
        pha
        lda sfx_hi,x
        pha
        lda sfx_n,x
        sta t7
        ; channel: a free one, else the one with fewer frames left
        ldy #0
        lda snd_p0+1
        beq snd_play_c
        ldy #1
        lda snd_p1+1
        beq snd_play_c
        ldy #0
        lda snd_left
        cmp snd_left+1
        bcc snd_play_c
        ldy #1
snd_play_c
        ; (the NMI only reads a pointer whose high byte is not 0: write it last)
        tya
        asl
        tax
        lda #0
        sta snd_p0+1,x
        lda t7
        sta snd_left,y
        pla
        sta t7
        pla
        sta snd_p0,x
        lda t7
        sta snd_p0+1,x
        rts

; NMI: next step of each channel
snd_tick
        ldx #0
        jsr snd_tick_ch
        ldx #2
snd_tick_ch
        lda snd_p0,x
        sta snd_ptr
        lda snd_p0+1,x
        sta snd_ptr+1
        beq snd_tick_off
        ldy #0
        lda (snd_ptr),y
        iny
        ora (snd_ptr),y
        beq snd_tick_end
        dey
        lda (snd_ptr),y
        sta AUDF1,x
        iny
        lda (snd_ptr),y
        sta AUDC1,x
        clc
        lda snd_ptr
        adc #2
        sta snd_p0,x
        lda snd_ptr+1
        adc #0
        sta snd_p0+1,x
        txa
        lsr
        tay
        lda snd_left,y
        beq snd_tick_x
        sec
        sbc #1
        sta snd_left,y
snd_tick_x
        rts
snd_tick_end
        lda #0
        sta snd_p0,x
        sta snd_p0+1,x
snd_tick_off
        lda #0
        sta AUDC1,x
        txa
        lsr
        tay
        lda #0
        sta snd_left,y
        rts

; ---------------------------------------------------------------- effects
SFX_PICKUP = 0
SFX_SAVE = 1
SFX_TRIGGER = 2
SFX_LIFT = 3
SFX_FLIP = 4
SFX_CLAWS = 5
SFX_EDIE = 6
SFX_HURT = 7
SFX_SHOT = 8
SFX_LAND = 9
SFX_ROPE = 10
SFX_FIRE = 11
SFX_EXPLODE = 12
SFX_SHOTGUN = 13

snd_pickup lda #SFX_PICKUP
        jmp snd_play
snd_save lda #SFX_SAVE
        jmp snd_play
snd_trigger lda #SFX_TRIGGER
        jmp snd_play
snd_lift lda #SFX_LIFT
        jmp snd_play
snd_spider_flip lda #SFX_FLIP
        jmp snd_play
snd_claws lda #SFX_CLAWS
        jmp snd_play
snd_enemy_die lda #SFX_EDIE
        jmp snd_play
snd_hurt lda #SFX_HURT
        jmp snd_play
snd_shot lda hweapon
        bne snd_shot_s
        lda #SFX_SHOT
        jmp snd_play
snd_shot_s lda #SFX_SHOTGUN
        jmp snd_play
snd_land lda #SFX_LAND
        jmp snd_play
snd_rope lda #SFX_ROPE
        jmp snd_play
snd_fire lda #SFX_FIRE
        jmp snd_play
snd_explode lda #SFX_EXPLODE
        jmp snd_play

sfx_lo  dta <fx_pickup,<fx_save,<fx_trigger,<fx_lift,<fx_flip,<fx_claws
        dta <fx_edie,<fx_hurt,<fx_shot,<fx_land,<fx_rope,<fx_fire,<fx_explode
        dta <fx_shotgun
sfx_hi  dta >fx_pickup,>fx_save,>fx_trigger,>fx_lift,>fx_flip,>fx_claws
        dta >fx_edie,>fx_hurt,>fx_shot,>fx_land,>fx_rope,>fx_fire,>fx_explode
        dta >fx_shotgun
sfx_n   dta 10,24,4,16,8,8,14,10,8,4,5,20,40,14

; pure tones: AUDC $Ax (volume x); noise: $8x / $0x
fx_pickup  dta 60,$a8,60,$a8,45,$a8,45,$a8,34,$a8,34,$a6,30,$a6,30,$a4,30,$a2,0,0
fx_save    dta 120,$a6,120,$a6,100,$a6,100,$a6,80,$a8,80,$a8,60,$a8,60,$a8
           dta 50,$a8,50,$a6,40,$a6,40,$a4,40,$a2,0,0
fx_trigger dta 20,$88,40,$86,20,$84,0,0
fx_lift    dta 200,$46,200,$46,190,$46,190,$46,180,$44,180,$44,170,$44,170,$44
           dta 160,$42,160,$42,0,0
fx_flip    dta 80,$88,90,$86,100,$84,110,$82,0,0
fx_claws   dta 10,$86,30,$84,10,$86,30,$84,10,$82,0,0
fx_edie    dta 100,$a8,120,$a8,140,$a7,160,$a6,180,$a5,200,$a4,220,$a3
           dta 240,$a2,0,0
fx_hurt    dta 200,$ca,180,$ca,200,$c8,220,$c6,240,$c4,0,0
fx_shot    dta 2,$8f,5,$8c,10,$89,20,$86,30,$83,40,$81,0,0
fx_shotgun dta 3,$8f,4,$8f,8,$8d,14,$8b,20,$89,30,$87,40,$85,60,$83
           dta 80,$82,0,0
fx_land    dta 100,$84,140,$82,0,0
fx_rope    dta 40,$a4,50,$a3,60,$a2,0,0
fx_fire    dta 30,$82,25,$84,30,$85,22,$84,35,$83,28,$84,40,$83,30,$82
           dta 36,$82,30,$81,0,0
fx_explode dta 50,$8f,60,$8f,80,$8e,100,$8e,120,$8d,140,$8c,160,$8b
           dta 180,$8a,200,$89,220,$88,240,$87,255,$86,255,$85,255,$84
           dta 255,$83,255,$82,255,$81,0,0
