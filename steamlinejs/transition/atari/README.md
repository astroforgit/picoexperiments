# Romek — Atari XL/XE

A native 6502 adaptation of NinaBirb's PuzzleScript game in
[`../transition.txt`](../transition.txt). The project follows the standalone
MADS/XEX layout used by `atari/sokoban-3d`, while keeping that reference
project unchanged.

The title screen has its own four colours in every line and a rainbow that moves through the logo. Between the levels the
name of the level swings on a sine wave, and Romek walks in below it; after a win he dances.

## Requirements

- Atari XL/XE with 64 KB RAM (PAL or NTSC), or a compatible emulator. No VBXE. The program switches BASIC off itself.
- MADS 2.x
- GNU Make (optional)
- Python 3 with Pillow, only after a change of a picture in `art/`, of a level, or of `../music/romek.py`

## Build

```sh
make
```

The executable is written to `bin/transition.xex`.

To build and launch it through the workspace Atari runner:

```sh
./run-emulator.sh
```

The same one-command launcher is also available from the Transition project
root:

```sh
../run-emulator.sh
```

## Controls

- Joystick port 1 or arrow keys: move
- Title screen: joystick or arrow keys choose an option; Fire, SPACE, or START
  confirms
- Game description: Fire, SPACE, or START advances through the five story
  pages; the final press returns to the title menu
- Fire, SPACE, or START: begin/continue
- Z or OPTION: undo one move
- R or SELECT: restart the level
- M: music on or off (in a level)

## Rule test

```sh
python3 tools/test_rules.py 18 19    # levels; needs py65
```

runs the assembled move and rule code over `../tests/traces.json`, whose boards were
compared with the official PuzzleScript engine. Four levels at a time take about ten seconds:

```sh
seq 21 | xargs -P 4 -I{} python3 tools/test_rules.py {}
```

## Emulator pictures

```sh
printf 'wait 250\nkey F\nwait 60\npoke level_no 9\nkey F\nwait 90\nshot level10\n' | python3 tools/altirra.py OUTDIR
```

starts a muted Altirra from WSL, plays the script and saves the pictures. `--ntsc` and `--basic` test an NTSC machine and
one with BASIC switched on.

## Music

`../music/romek.py`, built with `../../../makeatarimusic`. The player (505 bytes) is part of the program and runs in the
deferred vertical blank; the data lies in the free memory at `$4A00`, `$8A60` and `$9B00` (`FREE` in the Makefile). Sound
effects use voice 4 and silence the drums for that time (`mus_sfx`).

## Graphics

All game pictures are hand-made pixel sheets in `art/`; `ART-BRIEF.md` is the order for the artist, `art/spec.py` lists
names, sizes and frames, and `python3 art/check_art.py` checks the sheets. `tools/make_graphics.py` packs them, together
with the maps of `levels.inc`, into `gfx.inc` and `gfxdata.inc` (generated, do not edit).

The title and the two fonts are `art/title.png`, `art/font_big.png` and `art/font_small.png` (order: `ART-BRIEF-SCREENS.md`,
check: `python3 art/check_screens.py`). `tools/make_screens.py` converts them to `assets/*.bin`; `tools/pal_colours.txt`
holds the colours measured in Altirra.

Colour is a rule of the game, so every colour has one meaning:

| Colour | Meaning |
| --- | --- |
| Yellow | goes back to its place when Romek leaves the room |
| Light green | stays where it is |
| Romek in full colour | can die and wakes up at the start |
| Grey | a body that Romek left behind |
| Blue | target for a crate |
| Orange | deadly |
| Brown | floor, no meaning |

## Port details

- All 21 maps with the original two rooms of 13x13 fields.
- `engine.asm` draws, `main.asm` holds the rules, the menus and the texts.
- GTIA mode 10: 80 pixels per line, nine colours, tiles of 6x14 pixels. There are two palettes, because brown Romek and
  green Romek need different colours; both exist for PAL and for NTSC, whose hues differ.
- Romek is made of four players lying on top of each other, 10x20 pixels, single-line resolution. He breathes, walks,
  pushes, dies, wakes up and dances after a win.
- Romek and a pushed object slide to the next field in six frames, in the vertical blank. Input is not blocked for longer.
- Lamps, flag, target, deadly tiles, the passage and bodies are animated, a few fields per frame.
- Only changed fields are drawn after a move or a change of the room, so the picture does not flash.
- `screens.asm`: the title waits in the memory under the ROM (`$D800`) and is copied over the game picture when it is
  needed. The waving letters are drawn by the processor behind the beam, all 20 in one frame on PAL and in two on NTSC.
