; ---------------------------------------------------------------------------
; Title picture and the screens between the levels.
; Title: ANTIC mode E, own colours for every line, a rainbow that moves through the logo.
; Between the levels: large letters swing on a sine wave through a rainbow, Romek below them.
; ---------------------------------------------------------------------------

; zero page, only used outside the level
wdp  = $a0              ; destination of a letter
wsp  = $a2              ; source of a letter

TITLE_LINES = 148
TITLE_ROM   = $d800     ; the title waits under the ROM: 24 pages picture, 4 pages colours
TITLE_COL   = $5a00     ; colours while the title is visible: COLPF0-2, COLBK
TITLE_SRC   = $4a00     ; the same without effects
TITLE_HALF  = 74
FONT_ROM    = $f400     ; 42 letters of 2x16 bytes, then the story
FONT_BIG    = $6000     ; letters while a wave is prepared
STORY       = $5800     ; pages of the story while it is told
RAINBOW     = $8e00     ; 128 bytes, the second half repeats the first
WAVE_BUF    = $4000     ; prepared letters: for each of 16 lines 20 left bytes, then 20 right bytes
WAVE_MAP    = $5000     ; 48 lines of 40 bytes
DLIST_WAVE  = $8d00
DLIST_STORY = $8d80
WAVE_LINES  = 48
STORY_LINES = 8
WAVE_END    = 61        ; VCOUNT just below the letters
WAVE_BEGIN  = 34        ;   just above them
HERO_FLOOR  = 133
HERO_MIDDLE = 123
HERO_STORY  = 0+8+16+48+8+STORY_LINES*11+24-19

        org $7400

; ---- colours --------------------------------------------------------------
; PAL colour in A -> the same colour on this machine: on NTSC the hues are one step further
Hue
        pha
        lda $d014
        and #$0e
        beq hue_pal
        pla
        cmp #$10
        bcc hue_end             ; grey
        adc #$0f                ; carry is set
        bcc hue_end
        ora #$10                ; hue 15 is followed by hue 1
hue_end rts
hue_pal pla
        rts

MakeRainbow
        ldx #63
mr_next txa
        lsr @
        lsr @
        tay
        lda rainbow_hue,y
        jsr Hue
        sta RAINBOW,x
        sta RAINBOW+64,x
        dex
        bpl mr_next
        rts
rainbow_hue dta $ea,$fa,$1a,$2a,$3a,$4a,$5a,$6a,$7a,$8a,$9a,$aa,$ba,$ca,$da,$ec

TextColours                     ; COLOR0-3 of all texts, COLBK
        ldx #4
tc_next lda text_palette,x
        jsr Hue
        sta COLOR0,x
        dex
        bpl tc_next
        rts
text_palette dta $ec,$8c,$ca,$0e,$00

; ---- title ----------------------------------------------------------------
SetTitleDisplay
        lda #0
        sta SDMCTL
        jsr WaitFrame
        lda #>TITLE_ROM
        sta wsp+1
        ldy #0                  ; the display list cannot cross a 4 KB border
st_part tya
        pha
        lda st_target,y
        sta wdp+1
        ldx st_pages,y
        jsr RomCopy
        pla
        tay
        iny
        cpy #4
        bne st_part
        ldx #0
st_hue  lda TITLE_SRC,x         ; 0 is the mark for the rainbow
        beq st_logo
        jsr Hue
        sta TITLE_SRC,x
