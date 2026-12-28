# Make Atari music

Original music for one POKEY, played with the instruments of real Raster Music Tracker (RMT) modules. It works for
any style, on the Atari (MADS) and in a browser. `SKILL.md` is the short guide for AI assistants.

Songs made this way: *Nawalony to do domu!* (`atari/do-domu`, disco polo, still with its own copy of the first
version) and *Romek* (`steamlinejs/transition`, a wandering tune for the title and a quiet one for the game).

## Quick start

    cp makeatarimusic/examples/demo.py mygame/music/mysong.py        # write notes
    python3 makeatarimusic/tools/amusic.py build mygame/music/mysong.py
    python3 makeatarimusic/tools/amusic.py check mygame/music/mysong.py
    python3 makeatarimusic/tools/amusic.py mp3   mygame/music/mysong.py

| Result | For |
|---|---|
| `mysong.asm` | the data for `player/player.asm` |
| `mysong.js`, `pokey.js` | the browser, no server and no sound files needed |
| `mysong-SECTION.rmt` | listening and editing in Raster Music Tracker |
| `mysong-SECTION.mp3` | listening (only with `mp3`) |
| `mysong.instruments.json` | the captured instruments, so that later builds need only Python |

| Command | Needs |
|---|---|
| `build` | Python 3; node only when a new instrument is captured |
| `check` | node, mads, Python's py65 |
| `mp3` | node, ffmpeg, numpy |
| `instruments` | node (`--mp3 DIR` for samples: ffmpeg) |

ASAP comes from `atari-sound/web/vendor/asap.js` in this repository.

## How it works

1. **The band.** An RMT module holds its instruments apart from its tune. We keep the instruments of a donor module
   and drop its tune. Each instrument is struck alone at four pitches in ASAP, and POKEY's registers are read in every
   TV frame. From that come frames of three numbers: volume and distortion, half tones above the note (arpeggio), fine
   tune (vibrato). Drums have fixed pitches instead.
2. **The song.** Python helpers turn short texts (`d5:4 a4:2`, `Dm Gm C F`, `k-h-s-h-`) into rows for four voices.
3. **Three ways to play.** The same rows become a real RMT module, tables for a player of about 500 bytes, and data for
   a small POKEY in JavaScript.
4. **The proof.** `check` runs the 6502 player and lets ASAP play the RMT module. Every audible register must be equal
   in every frame, also after the loop. It also reports the processor time, the tempo on NTSC and notes out of tune.

## Documentation

- [docs/COMPOSING.md](docs/COMPOSING.md): the song file, notation, recipes for styles, how to judge without hearing
- [docs/INSTRUMENTS.md](docs/INSTRUMENTS.md): what the instruments of the standard donor do, other donors
- [docs/PLAYER.md](docs/PLAYER.md): Atari and browser integration, sound effects, memory, format

## Limits

- One POKEY, four voices, one instrument per voice at a time, up to four different ones per voice in a song.
- No instruments that need AUDCTL (filter, 16 bit, 1.79 MHz) or two voices; the tool says which these are.
- No RMT effects typed into tracks (slides, volume changes): choose another instrument or volume instead.
- The standard donor is `ingame1.rmt` from the example `steamlinejs/atari/vbxe/examples/gacek`. Give credit.
