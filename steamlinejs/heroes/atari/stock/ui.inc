start   cld
        mva #0 SDMCTL
        mva #$e0 CHBAS
        mva #0 $02c8
        ; GTIA PAL hue 1 is amber. NTSC needs hue 2 for similar contrast.
        lda $d014
        and #$0e
        beq pal_ink
        lda #$2c
        bne set_ink
pal_ink lda #$1a
set_ink sta $02c4
        mva #$0e COLOR1
        mva #$84 ink
        mva #0 $026f
        mva #$b0 page
        jsr new_city
        mva #1 intro
        jsr render
        mva #34 SDMCTL
main_loop
        jsr wait_frame
        mva #0 $4d
        lda intro
        beq play
        jsr title_keys
        jmp repaint
play    jsr poll_input
        jsr check_game_over
repaint lda dirty
        bne ?paint
        jsr battle.breathe
        jmp main_loop
?paint
        jsr render
        jmp main_loop
intro   dta 0
held    dta 0
.proc title_keys
        lda CH
        ldx #255
        stx CH
        cmp #$0c
        beq ?start
        cmp #$21
        beq ?start
        cmp #$3a
        beq ?change
        cmp #$3f
        beq ?prev
        lda STRIG0
        lsr
        bcc ?start
        lda PORTA
        and #15
        cmp held
        beq ?done
        sta held
        cmp #7
        beq ?change
        cmp #11
        bne ?done
?prev   inc difficulty
?change inc difficulty
        lda difficulty
        cmp #3
        bcc ?ok
        sbc #3
        sta difficulty
?ok     mva #1 dirty
?done   rts
?start  jsr new_city
        mva #0 intro
        mva #1 action_latched
        rts
.endp

.proc coins
        say 0 27 money
        at 0 33
        mwa gold number_value
        jmp number
.endp
.proc unitname
        tax
        pointer battle.type_name_lo battle.type_name_hi
        jmp print
.endp
.proc mark
        lda popup_choice
        clc
        adc #67
        tay
        lda #0
        jsr position
        ldy #1
        mva #30 (dst),y
        jmp highlight
.endp

.proc town
        lda intro
        bne ?title
        mva #$c4 ink
        lda #<city_art
        ldx #>city_art
        jsr background
        mva #0 slot
?house  ldx slot
        lda building_levels,x
        beq ?next
        clc
        adc type_base,x
        tay
        mva house_lo-1,y src
        mva house_hi-1,y src+1
        lda px,x
        ldy py,x
        jsr position
        lda #7
        ldx #24
        jsr sprite
?next   inc slot
        lda slot
        cmp #5
        bne ?house
        jmp ?normal
?title  say 0 10 title
        say 1 11 credit
        say 2 4 story
        say 3 4 quest
        at 5 10
        ldx difficulty
        pointer battle.difficulty_label_lo battle.difficulty_label_hi
        jsr print
        say 7 2 begin
        rts
?normal jsr coins
        ldx selected_plot
        cpx #6
        bcc ?plot
        cpx #11
        beq ?dock
        say 0 1 troops
        jmp ?info
?dock   lda #34
        ldy #45
        jsr position
        lda #5
        ldx #10
        jsr border
        say 0 1 dock
        jmp ?info
?plot   lda px,x
        ldy py,x
        jsr position
        ldx #22
        lda selected_plot
        cmp #5
        bne ?frame
        ldx #13
?frame  lda #6
        jsr border
        at 0 1
        ldx selected_plot
        cpx #5
        bne ?building
        say 0 1 gate
        jmp ?info
?building
        pointer building_name_lo building_name_hi
        jsr print
        say 0 16 level
        ldx selected_plot
        numx 0 19 building_levels
?info   lda popup_open
        jne shopping
        jmp army_strip
.endp

        icl 'army-strip.inc'

.proc troop_info
        sta slot
        at 1 2
        lda slot
        jsr unitname
        say 1 15 stats
        ldx slot
        numx 1 17 battle.type_hp
        ldx slot
        numx 1 25 battle.type_damage
        ldx slot
        numx 1 33 battle.type_range
        rts
.endp

.proc shopping
        jsr describe_selection
        lda target_index
        cmp #255
        beq ?skip
        jsr troop_info
