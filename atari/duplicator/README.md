# Kwantowe Atari • Atari XL/XE

A spy in black latex, two quantum Ataris, 26 sectors. Whatever stands on one quantum computer is copied onto the other one: the spy herself,
crates, keys and aliens. The rules are those of the PuzzleScript game **Duplicators by competor** (`duplicator.txt`, competor.itch.io).

Start it with `./run.sh` (Altirra, `-Ntsc` for NTSC), or open **bin/kwantowe-atari.xex** on any Atari with 64 KB, PAL or NTSC. No VBXE. The program switches BASIC off itself.

## Rules

- All spies move together and push what lies in front of them. One of them has to reach the green arrows.
- Two equal things on both computers destroy each other.
- Plates open gates while something stands on them: one mark or two marks, the same as on the gate.
- A key pushed into a door opens it and all doors beside it.
- An alien that sees a spy in a straight line runs at her. Crates and keys do not hide her, but they stop him.

## Controls

| Action | Joystick, console | Keyboard |
| --- | --- | --- |
| Move; hold to keep walking | joystick 1 | arrows |
| One step back, several hundred times | OPTION | Z |
| Sector again (can be taken back) | SELECT | R |
| Title, choice of the sector | START | ESC |
| Music on or off | | M |

On the title left and right choose the sector, FIRE, START, SPACE or RETURN begins.

## Build

    ./build.sh              # needs mads and Python 3 with Pillow

| Path | Content |
| --- | --- |
| `kwantowe.asm` | memory map, loading |
| `src/rules.asm` | the rules, undo |
| `src/view.asm` | the board: buffers, movement by pixels, hardware sprites, animations |
| `src/screens.asm` | title, game loop, keys, panel, sound effects |
| `art/tiles/` | the pictures, one row of frames per file; list in `art/spec.py`, check with `python3 art/check_art.py` |
| `tools/` | maps, tiles and pictures for the program (`make_data.py`); `draft.py` makes stand-ins for missing pictures |
| `music/kwantowe.py` | the notes, built with `../../makeatarimusic`; instruments of `steamlinejs/atari/vbxe/examples/gacek/ingame1.rmt` |
| `ART-BRIEF*.md`, `channel/` | orders for the artist and the mailbox |

The look follows the Atari game *Alien*; all pictures are our own. That cartridge (`alien/`) and its screenshots are not in git.

## How the picture works

ANTIC mode 4 with a character set for each of the 11 rows, so the board is a bitmap with fields of 8x16 pixels and five colours. Black and
green share one register and exclude each other in a block of 4x8 pixels. Moving things are put together in buffers and copied after
the vertical blank. Hair and face of the first four spies are hardware sprites, further spies are drawn in amber.
Pictures lie in the gaps of the character sets, title and maps under the ROM, undo where DOS was.

## Tests

    python3 tools/levels.py > bin/levels.h && gcc -O2 -Ibin -o bin/model tests/model.c
    tests/compare.sh ENGINE_DIR SEED GAMES             the model against the official PuzzleScript engine (its src/js folder)
    python3 tests/rules_6502.py SEED GAMES             the 6502 rules against the model, with undo
    python3 tests/rules_6502.py --view SEED GAMES      the same with all animations; checks the screen afterwards (slow)
    python3 tests/rules_6502.py solutions              solutions of the sectors
    python3 tests/smooth.py LEVEL u|d|l|r [--ntsc]     holds the stick in Altirra: pixels walked in every frame
    python3 tests/profile_step.py LEVEL PATH           cycles of each routine in the last step
    tests/shots.sh DIR                                 pictures of four sectors from a muted Altirra

`bin/model solve LEVEL [MB]` searches the shortest solution.
