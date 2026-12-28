# Nawalony to do domu! (VBXE, 1 MB cartridge)

A puzzle game for the Atari XL/XE with VBXE. Pan Zenek is drunk and wants to go
home, but he remembers only 2 to 7 steps and repeats them until something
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

The rules are those of [Repeat](../repeat). Story, texts, pictures and music are
new. Half of the 46 levels are new too (see below).

## Levels

The game starts with the first four levels of Repeat. The first new level is
level 5, a very short plan. From there new and old levels come mixed, about one
after the other, and slowly get harder. The last one needs 8 steps.

A level is hard when the plan is long, when few plans solve it, when it must
repeat often, and when he has to bump into a block to stay in step. No level can
be won without repeating the plan.

`levels.json` holds the 23 new boards (`R` start, `D` keys, `F` goal, `#` block,
`*` danger) and the `order` of all 46. The old boards are read from
`../repeat/original`, which is not in git. `tools/design.py` lists all levels with
their solutions. `--make` searches new boards that fit the rise in `GOALS`, and
`--order` mixes old and new again.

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

Needs MADS, Python 3 with Pillow and numpy, and the levels and font in
`../repeat/original`, which are not in git (see the README of Repeat).

## Music

A disco polo song of our own: verses, chorus, a break, and the last chorus two
half tones higher, 125 beats a minute. The instruments (lead, pluck, chords, bass
and drums) come from the Raster Music Tracker module `ingame1.rmt` in
`../../steamlinejs/atari/vbxe/examples/gacek`.

- `tools/music.py` holds the notes and builds the data for the player in
  `src/sound.asm`. The drums are silent while a sound effect plays.
- `music/disco-polo.rmt` is the same song as an RMT module.
- `python3 tools/rmt.py` writes the module and an mp3 again and compares the
  module with the game, frame by frame (needs node and ffmpeg).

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

    python3 tools/test_levels.py [--ntsc]   # all levels against the rules
    python3 tools/test_menu.py [--ntsc]     # controls, scenes, pictures per second
    python3 tools/altirra.py OUT script.txt # Altirra, muted, with screenshots

The first two use a small emulator in C (`tools/fastemu.c`, needs gcc) and take
a few seconds. Not tested on a real Atari.
