---
name: makeatarimusic
description: Compose original music for Atari 8-bit games (one POKEY) with real Raster Music Tracker (RMT) instruments, in any style, and put it into an Atari game (6502, MADS) or a browser game. Use when the user wants music, a theme, a jingle or a soundtrack for an Atari XL/XE, VBXE or browser retro game, wants RMT instruments, an .rmt file, or a better song than simple beeps.
---

# Make Atari music

You write notes in a small Python file. `tools/amusic.py` borrows the instruments of an existing RMT module, builds
the song for the Atari, for the browser and as `.rmt`, and proves by numbers that all sound alike. You cannot hear
the result, so the checks below replace your ears, and the user listens at the end.

Paths are relative to the repository root (`/home/marcin/tmp/pico`).

## Steps

1. **Look at the game.** Style and mood, where music plays (title, game, end), how sound effects use POKEY, free
   memory (about 0.5 KB player, 2 to 4 KB data), a vertical blank routine, zero page. For the browser: how sound starts.
2. **Choose a band.** `docs/INSTRUMENTS.md` lists what every instrument does. A safe start: lead 51, pluck 37, chords
   16 (major) and 21 (minor), bass 20 or deep 43, kick 27, snare 2, hats 8 and 9.
3. **Write the song** `<game>/music/<name>.py`. Copy `makeatarimusic/examples/demo.py`; `docs/COMPOSING.md` explains
   the notation and has recipes for styles. Compose a new tune. Never rebuild a known song or copy the donor's.
4. **Build, check, listen:**

       python3 makeatarimusic/tools/amusic.py build <game>/music/<name>.py
       python3 makeatarimusic/tools/amusic.py check <game>/music/<name>.py     # must say 0 frames differ
       python3 makeatarimusic/tools/amusic.py mp3 <game>/music/<name>.py       # for the user

5. **Put it into the game** as `docs/PLAYER.md` says: Atari player or `pokey.js`. Sound effects move to voice 4.
   Give the player a key or button to turn the music off.
6. **Test the game itself:** its own tests, an emulator run (always muted), and that nothing overwrites the music data.
7. **Tell the user** where the mp3 is, that you could not hear it, and what is easy to change (tempo, tune, band).

## Rules

- Do not guess what an instrument sounds like from its number: look it up, or run `amusic.py instruments`.
- `check` must be clean before the music goes into a game. Notes about tuning above 35 cents: move that note.
- Commit the song, its `.instruments.json`, `.asm`, `.js`, `pokey.js` and `.rmt`; leave `.mp3` out of git.
- The `.rmt` files are made from the Python file. Changes in the tracker do not come back into it.
- Give credit to the donor module in the game's README.
