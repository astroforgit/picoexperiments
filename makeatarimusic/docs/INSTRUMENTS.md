# Instruments

    python3 makeatarimusic/tools/amusic.py instruments [DONOR.rmt] [--mp3 FOLDER]

lists what every instrument of a module does; `--mp3` makes a sample of each.

## A good band from the standard donor

| Job | Take | Why |
|---|---|---|
| Lead | 51, 23 | full tone with vibrato |
| Soft lead | 49, 5 | 49 begins with a short octave, 5 swells and fades |
| Pluck, echo, broken chords | 37, 13 | strike an octave higher, then fade |
| Chords | 16 major, 21 minor (or 36, 32: faster and rougher) | three notes in one voice |
| Bass | 20; one octave deeper 43, 4 | 20 for dance, 43 for quiet |
| Kick, snare, hats | 27, 2, 8, 9 | 2 has a kick inside, so it can stand on the beat |
| Sweeps, steam | 1, 50 | fixed pitch, for effects |

Chord instruments with other half tones make inversions and suspended chords; 42 (0 2 7) and 19 (0 5) are neither
major nor minor and fit unclear harmony.

## Kinds

- **pure**: clean square wave, note 12 = C4. **bass** and **deep**: distortion C, note 12 = C2 and C1, A is the lowest.
- **drum**: AUDF is fixed, the note does not matter. **noise**, **buzz**: other distortions.
- Volume is given at 0, 6, 12, 24 and 48 frames after the strike, for note volume 15.

## Other donors

Any four-voice RMT module whose instruments stand before its tracks. `atari-sound/asma` has two more modules, for
example `atari-sound/asma/asma/Misc/Chicken_Valley.rmt`; most music there is SAP, which has no separate instruments.
Usable there: lead 2, chords 0 and 1, tone 7, snare 5. Its bass 3 and hat 6 do not work with the tool.
A donor with few tracks limits the length of the `.rmt` (the tool says so), not of the game's music.

## `steamlinejs/atari/vbxe/examples/gacek/ingame1.rmt` (standard)

| No. | Kind | Volume: frames 0, 6, 12, 24, 48 | Movement | Remark |
|---|---|---|---|---|
| 0 | pure | 10 3 2 4 3 | half tones 12 0 24 |  |
| 1 | drum | 6 3 3 2 1 | fixed pitch | 60 frames |
| 2 | drum | 8 6 2 0 0 | fixed pitch | 15 frames |
| 3 | - | | | uses AUDCTL (filter or 16 bit) |
| 4 | deep | 9 3 2 1 1 |  |  |
| 5 | pure | 4 6 5 2 0 | vibrato |  |
| 6 | drum | 8 0 0 0 0 | fixed pitch | 5 frames |
| 7 | - | | | uses AUDCTL (filter or 16 bit) |
| 8 | drum | 10 2 0 0 0 | fixed pitch | 10 frames |
| 9 | drum | 7 0 0 0 0 | fixed pitch | 4 frames |
| 10 | - | | | its pitch moves in a way the player does not know |
| 11 | - | | | uses AUDCTL (filter or 16 bit) |
| 12 | - | | | uses AUDCTL (filter or 16 bit) |
| 13 | pure | 6 6 2 2 2 | half tones 12 0, vibrato | octaves |
| 14 | - | | | uses AUDCTL (filter or 16 bit) |
| 15 | pure | 3 5 4 3 1 | half tones -12 0, vibrato |  |
| 16 | pure | 13 5 5 4 2 | half tones 0 4 7 | major chord |
| 17 | pure | 13 5 5 4 2 | half tones 0 3 8 |  |
| 18 | pure | 13 5 5 4 2 | half tones 0 5 9 |  |
| 19 | pure | 13 5 5 4 2 | half tones 0 5 |  |
| 20 | bass | 13 5 5 4 3 |  |  |
| 21 | pure | 13 5 5 4 2 | half tones 0 3 7 | minor chord |
| 22 | pure | 13 5 5 4 2 | half tones 0 7 10 |  |
| 23 | pure | 6 8 8 7 6 | vibrato |  |
| 24 | pure | 13 5 5 4 2 | half tones 0 4 9 |  |
| 25 | pure | 13 5 5 4 2 | half tones 0 5 8 |  |
| 26 | pure | 13 5 5 4 2 | half tones 0 7 11 |  |
| 27 | drum | 9 0 0 0 0 | fixed pitch | 6 frames |
| 28 | pure | 7 9 8 8 6 | half tones -7 0 2, vibrato |  |
| 29 | pure | 13 5 5 4 2 | half tones 0 6 9 |  |
| 30 | pure | 5 3 3 2 2 | half tones 12 7 0, vibrato |  |
| 31 | pure | 5 3 3 2 2 | vibrato |  |
| 32 | pure | 10 4 4 3 3 | half tones 0 3 7 | minor chord |
| 33 | pure | 10 4 4 3 3 | half tones 0 5 9 |  |
| 34 | pure | 10 4 4 3 3 | half tones 0 5 10 |  |
| 35 | pure | 10 4 4 3 3 | half tones 0 5 8 |  |
| 36 | pure | 10 4 4 3 3 | half tones 0 4 7 | major chord |
| 37 | pure | 7 4 3 3 2 | half tones 12 0, vibrato | octaves |
| 38 | pure | 9 4 4 4 4 | half tones 0 9 |  |
| 39 | pure | 9 4 4 4 4 | half tones 0 8 |  |
| 40 | pure | 9 4 4 4 4 | half tones 0 10 |  |
| 41 | pure | 9 4 4 4 4 | half tones 0 12 | octaves |
| 42 | pure | 13 5 5 4 2 | half tones 0 2 7 |  |
| 43 | deep | 8 5 5 4 2 |  |  |
| 44 | pure | 12 4 4 3 2 | half tones 0 12 | octaves |
| 45 | pure | 13 5 5 4 2 | half tones 0 8 12 |  |
| 46 | pure | 13 5 5 4 2 | half tones 0 5 12 |  |
| 47 | pure | 13 5 5 4 2 | half tones 0 4 12 |  |
| 48 | - | | | uses AUDCTL (filter or 16 bit) |
| 49 | pure | 5 6 6 5 4 | half tones 12 0, vibrato | octaves |
| 50 | drum | 9 6 6 5 4 | fixed pitch | 60 frames |
| 51 | pure | 5 8 6 6 5 | vibrato |  |
| 52 | pure | 3 5 4 3 1 | half tones -12 0 -11 1, vibrato |  |
