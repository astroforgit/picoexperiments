# Alpine Ascent for Atari VBXE

A native Atari XL/XE port of Tyler R. Davis's PICO-8 climbing game. Load
`alpine-ascent.xex` on a 64 KB XL/XE with a 512 KB VBXE FX core at $D600 or
$D700. The display and game clock support PAL and NTSC.

## Play

From WSL, run `./run.sh` to start the supplied XEX in the same Altirra VBXE
profile used by the Celeste conversion. Use `./run.sh -Pal` or
`./run.sh -Ntsc` to select a video standard. In Windows the equivalent
launcher is `run.ps1`.

| Action | Joystick | Keyboard |
| --- | --- | --- |
| Start or jump | Fire | O or X |
| Walk | Left / right | A / D |
| Climb a wall you are facing | Up / down | W / S |
| Spend a green stamina reserve | Port 1 second fire or port 2 primary fire | Space, Shift, C or P |

Music starts off. Press **M** on the title screen or during play to toggle the soundtrack.

Hold jump for a higher jump. Face a climbable wall to grip it. Push away
to release, or jump away. Ice makes the climber slide, magma drains stamina,
and obsidian prevents a grip. Stand on a ledge to recover. Each gold coin
increases stamina capacity. Green coins supply up to three reserves. The
summit flag ends the run and shows the score and elapsed time.

## Build

Run `./build.sh` in this directory. It uses Python 3 and the cc65 toolchain
(`cc65`, `ca65`, `cl65`, and `ld65`). On Debian or Ubuntu the package is
`cc65`. A project-local toolchain under `build/toolchain` also works.

The build reads `../../allgames/[Platform]/Alpine Ascent.p8` directly, including
the lower map rows stored in the sprite sheet. It borrows the small font from
`../celeste/tools/make_font.py`. The map, sprite flags, graphics, sound effects
and music patterns come from Alpine Ascent.

`src/game.c` implements the seven mountain sections, climbing, collisions,
stamina, pickups, camera, and ending. Movement uses signed 8.8 velocities with
fractional world coordinates. The camera eases toward the edge of its vertical
dead zone. Four display-list phases keep the 3:2 row expansion aligned with the
terrain and allow single-TV-scanline scrolling. The HUD stays fixed.

Music comes from `../../atari-sound/rmt-variations/alpine-ascent/MUSIC.PMS`.
The library arrangement uses Raster Music Tracker instruments from *Piraci*.
Both themes follow the arrangement's 50 Hz register timing on PAL and NTSC.
Jump, landing and pickup effects temporarily take voice four, then the current
music voice resumes.

`src/machine.s` handles executable loading, FX detection, display lists, blits
and vertical blank interrupts. At a crossing, the VBXE executes a prebuilt blitter list to cache the new section in VRAM.
Magma sections cache two animation frames. Each game frame composites the
parallax sky, terrain, sprites and HUD into the back buffer. The vertical blank
handler presents it after the blitter finishes.

## Verify

After building, run `python3 tools/verify.py`. The check uses the Celeste
headless emulator and requires py65, NumPy and Pillow. It checks PAL and NTSC
startup, both FX addresses, input, frame pacing, POKEY activity, all seven
terrain caches, ice sliding, magma drain, obsidian, reserve use, all 18 pickups
and the summit results.

`python3 tools/verify_scroll_music.py` checks slow-climb scanline progression,
HUD alignment and both music loops against the source PMS at both TV rates.

`python3 tools/verify.py --playthrough` also plays a recorded joystick route
from the title to the summit. It drives the normal input, video and audio
loops and writes the final screen to `build/summit.png`.