?skip   say 3 3 build
        lda upgrade_available
        beq ?no
        at 3 29
        mwa upgrade_cost number_value
        jsr number
        jmp ?second
?no     say 3 28 locked
?second lda selected_plot
        cmp #3
        bne ?regular
        say 4 3 chapel
        jmp ?back
?regular cmp #6
        bcs ?dismiss
        say 4 3 s_recruit
        jmp ?price
?dismiss say 4 3 dismiss
?price  lda secondary_available
        beq ?locked
        at 4 29
        mwa secondary_cost number_value
        jsr number
        jmp ?back
?locked say 4 28 locked
?back   lda selected_plot
        bne ?three
        say 5 3 tavern.button
        say 6 3 back
        jmp ?notice
?three  say 5 3 back
?notice lda notice
        beq ?mark
        cmp #1
        bne ?bad
        say 7 2 poor
        jmp ?mark
?bad    say 7 2 unavailable
?mark   jmp mark
.endp

.proc world
        mva #$84 ink
        lda #<encounters_art
        ldx #>encounters_art
        jsr background
        ldx selected_location
        lda mx,x
        ldy my,x
        jsr position
        lda mw,x
        ldy mh,x
        sty height
        ldx height
        jsr border
        jsr coins
        at 0 1
        ldx selected_location
        pointer location_name_lo location_name_hi
        jsr print
        at 1 0
        ldx selected_location
        pointer location_desc_lo location_desc_hi
        jsr print
        at 2 0
        ldx selected_location
        pointer location_detail_lo location_detail_hi
        jsr print
        lda popup_open
        bne ?popup
        lda selected_location
        cmp #3
        beq ?return
        say 4 1 progress
        ldx selected_location
        lda location_region,x
        tax
        numx 4 7 region_wins
        ldx selected_location
        lda location_region,x
        tax
        numx 4 14 battle.wins_required
?return say 7 1 keys
        rts
?popup  jsr can_enter_battle
        bcc ?blocked
        say 3 3 combat
        jmp ?more
?blocked say 3 3 blocked
?more   say 4 3 back
        jsr can_duel
        bcc ?done
        say 5 3 dueltext
?done   jmp mark
mx      dta 1,15,29,3,24
my      dta 0,0,2,31,26
mw      dta 11,9,9,11,10
mh      dta 27,23,22,27,33
.endp
.proc fight
        ldx battle.region
        mva terrain_color,x ink
        jsr board
        jsr hints
        ldx #10
        jsr obstacle
        ldx #31
        jsr obstacle
        mva #0 slot
?unit   ldx slot
        lda battle.unit_hp,x
        beq ?next
        ldy battle.unit_type,x
        mva fighter_lo,y src
        mva fighter_hi,y src+1
        lda battle.animation_active
        beq ?attack
        cpx battle.animation_unit
        beq ?moving
?attack lda battle.attack_frame
        cmp #2
        bne ?standing
        lda battle.shot
        bne ?standing
        cpx battle.attacker_unit
        bne ?standing
?moving jmp ?next
?standing lda battle.unit_cell,x
        tax
        jsr locate
        jsr paint
        ldx slot
        lda battle.unit_cell,x
        tax
        jsr locate
        ldx slot
        ldy #1
        lda battle.unit_team,x
        beq ?ally
        lda #$55
        bne ?bar
?ally   lda #$aa
        cpx battle.selected_unit
        beq ?bar
        lda #$88
?bar    sta (dst),y
        iny
        sta (dst),y
        lda targets,x
        beq ?next
        ldy #0
        mva #$a5 (dst),y
        ldy #3
        mva #$5a (dst),y
?next   inc slot
        lda slot
        cmp battle.unit_count
        bcc ?unit
        lda battle.animation_active
        beq ?strike
        ldx battle.animation_unit
        jmp ?traveller
?strike
        lda battle.attack_frame
        cmp #2
        bne ?normal_cursor
        lda battle.shot
        bne ?arrow
        ldx battle.attacker_unit
?traveller ldy battle.unit_type,x
        mva fighter_lo,y src
        mva fighter_hi,y src+1
        jsr battle.moving
        jmp ?header
?arrow  jsr battle.projectile
        jmp ?header
?normal_cursor ldx battle.cursor_cell
        lda battle.attack_frame
        beq ?cursor
        ldx battle.defender_unit
        lda battle.unit_cell,x
        tax
