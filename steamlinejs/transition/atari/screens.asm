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
TITLE_COL   = $6400     ; colours while the title is visible: COLPF0-2, COLBK
FONT_BIG    = $7000     ; 42 letters of 2x16 bytes
RAINBOW     = $8600     ; 128 bytes, the second half repeats the first
WAVE_BUF    = $4000     ; prepared letters: for each of 16 lines 20 left bytes, then 20 right bytes
WAVE_MAP    = $5000     ; 48 lines of 40 bytes
DLIST_WAVE  = $8820
WAVE_LINES  = 48
WAVE_END    = 61        ; VCOUNT just below the letters
WAVE_BEGIN  = 34        ;   just above them
HERO_FLOOR  = 133
HERO_MIDDLE = 123

        org FONT_BIG
        ins 'assets/font-big.bin'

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
        jsr HideHero
        lda #0
        sta SDMCTL
        sta GPRIOR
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
        lda #$c0
        sta NMIEN
        ldx #0
st_hue
        lda TITLE_COL,x
        beq st_logo
        jsr Hue
        sta TITLE_COL,x
st_logo lda TITLE_COL+$100,x
        jsr Hue
        sta TITLE_COL+$100,x
        lda TITLE_COL+$200,x
        jsr Hue
        sta TITLE_COL+$200,x
        lda TITLE_COL+$300,x
        jsr Hue
        sta TITLE_COL+$300,x
        inx
        cpx #TITLE_LINES
        bne st_hue
        ldx #51                 ; which lines get the rainbow?
st_mark lda TITLE_COL,x
        sta TITLE_COL+$c0,x     ; behind the 148 colours
        dex
        bpl st_mark
        jsr TextColours
        jsr AnimateTitle
        mwa #TitleDli VDSLST
        mwa #DLIST_TITLE SDLSTL
        lda #$22
        sta SDMCTL
        rts
st_target dta $40,$50,$60,$64
st_pages  dta 10,10,4,4

AnimateTitle
        lda RTCLOK2
        lsr @
        and #63
        tay
        ldx #51
at_line lda TITLE_COL+$c0,x
        bne at_next
        lda RAINBOW,y
        sta TITLE_COL,x
at_next iny
        dex
        bpl at_line
        rts

TitleDli
        pha
        txa
        pha
        tya
        pha
        lda VCOUNT
        cmp #60
        bcs td_credit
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
        sta WSYNC
        lda COLBK
        sta $d01a
        jmp dli_end
td_credit
        lda #$08                ; grey on black
        sta WSYNC
        sta $d017
        lda #0
        sta $d018
        beq dli_ret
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
        sta GPRIOR
        sta SDMCTL
        jsr WaitFrame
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
        ldx #3                  ; brown Romek
ws_hero lda palette,x
        jsr Hue
        sta PCOLR0,x
        dex
        bpl ws_hero
        lda #0
        sta hero_type
        sta hero_push
        sta hero_bump
        sta hero_hide
        sta idle_lo
        sta idle_hi
        sta slide_left
        lda #1
        sta GPRIOR
        sta hero_clear
        lda #3
        sta hero_dir
        lda #HERO_FLOOR
        sta hero_line
        lda #15
        ldx level_won
        beq ws_walk
        lda #HERO_MIDDLE        ; he is already there and dances
ws_walk sta hero_x
        lda #>PM_BASE
        sta $d407
        lda #2
        sta $d01d
        sta hero_show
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
        lda wave_armed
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
        lda wave_time           ; "FIRE" breathes
        lsr @
        lsr @
        and #7
        tax
        lda wave_pulse,x
        jsr Hue
        sta COLOR0+2
        lda wave_time           ; one more letter every third frame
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
        adc line_lo,y
        sta wdp
        lda line_hi,y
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
        sta $d01a
        dex
        bpl wd_stripe
        jmp dli_end

        .align 64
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

InitScreens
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

        .if * > $7a00
        .error "the screens run into the story"
        .endif

; One letter, X = its number, wdp = its first line: three empty lines, 16 lines, three empty lines.
; Six lines fit into one page of the index, then wdp moves on.
        org $ba00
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

        org CHARSET
        ins 'assets/font-small.bin'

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
