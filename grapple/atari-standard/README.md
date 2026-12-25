# RUDA for a stock Atari XL/XE

Atari version by Astrofor, inspired by Grapple the Abyss! by Hayden McCraw.
64K, no VBXE, PAL and NTSC. Written from scratch from the browser game in `../src`
and its original map (`../bin/assets/backups/world-2026-09-16-original.json`), not
from the VBXE port.

One pixel of the web game is one hi-res pixel, so the whole 160x240 view is shown.
The picture is ANTIC mode F in two buffers. Players colour the hair, the water, the lava
and the thwomps' eyes; missiles draw vertical ropes. Game steps run at 50 Hz on both
systems. A late picture is dropped, but the game never slows down.

The dance animation of `../design/volleyball-dance` opens the program. Any key ends it and
the game loads over it, because both do not fit in 64K. `HAIR_PAL` and `HAIR_NTSC` in
`src/hardware.asm` colour the heroine's hair everywhere.

The title shows one pose of the animation beside the logo and the menu: start, normal or
hard, story and credits. `POSE` in `tools/build.py` picks the pose (0-5). `tools/logo.py`
drew `art/logo.png`. All texts are in `src/texts.txt`; story, credits and the note on hard
mode fill a page of their own. The story is still to be written: `s1`, then `s2` and so on,
one page each. The game starts one room below the web game's start, whose shaft is open at
the top; that shaft is sealed. After the ending the title comes back.

Hard mode is the web game's: each checkpoint works once. After a restart it is gone with
all those above it, and dying again before the next one leads back to the entrance.

## Controls

| Input | Action |
| --- | --- |
| Joystick, arrows or WASD | grapple in that direction |
| Up and down, then fire or Start | choose in the menu |
| Start or Esc | pause and resume |
| Any of them | next line of dialogue |

## Build, play and check

    python3 tools/build.py     # needs MADS, numpy and Pillow; writes grapple.xex
    ./run.sh                   # build and play in Altirra from WSL
    python3 tools/check.py     # 26 short scenes in muted Altirra
    python3 tools/altirra.py   # its docstring explains scripted runs and screenshots

`src/grapple.asm` starts with the memory map.

## Known differences from the web game

- Hi-res pixels take the hue of the background, so the area tint also colours the hero's
  body and the enemies, and walls get a dark tint instead of plain black.
- Water and lava edges are in steps of 8 pixels, and only their surface moves.
- Rooms with four or more spinning blades show about 30 to 40 pictures a second.
