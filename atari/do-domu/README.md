# Nawalony to do domu! (VBXE, 1 MB cartridge)

A puzzle game for the Atari XL/XE with VBXE. Pan Zenek is drunk and wants to go
home, but he remembers only 4 to 8 steps and repeats them until something
happens. Plan the steps so that he picks up his keys and reaches the door of
his house or of his car.

- Open manhole: he falls in. Hooligan with a bat: a cartoon fight. Both mean
  another try.
- Everything stands where it belongs in a street (`street()` in `tools/assets.py`):
  barriers, parked cars and the car to reach on the road, lamps, flower boxes and
  people on the pavement, hedges, stalls, crates and the house behind it. Zenek
  bumps into them and the step is lost.
- House levels end in bed. Car levels end behind bars, because a policeman is
  near. The level counts as finished anyway.

The rules and the 23 levels are those of [Repeat](../repeat). Story, texts,
pictures and music are new. Level 22 has 8 steps instead of 6, because 6 cannot
solve it.

## Controls

| Where | Joystick 1 | Keys |
|---|---|---|
| Menu | left/right: level, up/down: speed 1 to 3, fire: start | cursor keys, Space or Return |
| Plan | a direction adds a step, fire clears an unfinished plan | the same |
| Full plan | up/down: start or clear, fire: do it | START works as fire |
| Walking | fire: stop and plan again | the same |
| Always | | OPTION or Esc: menu, SELECT or M: music |

## Build and run

    ./build.sh      # do-domu.car, AtariMax 8 Mbit (CART type 42)
    ./run.sh        # build and start in Altirra

Needs MADS, Python 3 with Pillow and numpy, and in `../repeat/original` the
levels and the font, which are not in git (see the README of Repeat).

## Pictures

The pictures are ordered from ART: [ART-BRIEF.md](ART-BRIEF.md) describes them,
`art/spec.py` lists every file and size, `channel/` holds the messages.
`python3 art/check_art.py` checks a delivery. Every picture that is missing in
`art/` is replaced by a labelled box, so the game always builds. `build.sh`
prints which ones are missing.

## How it works

- 64K are enough: the program ($2000 to about $5700) is copied from the
  cartridge, all pictures live in the 512K of the VBXE. Pictures of the four
  districts and of the two last scenes are loaded from the cartridge when needed.
- 320x224 in 256 colours, two screens. The blitter builds the whole picture
  again for every step, sorted by rows: 25 pictures per second (NTSC 30).
- `src/vbxe.asm` blitter lists and loading, `src/draw.asm` one picture,
  `src/game.asm` rules and scenes, `src/sound.asm` music and effects.

## Tests

    python3 tools/test_levels.py [--ntsc]   # all levels against the rules of Repeat
    python3 tools/test_menu.py [--ntsc]     # controls, scenes, pictures per second
    python3 tools/altirra.py OUT script.txt # Altirra, muted, with screenshots

The first two use a small emulator in C (`tools/fastemu.c`, needs gcc) and take
a few seconds. Not tested on a real Atari.
