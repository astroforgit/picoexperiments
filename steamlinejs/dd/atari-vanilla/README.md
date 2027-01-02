# Double Dragon for the stock Atari XL/XE (no VBXE)

The complete NES game on an unexpanded Atari with 64 KB, from a 1 MB AtariMax
cartridge. Like the VBXE version in [`../atari-full`](../atari-full), it runs
the **original NES program** on the Atari's 6502: all four missions, the bosses,
the experience levels, the two-player game and Mode B (one or two players). Only the picture, the
sound output and the controls are new.

The cartridge image is `Double-Dragon-standard.car` (type 42, AtariMax 1 MB; 103
of 128 banks are used). Write it to an AtariMax 8 Mbit cartridge, put it on a
flash cartridge that knows this type, or open it in an emulator. In Altirra:
800XL, 64 KB, no BASIC, *File / Attach Cartridge*.

It runs on PAL and NTSC machines. The NTSC version has its own colour table and
a picture 8 lines higher, so that the status lines stay on the screen.

From WSL, `./run-emulator.sh` (`--ntsc`, `--mute`) starts it in Altirra.

## Controls

| Action | Joystick | Keyboard |
|---|---|---|
| walk, climb | joystick 1 | W A S D |
| punch | fire | O, Z, C, N |
| kick | button 2 or 3 of a 2-button joystick, or joystick 2's fire (one-player games) | P, X, V, SPACE, SHIFT |
| jump | fire + second button | punch key + kick key |
| start, pause | START | RETURN |
| choose the mode | SELECT, joystick up/down | |
| music off/on (effects stay) | | M |

Fire or START opens the menu and starts the game. Player 2 uses joystick 2.

## What differs from the NES and the VBXE version

- The picture changes about 6 to 12 times a second; the game itself keeps its 60 steps a second. In the heaviest scenes
  (missions 2-1 and 2-3 of the source's numbering, which starts at 0) it loses
  some of them and runs up to a sixth slower.
- 128 wide pixels instead of 256. Each 16 lines of the picture have three
  colours and black. Each of the three comes from the NES palette that uses it
  most there, so small objects can take the colours of their surroundings.
- Clothes are players of the Atari's player graphics. With more than four
  figures in the picture the others use the colours of the background. Parts of
  a figure may lie one pixel beside their place in the original, so that body
  and legs share a player and keep their colours.
- A blow can be shorter than a picture takes. Its pose is then drawn in the next
  picture, so a punch or kick may be seen up to a tenth of a second late.
- The conveyor belt of the factory (mission 0-1) has two blues
  and black instead of three blues, so that the wall behind the pit keeps its
  brown.
- The word PAUSE stands in the status line while the game is paused; the
  original shows nothing.
- The waterfall in the cave (2-2) stands still: its changing colours would
  also change the wall and the figures.
- The energy bar and other status symbols are white.

## Build

Requirements: MADS 2.x and Python 3.8+; `py65`, `numpy`, `Pillow` and a shared
`libatari800` for the tests (`A8LIB`, or `~/.cache/a8/libatari800.so`).

```sh
../atari-full/build.sh        # once: translates the NES code into ../atari-full/gen
python3 tools/build.py        # -> Double-Dragon-standard.car
```

The songs are those of the VBXE version (`../atari-full/music/ddmusic.py`).
Their instruments come from the RMT module `ingame1.rmt` of the game Gacek; none
of its melodies are used.

## How it works

**Cartridge.** Bank *n* appears at `$A000` after an access to `$D500+n`:

| Banks | Content |
|---|---|
| 0, 127 | start-up code (a cartridge may wake up in either) |
| 1, 16-20 | start and the RAM image |
| 2-15 | the NES program banks; the lower half of bank 6 is also in RAM at `$8000` |
| 21, 22, 23-24 | renderer and controls, sound effects, music |
| 25-29 | tables of the figures |
| 32-39 | background tiles, two NES sheets to a bank, with their drawing code |
| 40-103 | sprite tiles, one bank for each sheet and pixel shift, with their drawing code |

**The NES and its interrupt.** The game's own frame handler is not an interrupt
here. The main program calls it where the original waited for the next frame.
The real vertical blank only counts the ticks that are due, plays sound, reads
the controls and shows a finished picture, so game and drawing cannot disturb
each other.

**Program banks.** The NES saw 16 KB of a bank at once; the cartridge shows 8.
`tools/build.py` finds every place in the fixed code that reads the hidden half
and sends it through `far_z` or `far_a`.

**Picture.** ANTIC mode E with two screens. A picture redraws only what changed
since the same screen was shown last: changed tiles, tiles that were under
figures, and columns or rows that scrolled in. Display list interrupts change the
colours only where neighbouring bands differ, never on two lines next to each
other. Text and status lines are ANTIC mode 2.

## Tests

```sh
python3 tools/test_render.py 0 0 8    # incremental picture = picture drawn from nothing
python3 tools/test_meta.py 0 4        # figures against the original routine (part 0 of 4)
python3 tools/test_poses.py shift     # every kick gets into a picture (fire: punches)
python3 tools/test_sound.py 0 0       # song, effects, pause, M
python3 tools/walk.py 0 0             # no wrong bank read, no illegal opcode
tools/soak_all.sh 1300 4 [--ntsc] [--mortal]   # a bot in every section; pictures in gen/
python3 tools/altirra.py OUTDIR [--ntsc] [--modeb]   # Altirra from WSL, always muted
python3 tools/altirra.py OUTDIR --steady  # 40 frames in a row: no line may jump
python3 tools/profile.py 0 0 1200     # pictures and ticks a second, where the time goes
```

Most take a mission and a section, both counted from 0. `tools/nesview.py` draws
the background as the NES would show it, for comparing colours.
