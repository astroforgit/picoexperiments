# Repeat for Atari XL/XE + VBXE

An Atari port of [*Repeat*](https://coal-studio.itch.io/repeat) (Coal Studio,
2021), a small puzzle game made with Unity. You choose a few commands for a
robot. It then repeats them until it has taken the die to the flag or runs
into a saw. The port needs a VBXE FX core at `$D600` or `$D700` and 64 KB of
RAM.

## Build and run

The original game's files are not in git. Unpack `RepeatWin.zip` from the itch.io
page, then extract the levels, pictures and sounds once:

```sh
python3 -m pip install UnityPy
python3 tools/extract.py path/to/RepeatWin/Repeat_Data    # -> original/
```

After that:

```sh
./build.sh      # -> repeat.xex   (Python 3 with Pillow and numpy, and MADS)
./run.sh        # build, then start it in the repository's Altirra VBXE profile
```

BASIC must be off.

## Playing

| Where | Joystick 1 | Keyboard |
|---|---|---|
| Title | left/right: level, up/down: robot speed, fire: play | cursor keys, space |
| Choosing | a direction adds a command, fire clears the plan | cursor keys, space |
| Plan full | up/down: *Start* or *Reset program*, fire: do it | cursor keys, space |
| Running | fire: *Reset level* | space |

START works like fire, OPTION or Esc goes to the title, and SELECT or M
switches the music. Crates and the edge of the board stop a move, but the
command is still used up.

## What comes from the original

* **Levels:** all 23, read from the Unity scene (`level0`).
* **Rules:** read from the compiled `PlayerMovement` class. `tools/rules.py`
  is the same logic in Python.
* **Graphics:** the original sprites, colours and Montserrat font, scaled to
  20 pixels per cell. The ring around each arrow button shows which steps of
  the plan use it, as in the original.
* **Music:** `tools/music.py` finds the notes in the original recording. The
  piece repeats a 4-bar phrase, and the port plays that phrase on three POKEY
  voices. The effects are POKEY imitations of the original samples.

## What is different

* **Level 22 has 8 commands instead of 6.** With 6 it cannot be solved: all
  4096 plans fail, so level 23 could not be reached. The map is unchanged. To
  get the original number back, empty `FIX_MOVES` in `tools/assets.py`.
* The plan is also shown under the board, with the running command in yellow.
* You can start at any level. The speed setting has three steps (x1, x2, x4).
  There are no volume sliders and no separate credits screen.
* Taking the die makes a short sound.

## Tests

The tests use a headless 6502 + VBXE emulator (`tools/atari_emu.py`, needs py65).

* `python3 tools/rules.py` lists the shortest solution of every level, with the
  original numbers of commands.
* `python3 tools/test_levels.py [--ntsc] [levels]` plays five plans in every
  level and compares each step with the model.
* `python3 tools/test_menu.py` checks the menus, controls, speed, music tempo
  and the time the blitter needs.
* `python3 tools/altirra.py OUTDIR tools/altirra-level1.txt` plays level 1 in
  the real Altirra, muted, and saves screenshots.