?cursor cpx #42
        bcs ?header
        jsr locate
        lda battle.attack_frame
        beq ?outline
        ldx #10
?scan   ldy #0
?flash  lda (dst),y
        eor #$aa
        sta (dst),y
        iny
        cpy #4
        bne ?flash
        jsr advance
        dex
        bne ?scan
        ldx battle.defender_unit
        lda battle.unit_cell,x
        tax
        jsr locate
?outline jsr corners
?header say 1 1 reach_key
        at 0 1
        jsr battle.title_pointer
        jsr print
        say 0 26 round
        at 0 32
        lda battle.turn_number
        jsr small
        lda battle.game_state
        jeq ?normal
        cmp #1
        bne ?other
        lda battle.contract
        cmp #battle.FINAL_CONTRACT
        bne ?victory
        say 2 2 rescued
        say 3 2 finale
?victory say 5 2 won
        jmp ?reward
?other  cmp #2
        bne ?retreat
        say 5 2 lost
        jmp ?return
?retreat say 5 2 fled
?reward at 5 25
        mwa battle.reward number_value
        jsr number
?return say 7 2 resume
        rts
?normal lda popup_open
        beq ?hover
        say 3 3 skip
        say 4 3 retreat
        say 5 3 back
        jmp mark

; During a move the cursor already points at the destination. Follow the
; acting unit until the game commits its new position.
?hover  ldx battle.selected_unit
        stx slot
        lda battle.animation_active
        beq ?attacking
        mva battle.animation_unit slot
        jmp ?info
?attacking lda battle.attack_frame
        beq ?idle
        mva battle.attacker_unit slot
        jmp ?info
?idle   lda battle.cursor_cell
        cmp #42
        bcc ?cell
        bne ?flee
        say 5 1 skip
        jmp ?info
?flee   say 5 1 retreat
        jmp ?info
?cell   jsr battle.unit_at
        bcc ?action
        stx slot
        lda battle.unit_team,x
        bne ?action
        cpx battle.selected_unit
        beq ?info
        lda battle.unit_acted,x
        bne ?info
        say 5 1 select_unit
        jmp ?info
?action lda battle.cursor_cell
        jsr battle.action_at
        cmp #2
        bne ?dest
        say 5 1 strike
        jmp ?info
?dest   cmp #1
        bne ?far
        say 5 1 move
        jmp ?info
?far    say 5 1 far
?info   at 2 1
        ldx slot
        lda battle.unit_type,x
        jsr unitname
        ldx slot
        lda battle.unit_team,x
        beq ?ally_info
        say 2 31 enemy
        jmp ?numbers
?ally_info lda battle.unit_acted,x
        beq ?ready
        say 2 31 acted
        jmp ?numbers
?ready  cpx battle.selected_unit
        bne ?other_unit
        say 2 31 active
        jmp ?numbers
?other_unit say 2 31 ready
?numbers say 3 1 headings
        ldx slot
        at 4 1
        lda battle.unit_hp,x
        jsr pair
        ldx slot
        ldy battle.unit_type,x
        lda battle.type_hp,y
        jsr digit
        at 4 12
        ldy battle.unit_type,x
        lda battle.type_damage,y
        jsr digit
        at 4 22
        lda battle.unit_move_left,x
        jsr pair
        ldx slot
        ldy battle.unit_type,x
        lda battle.type_move,y
        jsr digit
        at 4 32
        ldy battle.unit_type,x
        lda battle.type_shoot_range,y
        jsr digit
        at 6 1
        lda battle.ability_event
        bne ?message
        at 5 1
        ldy #0
        lda (dst),y
        bne ?keys
?message
        ldx battle.ability_event
        pointer ability_lo ability_hi
        jsr print
?keys   say 7 1 battlekeys
        rts
pair    jsr digit
        iny
        mva #15 (dst),y
        inc dst
        bne ?carry
        inc dst+1
?carry   inc dst
        bne ?ok
        inc dst+1
?ok     rts
digit   clc
        adc #16
        ldy #0
        sta (dst),y
        rts
; The bevels extend across the seam between 20-line strips.
.proc board
        lda #0
        tay
        jsr position
        ldx #64
?repeat mwa #board_art src
        mva #20 rows
?row    ldy #39
?copy   lda (src),y
        sta (dst),y
        dey
        bpl ?copy
        jsr advance
        clc
        lda src
        adc #40
        sta src
        bcc ?same
        inc src+1
