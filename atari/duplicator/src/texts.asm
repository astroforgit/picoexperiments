; texts and sound effects, behind the pictures
T_KEYS  dta d'OPTION: KROK WSTECZ   SELECT: OD NOWA   '
T_DEAD  dta d'KONIEC MISJI!      OPTION: KROK WSTECZ  '
T_WON   dta d'            SEKTOR ZALICZONY            '
MenuText
        dta d'      JEDNA AGENTKA. DWA MIEJSCA.       '
        dta d'             SEKTOR < 01 >              '
        dta d'      FIRE: START       M: MUZYKA       '
        dta d'   NA PODSTAWIE DUPLICATORS, COMPETOR   '
EndText dta d'   WSZYSTKIE SEKTORY WOLNE. GRATULACJE  '
SfxTab  dta 0,0                 ; AUDF, AUDC of every frame
SFX_STEP   dta 8,$82,20,$81,$ff,0
SFX_PUSH   dta 60,$84,70,$84,80,$83,90,$82,100,$81,$ff,0
SFX_KEY    dta 60,$a8,60,$a6,45,$a8,45,$a6,30,$a8,30,$a6,22,$a8,22,$a4,22,$a2,$ff,0
SFX_GATE   dta 200,$c6,180,$c6,160,$c6,140,$c5,120,$c4,30,$86,40,$84,50,$82,$ff,0
SFX_COPY   dta 90,$a6,45,$a6,80,$a6,40,$a6,70,$a6,35,$a6,60,$a7,30,$a7,50,$a7,25,$a7,42,$a6,21,$a6,36,$a5,18,$a5,30,$a4,15,$a3,15,$a2,$ff,0
SFX_GONE   dta 15,$88,20,$88,26,$87,34,$87,44,$86,56,$85,70,$84,90,$83,120,$82,150,$81,$ff,0
SFX_ALIEN  dta 30,$24,24,$25,18,$26,24,$24,$ff,0
SFX_CAUGHT dta 12,$2a,20,$8a,30,$8a,42,$29,60,$89,80,$88,110,$87,140,$86,170,$85,200,$83,230,$82,$ff,0
SFX_UNDO   dta 40,$a4,50,$a4,64,$a3,$ff,0
SFX_START  dta 120,$a5,90,$a5,60,$a5,45,$a4,30,$a3,$ff,0
        .if *-SfxTab > 255
        .error 'effects too long'
        .endif