st_logo
        .rept 3,#
        lda TITLE_SRC+$100*[#+1],x
        jsr Hue
        sta TITLE_SRC+$100*[#+1],x
        .endr
        lda #0
        sta TITLE_COL,x
        sta TITLE_COL+$100,x
        sta TITLE_COL+$200,x
        sta TITLE_COL+$300,x
        inx
        cpx #TITLE_LINES
        bne st_hue
        jsr TextColours
        lda #0
        sta title_open
        sta title_shine
        sta hero_push
        sta hero_bump
        sta hero_hide
        sta slide_left
        jsr BrownHero
        lda #1
        sta level_won           ; he dances
        jsr PointAtMenu
        lda #82
        sta hero_x
        mwa #TitleDli VDSLST
        mwa #DLIST_TITLE SDLSTL
        lda #$3a
        sta SDMCTL
        rts
st_target dta $40,$50,$60,>TITLE_SRC
st_pages  dta 10,10,4,4

BrownHero                       ; sprites on a text screen
        ldx #3
bh_next lda palette,x
        jsr Hue
        sta PCOLR0,x
        dex
        bpl bh_next
        lda #0
        sta hero_type
        lda #1
        sta GPRIOR
        lda #>PM_BASE
        sta $d407
        lda #2
        sta $d01d
        sta hero_show
        rts

PointAtMenu                     ; Romek stands beside the chosen line
        inc hero_lock
        ldx title_choice
        lda menu_line,x
        sta hero_line
        sta hero_clear
        dec hero_lock
        rts
menu_line dta 175,194

; The picture opens from the middle, then the rainbow moves and sometimes a light runs down.
AnimateTitle
        inc title_time
        ldx title_open
        cpx #TITLE_HALF
        bcs at_open
        lda #3
        sta title_count
at_wide txa
        clc
        adc #TITLE_HALF
        tax
        jsr TitleLine           ; line 74+n
        lda #TITLE_HALF-1
        sec
        sbc title_open
        tax
        jsr TitleLine           ; line 73-n
        inc title_open
        ldx title_open
        cpx #TITLE_HALF
        bcs at_open
        dec title_count
        bne at_wide
        rts
at_open lda title_time          ; one effect per frame: the picture leaves little time on NTSC
        lsr @
        bcs at_sweep
        and #63
        tay
        ldx #63
at_line lda TITLE_SRC,x
        bne at_next
        lda RAINBOW,y
        sta TITLE_COL,x
at_next iny
        dex
        bpl at_line
        rts
at_sweep
        inc title_shine         ; a light runs down every ten seconds
        lda title_shine
        cmp #TITLE_LINES/3+6
        bcs at_done
        sta title_count
        asl @
        adc title_count         ; three lines per frame
        sta title_count
        ldy #3
at_dark sec                     ; the lines behind the light
        sbc #13
        bcs at_restore
        lda title_count
        jmp at_light
at_restore
        tax
        cpx #TITLE_LINES
        bcs at_skip
        jsr TitleLine
at_skip inc title_count
        lda title_count
        dey
        bne at_dark
at_light
        lda title_count
        sec
        sbc #3
        tax
        ldy #10
at_bright
        cpx #TITLE_LINES
        bcs at_no_line
        lda TITLE_SRC,x
        beq at_b1
        jsr Brighter
        sta TITLE_COL,x
at_b1   lda TITLE_SRC+$100,x
        jsr Brighter
        sta TITLE_COL+$100,x
        lda TITLE_SRC+$200,x
        jsr Brighter
        sta TITLE_COL+$200,x
at_no_line
        dex
        dey
        bne at_bright
at_done rts

Brighter
        cmp #2
        bcc br_done             ; black stays black
        sta wdp
        and #$0f
        cmp #$0b
        bcs br_white
        lda wdp
        adc #4
        rts
br_white
        lda wdp
        ora #$0e
br_done rts

TitleLine                       ; line X in its normal colours
        .rept 4,#
        lda TITLE_SRC+$100*#,x
        sta TITLE_COL+$100*#,x
        .endr
        rts

TitleDli
        pha
        txa
        pha
        tya
        pha
        ldx #0
td_line lda TITLE_COL+$300,x
        ldy TITLE_COL,x
        sta WSYNC
        sta $d01a
        sty $d016
        lda TITLE_COL+$100,x
        sta $d017
        lda TITLE_COL+$200,x
        sta $d018
        inx
        cpx #TITLE_LINES
        bne td_line
        lda title_time
        lsr @
        and #63
        tay
        sta WSYNC
        lda #0
        sta $d01a
        lda COLOR3
        sta $d019
        ldx #40                 ; the two lines of the menu
td_menu lda RAINBOW,y
        sta WSYNC
        sta $d018
        iny
        dex
        bne td_menu
        sta WSYNC
        ldy #$08                ; the credit: grey on black
        sty $d017
        stx $d018
        jmp dli_ret
dli_end lda COLOR0
        sta $d016
        lda COLOR0+1
        sta $d017
        lda COLOR0+2
        sta $d018
dli_ret pla
        tay
        pla
        tax
        pla
        rti

; ---- letters on a wave ----------------------------------------------------
; str_ptr = text for the wave.  The caller prints the other lines after this.
WaveScreen
        jsr HideHero
        lda #0
        sta SDMCTL
        jsr WaitFrame
        lda #>FONT_ROM
        sta wsp+1
        lda #>FONT_BIG
        sta wdp+1
        ldx #6
        jsr RomCopy
        jsr ClearTextScreen
        mwa #WAVE_MAP dest_ptr
        ldx #8
        jsr ClearGamePages
        mwa #WAVE_BUF dest_ptr
        ldx #4
        jsr ClearGamePages

        lda #0
        sta wave_len
ws_char ldy wave_len
        lda (str_ptr),y
        beq ws_end
        ldx #41
ws_find cmp big_letters,x
        beq ws_found
        dex
        bpl ws_find
        bmi ws_next             ; a space
ws_found
        txa                     ; 32 bytes for each letter
        lsr @
        lsr @
        lsr @
        ora #>FONT_BIG
        sta wsp+1
        txa
        :5 asl @
        sta wsp
        lda wave_len
        sta wdp
        lda #>WAVE_BUF
        sta wdp+1
        ldy #0
ws_copy lda (wsp),y
        ldx #0
        sta (wdp,x)
        lda wdp
        clc
        adc #20
        sta wdp
        bcc ws_same
        inc wdp+1
ws_same iny
        cpy #32
        bne ws_copy
ws_next inc wave_len
        bne ws_char
ws_end
        lda #20
        sec
        sbc wave_len
        sta wave_left           ; bytes left of the text: it stands in the middle
        lda #0
        sta wave_shown
        sta wave_char
        sta wave_time

        jsr TextColours
        jsr BrownHero
        lda #0
        sta hero_push
        sta hero_bump
        sta hero_hide
        sta idle_lo
        sta idle_hi
        sta slide_left
        sta wave_story
        lda #3
        sta hero_dir
        sta hero_clear
        lda #HERO_FLOOR
        sta hero_line
        lda #15
        ldx level_won
        beq ws_walk
        lda #HERO_MIDDLE        ; he is already there and dances
ws_walk sta hero_x
        mwa #WaveDli VDSLST
        mwa #DLIST_WAVE SDLSTL
        lda #$3a
        sta SDMCTL
        rts

; Runs the wave until FIRE, SPACE or START
WaveWait
        lda #0
        sta wave_armed
ww_loop jsr WaveFrame
        lda wave_story
        beq ww_poll
        jsr TypeStory
ww_poll lda wave_armed
        bne ww_press
        lda STRIG0              ; first everything must be released
        beq ww_loop
        lda CONSOL
        lsr @
        bcc ww_loop
        lda SKSTAT
        and #4
        beq ww_loop
        lda #$ff
        sta CH
        sta wave_armed
        bne ww_loop
ww_press
        lda CH
        cmp #$ff
        beq ww_joystick
        ldx #$ff
        stx CH
        and #$3f
        cmp #$21
        beq ww_done
ww_joystick
        lda STRIG0
        beq ww_done
        lda CONSOL
        lsr @
        bcs ww_loop
ww_done jmp wf_got

WaveFrame
        lda #0
        sta ATRACT
wv_beam lda VCOUNT              ; the beam has just left the letters
        cmp #WAVE_END
        bne wv_beam
wv_off  lda VCOUNT
        cmp #WAVE_END
        beq wv_off
        inc wave_time
        lda wave_story
        bne wv_grow
        lda wave_time           ; "FIRE" breathes
        lsr @
        lsr @
        and #7
        tax
        lda wave_pulse,x
        jsr Hue
        sta COLOR0+2
wv_grow lda wave_time           ; one more letter every third frame
        and #3
        bne wv_hero
        lda wave_shown
        cmp wave_len
        bcs wv_hero
        inc wave_shown
wv_hero lda slide_left          ; he walks to the middle
        bne wv_letters
        lda hero_x
        cmp #HERO_MIDDLE
        bcs wv_letters
        lda #4
        sta hero_walk
        inc hero_steps
        lda #SLIDE
        sta slide_left

wv_letters
        lda wave_char
        cmp wave_shown
        bcc wv_draw
        lda #0                  ; all letters are ready
        sta wave_char
        rts
wv_draw jsr DrawLetter
        inc wave_char
        lda VCOUNT              ; not while the beam is there: the rest follows in the next frame
        cmp #WAVE_BEGIN-6
        bcc wv_letters
        cmp #WAVE_END
        bcs wv_letters
        rts

DrawLetter
        lda wave_char
        asl @
        asl @
        adc wave_char           ; 5 steps of the wave from letter to letter
        sta wdp
        lda wave_time
        sec
        sbc wdp
        and #63
        tay
        lda wave_sine,y
        tay
        lda wave_char
        asl @
        adc wave_left
        adc wave_lo,y
        sta wdp
        lda wave_hi,y
        adc #>WAVE_MAP
        sta wdp+1
        ldx wave_char
        jmp CopyLetter

WaveDli
        pha
        txa
        pha
        tya
        pha
        lda VCOUNT
        cmp #WAVE_END
        bcs wd_floor
        lda #$0e                ; edge and shadow of the letters
        sta $d017
        lda wave_shadow
        sta $d018
        lda wave_time
        lsr @
        and #63
        tay
        ldx #WAVE_LINES
wd_line lda RAINBOW,y
        sta WSYNC
        sta $d016
        iny
        dex
        bne wd_line
        sta WSYNC
        jmp dli_end
wd_floor
        ldx #15
wd_stripe
        lda floor_colour,x
        sta WSYNC
        nop                     ; until the right edge of the widest picture
        nop
        nop
        sta $d01a
        dex
        bpl wd_stripe
        jmp dli_end

        .align 64
wave_lo :24 dta l(40*#)
wave_hi :24 dta h(40*#)
wave_sine dta b(sin(12,11,64))
big_letters dta c'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789?!.:->'
wave_pulse dta $c6,$c8,$ca,$cc,$ce,$cc,$ca,$c8
floor_pal  dta $00,$10,$10,$12,$10,$12,$12,$12,$14,$12,$14,$14,$10,$ea,$ec,$ec      ; from below
floor_colour :16 dta 0
wave_shadow dta 0
wave_len   dta 0
wave_left  dta 0
wave_shown dta 0
wave_char  dta 0
wave_time  dta 0
wave_armed dta 0
wave_story dta 0
title_time dta 0
title_open dta 0
title_shine dta 0
title_count dta 0
story_page dta 0
story_row dta 0
story_col dta 0
story_text dta c'HISTORIA ROMKA',0
story_next dta c'FIRE - DALEJ',0
story_menu dta c'FIRE - MENU',0

; ---- the story: a page is typed letter by letter below the waving headline ----
ShowDescription
        lda #0
        sta story_page
        sta level_won
        mwa #story_text str_ptr
        jsr WaveScreen
        lda #>[FONT_ROM+$500]
        sta wsp+1
        lda #>STORY
        sta wdp+1
        ldx #7
        jsr RomCopy
        inc wave_story
        lda #0                  ; white letters on black
        sta COLOR0+2
        lda #$0c
        sta COLOR0+1
        lda #HERO_STORY
        sta hero_line
        mwa #DLIST_STORY SDLSTL
sd_page jsr ClearTextScreen
        lda #0
        sta story_row
        sta story_col
        ldx story_page
        lda story_lo,x
        sta wsp
        lda story_hi,x
        sta wsp+1
        cpx #STORY_PAGES-1
        beq sd_last_page
        mwa #story_next str_ptr
        jmp sd_foot
sd_last_page
        mwa #story_menu str_ptr
sd_foot lda #4
        ldx #16                 ; behind the eight lines of 40 letters
        ldy #0
        jsr PrintAt
        jsr WaveWait
        lda story_row           ; the first FIRE shows the whole page
        bmi sd_next
sd_all  jsr TypeStory
        lda story_row
        bpl sd_all
        jsr WaveWait
sd_next inc story_page
        lda story_page
        cmp #STORY_PAGES
        bcc sd_page
        rts

TypeStory                       ; one letter, wsp = the text
        ldx story_row
        bmi ts_done
        ldy #0
        lda (wsp),y
        inc wsp
        bne ts_same
        inc wsp+1
ts_same cmp #$fe
        beq ts_line
        bcs ts_end
        pha
        lda story_col
        clc
        adc wave_lo,x
        sta wdp
        lda wave_hi,x
        adc #>SCREEN
        sta wdp+1
        pla
        iny
        sta (wdp),y
        inc story_col
ts_done rts
ts_line lda #0
        sta story_col
        inc story_row
        rts
ts_end  lda #$ff
        sta story_row
        rts

; The letters of the system and 18 Polish ones as characters 64-81
TextFont
        ldx #0
tf_copy
        .rept 4,#
        lda $e000+$100*#,x
        sta CHARSET+$100*#,x
        .endr
        inx
        bne tf_copy
        stx wsp                 ; x = number of the letter
        mwa #[CHARSET+64*8] wdp
tf_next ldx wsp
        lda polish_base,x
        sta math_temp
        lda #0
        asl math_temp
        rol @
        asl math_temp
        rol @
        asl math_temp
        rol @
        adc #>CHARSET
        sta tf_from+2
        lda math_temp
        sta tf_from+1
        ldy #7
tf_from lda CHARSET,y
        sta (wdp),y
        dey
        bpl tf_from
        ldy polish_line,x
        lda (wdp),y
        ora polish_bits,x
        sta (wdp),y
        cpx #3                  ; the stroke of the l goes over two lines
        beq tf_stroke
        cpx #12
        bne tf_step
tf_stroke
        iny
        lda (wdp),y
        ora #$70
        sta (wdp),y
tf_step lda wdp
        clc
        adc #8
        sta wdp
        inc wsp
        lda wsp
        cmp #18
        bne tf_next
        rts
;                 a c e l n o s z z  A C E L N O S Z Z, bits and line of the mark
polish_base dta c'acelnoszz',33,35,37,44,46,47,51,58,58
polish_line dta 7,1,7,3,1,1,1,1,0,7,0,7,3,0,0,0,0,0
polish_bits dta $06,$0c,$0c,$1e,$0c,$0c,$0c,$0c,$18,$06,$0c,$0c,$78,$0c,$0c,$0c,$0c,$18

InitScreens
        mwa #[PM_BASE+$400] dest_ptr
        ldx #4
        jsr ClearGamePages
        jsr TextFont
        jsr MakeRainbow
        ldx #15
is_next lda floor_pal,x
        jsr Hue
        sta floor_colour,x
        dex
        bpl is_next
        lda #$84
        jsr Hue
        sta wave_shadow
        rts

        .if * > $7c00
        .error "the screens run into the players"
        .endif

; One letter, X = its number, wdp = its first line: three empty lines, 16 lines, three empty lines.
; Six lines fit into one page of the index, then wdp moves on.
        org $8e80
CopyLetter
        .rept 22,#
        .if #<>0 .and #%6=0
        lda wdp
        clc
        adc #240
        sta wdp
        bcc *+4
        inc wdp+1
        .endif
        ldy #40*[#%6]
        .if #<3 .or #>18
        lda #0
        sta (wdp),y
        iny
        sta (wdp),y
        .else
        lda WAVE_BUF+40*[#-3],x
        sta (wdp),y
        iny
        lda WAVE_BUF+40*[#-3]+20,x
        sta (wdp),y
        .endif
        .endr
        rts

        org DLIST_WAVE
        dta $70,$70,$70,$70
        dta $47,a(SCREEN)               ; LEVEL 7
        dta $70,$f0
        dta $4e,a(WAVE_MAP)
        :WAVE_LINES-1 dta $0e
        dta $70,$70,$70,$f0             ; Romek
        dta $70,$70                     ; floor
        dta $70
        dta $46,a(SCREEN+20)
        dta $20,$06,$70,$06
        dta $41,a(DLIST_WAVE)

        org DLIST_STORY
        dta $70,$f0
        dta $4e,a(WAVE_MAP)
        :WAVE_LINES-1 dta $0e
        dta $70,$42,a(SCREEN)
        :STORY_LINES-1 dta $20,$02
        dta $20,$70,$70,$f0             ; Romek
        dta $70,$70                     ; floor
        dta $20,$46,a(SCREEN+320)
        dta $41,a(DLIST_STORY)
