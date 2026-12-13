; Barracks common room. Nothing here consumes gold, turns or encounter RNG.
.local tavern
.proc open
redraw  jsr draw
release mva #0 neutral
quiet   jsr wait_frame
        jsr release_ui.input
        bne release
        inc neutral
        lda neutral
        cmp #2
        bcc quiet
press   jsr wait_frame
        jsr release_ui.input
        beq press
        cmp #1
        beq previous
        cmp #3
        bne leave
        inc index
        lda index
        cmp #COUNT
        bcc turn
        mva #0 index
        beq turn
previous
        lda index
        bne dec_index
        mva #COUNT index
dec_index
        dec index
turn    lda #SFX_CLICK
        jsr sfx.play
        jmp redraw
leave   lda #SFX_BACK
        jsr sfx.play
        ; Swallow the exit press so Down cannot select Back on return.
        mva #0 neutral
finish  jsr wait_frame
        jsr release_ui.input
        beq released
        mva #0 neutral
        beq finish
released
        inc neutral
        lda neutral
        cmp #2
        bcc finish
        mva #$ff key_temp
        sta CH
        rts
.endp

.proc draw
        mva back_bank render_bank
        jsr copy_background_cache
        rect 10,24,300,152,2
        rect 11,25,298,150,1
        rect 14,47,292,104,7
        rect 16,49,60,100,1
        labeltext 22,33,title
        lda index
        clc
        adc #49
        sta number
        labeltext 226,33,counter
        labeltext 25,160,keys
        jsr tankard
        ldx index
        mva stories_lo,x text_src
        mva stories_hi,x text_src+1
        mva #57 text_y
line    mwa #84 text_x
        jsr draw_text
        sec
        lda text_src
        adc text_index
        sta text_src
        bcc same
        inc text_src+1
same    clc
        lda text_y
        adc #11
        sta text_y
        ldy #0
        lda (text_src),y
        bne line
        jsr wait_blit
        jmp present_back_buffer
.endp

; Hand-drawn sign, 16 by 16 pixels at 3x scale.
.proc tankard
        mva #0 pixel
        sta calc_x+1
        mwa #3 fr_w
        mva #3 fr_h
        mva #75 calc_y
row     mva #22 calc_x
next    ldx pixel
        lda art,x
        cmp #46
        beq clear
        tax
        lda colors-48,x
        sta fr_col
        jsr fill_rect
clear   clc
        lda calc_x
        adc #3
        sta calc_x
        inc pixel
        beq done
        lda pixel
        and #15
        bne next
        clc
        lda calc_y
        adc #3
        sta calc_y
        bne row
done    rts
colors  dta 50,40,116,105,186,125,3,33,4,2
art     dta c'......66.....9..'
        dta c'...6666666..999.'
        dta c'..666676666..9..'
        dta c'.66666666676....'
        dta c'.767766777770...'
        dta c'.06555655444000.'
        dta c'.068886888887780'
        dta c'.064436433310.70'
        dta c'.054434434310.80'
        dta c'.054434434310780'
        dta c'.05443443431880.'
        dta c'.0777777888800..'
        dta c'.012222211110...'
        dta c'..0000000000....'
        dta c'2222222222222222'
        dta c'1111001111110111'
.endp
index   dta 0
neutral dta 0
pixel   dta 0
button  dta c'TAVERN - HEAR RUMORS',0
title   dta c'THE CROOKED CROWN',0
counter dta c'RUMOR '
number  dta c'1/6',0
keys    dta c'UP: PREV   FIRE: NEXT   DOWN OR ESC: BACK',0
stories_lo dta <arena,<nymph,<archer,<chapel,<ogre,<painter
COUNT = *-stories_lo
stories_hi dta >arena,>nymph,>archer,>chapel,>ogre,>painter

; Up to eight 36-column lines per tale. An extra zero ends each page.
arena   dta c'THE PRINCE PUT UP TWO NOTICES.',0
        dta c'OUT IN THE WILDS: VILLAINS!',0
        dta c'FIGHT ONE ON ONE FOR GOLD AND',0
        dta c'GLORY IN THE CITY ARENA!',0
        dta c'IN TOWN: SOLDIERS! BRING YOUR',0
        dta c'WHOLE SQUAD AND PRACTICE ON',0
        dta c'ONE MONSTER AT A TIME.',0
        dta c'CLEVER LAD, OUR PRINCE. EH?',0,0
nymph   dta c'YOU KNOW THE NYMPH OUR PRINCE',0
        dta c'FELL IN LOVE WITH? WORD IS, SHE',0
        dta c'AND THAT EVIL NYMPH FROM THE',0
        dta c'DARK FOREST ARE MORE THAN JUST',0
        dta c'FRIENDS, IF YOU CATCH MY DRIFT.',0
        dta c' ',0
        dta c'SHH! KEEP YOUR VOICE DOWN.',0
        dta c'THAT IS HER COUSIN AT THE BAR.',0,0
archer  dta c'A HUNTER BET A SKELETON TEN GOLD',0
        dta c'HE COULD STOP IT WITH ONE ARROW.',0
        dta c' ',0
        dta c'BEAUTIFUL SHOT. STRAIGHT THROUGH',0
        dta c'THE RIBCAGE.',0
        dta c' ',0
        dta c'THE SKELETON SPENT THE TEN GOLD',0
        dta c'RIGHT HERE AT THIS BAR.',0,0
chapel  dta c'I ASKED THE CHAPLAIN HOW HE',0
        dta c'FOUND ROOM FOR A FIFTH SOLDIER',0
        dta c'IN A TENT BUILT FOR THREE.',0
        dta c' ',0
        dta c'HE SAID IT TOOK TWO MIRACLES',0
        dta c'AND NINETY GOLD.',0,0
ogre    dta c'SEE THAT DENT IN THE FLOOR?',0
        dta c'AN OGRE SPENT A WHOLE TURN',0
        dta c'WINDING UP TO HIT OUR SCOUT.',0
        dta c' ',0
        dta c'THE SCOUT MOVED ONE STEP.',0
        dta c'THE FLOOR DID NOT.',0,0
painter dta c'THE PAINTER LEFT EIGHT WORKS',0
        dta c'BEHIND. YOU FOUND SEVEN?',0
        dta c' ',0
        dta c'TRY THE DARK FOREST A FOURTH',0
        dta c'TIME. AND IF YOU FIND MY BOOTS',0
        dta c'WHILE YOU ARE THERE, WE CAN',0
        dta c'CALL YOUR TAB EVEN.',0,0
.endl
