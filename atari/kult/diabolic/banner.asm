; Sector card and boss warning in the top band. The abilities frame hook
; switches the band to two ANTIC mode 6 lines while BannerTime runs; the
; lines are 16 ready-made screen bytes, so showing a card only picks them.
; Screen lines and the display-list template live in the title text tail.
 opt h-
 org $6630
 jmp ShowSector
 jmp WarnGuardian
 jmp WarnBoss
BannerTime=$4E5F
WarnLine=$DA8C
SectorLine=$DA98
GetLine=$DAA5
BannerDL=$DAB5
SectorDigit=SectorLine+11
ShowSector
 ; Replaces the retired stage announcement call at every sector start.
 lda $4E75
 clc
 adc #$40+28 ; PF1 digit 1-8
 sta SectorDigit
 ldx #<SectorLine
 ldy #<GetLine
 lda #>GetLine
 bne Show
WarnGuardian
 jsr $FE27 ; original end-of-sector guardian start
WarnBoss
 ldx #<WarnLine
 ldy #<BossLine
 lda #>BossLine
Show
 ; The frame hook is an NMI: stop it reading the template while it changes.
 pha
 lda #0
 sta BannerTime
 pla
 sta BannerDL+6
 stx BannerDL+2
 sty BannerDL+5
 lda #150 ; three PAL seconds
 sta BannerTime
 rts
; BOSS APPROACHING in PF0, font indices from title_assets.ALPHABET.
BossLine dta 2,15,19,19,0,1,16,16,18,15,1,3,8,9,14,7
 ert * > $6684
