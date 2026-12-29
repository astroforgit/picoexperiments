# Romek — Atari XL/XE

A native 6502 adaptation of NinaBirb's PuzzleScript game in
[`../transition.txt`](../transition.txt). The project follows the standalone
MADS/XEX layout used by `atari/sokoban-3d`, while keeping that reference
project unchanged.

The title opens from the middle, a rainbow and a band of light move through the logo, and Romek dances beside the chosen
line of the menu. Between the levels the name of the level swings on a sine wave, and Romek walks in below it; after a win
he dances. The story is typed letter by letter below a waving heading.

## Requirements

- Atari XL/XE with 64 KB RAM (PAL or NTSC), or a compatible emulator. No VBXE. The program switches BASIC off itself.
- MADS 2.x
- GNU Make (optional)
- Python 3 with Pillow, only after a change of a picture, of `story.txt`, of a level, or of `../music/romek.py`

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
deferred vertical blank; the data lies in the free memory at `$9B00` and `$B500` (`FREE` in the Makefile). Sound
effects use voice 4 and silence the drums for that time (`mus_sfx`).

## Graphics

All pictures are hand-made pixel sheets.

| Pictures | Order for the artist | List | Check |
| --- | --- | --- | --- |
| `tiles/`: the board, 12x16 pixels | `tiles/ART-BRIEF.md` | `tiles/spec.py` | `python3 tiles/check_tiles.py` |
| `art/hero_*.png`: Romek, 10x20 pixels | `ART-BRIEF.md` | `art/spec.py` | `python3 art/check_art.py` |
| `art/title.png`, `art/font_big.png` | `ART-BRIEF-SCREENS.md` | | `python3 art/check_screens.py` |

`tools/make_screens.py` packs the title, the tiles, the big letters and `story.txt` into `assets/*.bin` and `screens.inc`;
`tools/make_graphics.py` packs Romek and the maps of `levels.inc` into `gfx.inc` and `gfxdata.inc` (generated, do not
edit). `tools/pal_colours.txt` holds the colours measured in Altirra. Menu and story use the letters of the Atari system;
the program adds the Polish ones.

Colour is a rule of the game, so every colour has one meaning:

| Colour | Meaning |
| --- | --- |
| Yellow | goes back to its place when Romek leaves the room |
| Green | stays where it is |
| Romek in full colour | can die and wakes up at the start |
| Blue | target for a crate |
| Orange | deadly |
| Dark brown | walls: they never move, so they have no colour |
| Brown | floor, no meaning |

A body that Romek left behind is a dark statue; its yellow or green heart shows which rule it follows.

## Port details

- All 21 maps with the original two rooms of 13x13 fields.
- `engine.asm` draws, `main.asm` holds the rules, the menus and the texts.
- ANTIC mode 4 with a character set of its own for every row of the board, so the board is a picture of 156x208 pixels.
  Five colours: floor, dark, yellow, green, and a fourth one that is blue or orange in each row. Row 6 of level 11 needs
  both, there the lines alternate. The hues of PAL and NTSC differ, so both have their palette.
- Romek is made of four players lying on top of each other, 10x20 pixels, single-line resolution. He breathes, walks,
  pushes, dies, wakes up and dances after a win.
- Romek and a pushed object slide to the next field in six frames, in the vertical blank. Input is not blocked for longer.
- Flag, target, keys, deadly tiles, the passage and bodies are animated, a few fields per frame.
- Only changed fields are drawn after a move or a change of the room, so the picture does not flash.
- Under the ROM wait the title (`$D800`), the tiles (`$C000`), the big letters and the story (`$F400`). The title is copied
  over the board when it is needed.
- `screens.asm`: the waving letters are drawn by the processor behind the beam, all 20 in one frame on PAL and in two on
  NTSC.
- The work in the vertical blank can last longer than a frame when the title takes the processor for its colours.
  `vbi_busy` keeps it from starting inside itself.
- The picture has the normal width and a border in the colour of the floor. A wide picture showed waste at the right edge
  of emulators with overscan, because ANTIC has no time for the last character.
- `MusicVbi` allows display list interrupts only while there is a picture. Without one ANTIC repeats its last instruction,
  and with it perhaps the interrupt; about one start in twelve stayed black.
