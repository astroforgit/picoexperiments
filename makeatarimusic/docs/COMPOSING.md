# Composing

## The song file

```python
from amusic import Section, arp, bass, chords, drums, tune

ROWS = 64                                   # rows of a line: four bars of sixteen; 48 for 3/4 time
BAND = [['51@13', '37'], ['16@11', '21@11'], ['43'], ['27', '2', '8', '9']]
LEAD, PLUCK = 0, 1

line = [tune('d5:4 a4:2 ...', LEAD), chords('Dm Gm C F', 'x-------x-------'),
        bass('Dm Gm C F', 'r-----r-5---o-5-'), drums('k---h---s---h---' * 4)]
SECTIONS = [Section('game', [line, line2], speed=8, loop=0), Section('win', [line3], speed=4, loop=None)]
```

- `BAND`: up to four instruments for each voice. `'51@13'` = instrument 51 with volume 13 of 15.
- A line has four voices, and each voice exactly `ROWS` rows. The tool names the line and voice that does not fit.
- `Section`: `speed` = TV frames of a row on PAL (NTSC keeps the tempo), `loop` = line to go on with, `None` = stop.
- Optional: `NAME` (else the file name), `DONOR` (path of another `.rmt`, from the repository root).

| speed | beats a minute (4 rows a beat) | feels like |
|---|---|---|
| 5 | 150 | chase, arcade |
| 6 | 125 | dance, march, title |
| 7 | 107 | walking |
| 8 | 93 | thinking, exploring |
| 10 | 75 | sad, night |

## Helpers

| Call | Notation |
|---|---|
| `tune(text, inst, up)` | `d5:4` note:rows, `bb4`, `c#5`, `r:2` rest; `c4` is 262 Hz |
| `chords(names, shape, up=0)` | `x` strike, `-` go on, `.` silence; instrument 0 for major, 1 for minor |
| `bass(names, shape)` | `r` root, `o` octave, `5` fifth, `3` third, `n` half tone below the next root, `-` go on, `.` silence |
| `arp(names, order, inst)` | broken chord: `1 3 5 8` and `0` (twelfth), `-` go on, `.` silence |
| `drums(shape, names='ksht')` | letters in the order of the band: kick, snare, hat, soft hat; `-` go on |

A shape of 16 letters is repeated for every chord; a longer one is divided among them. `up` moves everything by half
tones: the last chorus two half tones higher is an old and good trick. Rows are plain lists, so your own Python
functions can make any pattern: `None` = go on, `'off'`, or `(instrument, note)`.

## A song that works

1. **A motif of one or two bars** with its own rhythm, then the same rhythm on other notes. Repetition makes a tune.
2. **Strong beats on chord notes**, steps between them. End a phrase on root or fifth, then rest: silence is phrasing.
3. **Chords:** four or eight, one a bar. Raise the seventh in minor (`A` instead of `Am` in D minor) before going home.
4. **Form:** A A' B B' A, with a break (`arp`, no lead) in between. Change one thing per part: instrument, beat or bass.
5. **Length:** a title 30 to 60 seconds, a game two minutes or more. In a puzzle the player hears it for an hour: quiet,
   low, few drums, long phrases. Let the loop return to a quiet place.
6. **Voices apart:** bass below C4, chords around C4 to B4, lead C5 to E6. Above E6 POKEY is out of tune.

| Style | Speed | Chords | Bass | Drums |
|---|---|---|---|---|
| Quiet puzzle | 8 | `x-------x-------` minor | `r-----r-5---o-5-` | `k---h-------t---` |
| March, title | 6 | `..x-..x-..x-..xx` | `r-o-r-o-r-o-5-n-` | `k-t-h-t-k-k-h-t-` |
| Disco, dance | 6 | `x-.x-.x-x-.x-.xx` | `r-o-r-o-r-o-r-o-` | `k-h-s-h-k-h-s-hh` |
| Chase | 5 | `x...x...x...x...` | `rrorrrorrror55nn` | `k-hhs-hhk-hhs-ss` |
| Dark cave | 10 | `x---------------` | `r---------------` | `k-----------t---` |
| Waltz (`ROWS = 48`, 12 a bar) | 7 | own rows | own rows | `k---h---h---` |

`chords`, `bass` and `arp` treat 16 letters as one bar for every chord. For the waltz give all four bars, 48 letters.

## Judging without ears

- `check`: 0 frames differ; no tuning note above 35 cents. POKEY's pitch is coarse, up to 25 cents is
  normal. Known bad one: bass 31 (the octave `o` above G).
- `mp3` prints the loudness: loudest below 0.95, average 0.10 to 0.18. Parts should differ only a little.
- Print the notes of lead and bass on the strong beats: seconds and sevenths there need a reason.
- Then ask the user to listen, and offer changes: faster, happier, other lead, fewer drums.

## Long notes

An instrument is copied for as long as its longest note, up to 85 frames (10 rows at speed 8). Longer notes are fine if
the instrument is steady or its vibrato repeats. If not, the tool prints a note and the end differs a little from RMT;
strike the note again.
