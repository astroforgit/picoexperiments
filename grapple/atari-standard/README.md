# Grapple the Abyss for a stock Atari XL/XE

64K, no VBXE, PAL and NTSC. Written from scratch from the browser game in `../src`
and its original map (`../bin/assets/backups/world-2026-09-16-original.json`), not
from the VBXE port.

One pixel of the web game is one hi-res pixel, so the whole 160x240 view is shown.
The picture is ANTIC mode F in two buffers. Players colour the hair, the water, the lava
and the thwomps' eyes; missiles draw vertical ropes. Game steps run at 50 Hz on both
systems. A late picture is dropped, but the game never slows down.

It opens with the dance animation from `../design/volleyball-dance`; its frames are copied
to `art/title-frames.bin`. Fire, Start or any key ends it. Title and game do not fit in
64K together, so the game loads after that, with one pose left on screen. There is no menu
yet; after the ending the game starts again, without the title.

## Controls

| Input | Action |
| --- | --- |
| Joystick, arrows or WASD | grapple in that direction |
| Start or Esc | pause and resume |
| Any of them | next line of dialogue |

## Build, play and check

    python3 tools/build.py     # needs MADS, numpy and Pillow; writes grapple.xex
    ./run.sh                   # build and play in Altirra from WSL
    python3 tools/check.py     # 22 short scenes in muted Altirra
    python3 tools/altirra.py   # its docstring explains scripted runs and screenshots

`src/grapple.asm` starts with the memory map.

## Known differences from the web game

- Hi-res pixels take the hue of the background, so the area tint also colours the hero's
  body and the enemies, and walls get a dark tint instead of plain black.
- Water and lava edges are in steps of 8 pixels, and only their surface moves.
- Rooms with four or more spinning blades show about 30 to 40 pictures a second.
- Hard mode is in the code (`hardmode`) but there is no menu to choose it.