?same   dex
        beq ?done
        dec rows
        bne ?row
        jmp ?repeat
?done   rts
rows    dta 0
.endp

; Corner brackets leave the team stripe and both colors of a range visible.
.proc corners
        jsr edge
        jsr advance
        jsr sides
        clc
        lda dst
        adc #<280
        sta dst
        lda dst+1
        adc #>280
        sta dst+1
        jsr sides
        jsr advance
edge    ldy #0
        mva #$aa (dst),y
        ldy #3
        mva #$aa (dst),y
        rts
sides   ldy #0
        lda (dst),y
        and #$3f
        ora #$80
        sta (dst),y
        ldy #3
        lda (dst),y
        and #$fc
        ora #2
        sta (dst),y
        rts
.endp
terrain_color dta $b2,$72,$32,$82
targets :12 dta 0
.proc hints
        ldx #11
        lda #0
?clear  sta targets,x
        dex
        bpl ?clear
        lda battle.enemy_busy
        ora battle.animation_active
        ora battle.attack_frame
        ora battle.game_state
        ora popup_open
        bne ?done
        jsr battle.preview
        mva #41 slot
?cell   lda slot
        jsr battle.action_at
        cmp #2
        beq ?attack
        ldx slot
        asl
        ora battle.path_seen,x
        beq ?next
        tay
        mva tiles_lo-1,y src
        mva tiles_hi-1,y src+1
        ldy cy,x
        dey
        dey
        lda cx,x
        jsr position
        ldx #0
?row    ldy #0
?byte   lda (dst),y
        and hex_mask,x
        ora (src),y
        sta (dst),y
        inx
        iny
        cpy #4
        bne ?byte
        jsr advance
        clc
        lda src
        adc #4
        sta src
        bcc ?same
        inc src+1
?same   cpx #56
        bne ?row
        jmp ?next
?attack ldx battle.target_unit
        mva #1 targets,x
?next   dec slot
        bpl ?cell
?done   rts
tiles_lo dta <enemy_hex,<ally_hex,<both_hex
tiles_hi dta >enemy_hex,>ally_hex,>both_hex
.endp
obstacle
        jsr locate
        ldx battle.region
        mva obstacle_lo,x src
        mva obstacle_hi,x src+1
        jmp paint
obstacle_lo dta <pine,<pillar,<rock0,<pillar
obstacle_hi dta >pine,>pillar,>rock0,>pillar
paint   lda #4
        ldx #10
        jmp sprite
locate  lda cx,x
        ldy cy,x
        jmp position
.endp

.proc ending
        mva #$84 ink
        lda #<encounters_art
        ldx #>encounters_art
        jsr background
        say 2 12 defeat
        say 4 3 broke
        say 6 8 restart
        rts
.endp

; Modal text pages use the visible HUD until Fire is released and pressed again.
.proc clear_panel
        mva #0 icons
        jsr layout
        at 0 0
        ldy #0
        lda #0
?loop   sta (dst),y
        iny
        bne ?loop
        inc dst+1
        ldy #63
?end    sta (dst),y
        dey
        bpl ?end
        rts
.endp
.proc dismiss_panel
        mva #255 CH
?up     jsr wait_frame
        lda STRIG0
        beq ?up
?down   jsr wait_frame
        lda CH
        cmp #255
        bne ?done
        lda STRIG0
        beq ?done
        lda CONSOL
        and #2
        bne ?down
?done   mva #255 CH
        mva #1 dirty
        rts
.endp
.local tavern
.proc open
        jsr clear_panel
        ldx index
        pointer stories_lo stories_hi
        inc index
        lda index
        cmp #COUNT
        bcc ?first
        mva #0 index
?first  at 0 2
?line   jsr print
        tya
        sec
        adc text_src
        sta text_src
        bcc ?same
        inc text_src+1
?same   jsr advance
        ldy #0
        lda (text_src),y
        bne ?line
        jmp dismiss_panel
.endp
.endl
.local gallery
new_game
skip_disabled
record_win
        rts
open    jsr clear_panel
        say 1 3 chapel
        say 3 3 extra
        say 4 3 discount
        say 7 3 back
        jmp dismiss_panel
.endl
        icl 'checkpoint.inc'
