# Kestrel Run for Atari XL/XE + VBXE

An original river shooter: a small fan-driven courier flies a wild river guarded by clockwork
insects. 320x200 in 256 colours, 50 frames a second on PAL. Needs a VBXE FX core at `$D600` or
`$D700`, 64 KB of RAM, and BASIC off.

    ./build.sh      # -> kestrel.xex   (Python 3 with numpy and Pillow, and MADS)
    ./run.sh        # build, then start it in the repository's Altirra VBXE profile

## Playing

Joystick left/right steers, up flies faster, down slower, fire shoots (hold it for more).
Fly over a lily raft to take nectar; slower means more. Shooting the raft destroys it.
Banks, islands, insects and an empty tank cost a Kestrel. A root gate closes the end of each
river and takes three hits; after a crash you start again behind the last gate.

| | Points |
| --- | --- |
| Water strider | 40 |
| Moth | 70 |
| Wasp (from river 2, crosses the banks) | 150 |
| Nectar raft | 20 |
| Root gate | 400 |

An extra Kestrel comes every 5000 points. Rivers get narrower and busier, nectar rarer. The four
regions (fern delta, copper canyon, glass frost, ember marsh) follow one another. A river is made
from its number, so it is the same every time.

## Pictures

The build takes `art/NAME.png`, then `art-interim/NAME.png`, then a plain shape. `ART-BRIEF.md`
has all names and sizes. `art/` waits for the ART assistant (job 001 in `channel/`). The interim
set comes from `tools/interim.py`: the Kestrel, insects, nectar tank and title were made with an
image generator, the land, water, gate, bursts, logo and panel are drawn by the script.

## How it works

- `src/river.asm` makes the river row by row into a 320x256 ring buffer in VBXE memory, 16 rows ahead.
- Each frame the blitter copies the visible part to the back buffer while the CPU lists the sprites.
- Water uses colours 1 to 8, which rotate; they drift to the next region's colours after a gate.
- Collisions use the river's edges per row, not the picture.

## Tests

    python3 tools/play.py OUT --frames 1000 --shots 400      # robot flight; --section N --god --throttle up
    python3 tools/profile.py 7                               # cycles by routine at full throttle
    python3 tools/altirra.py OUT script.txt                  # the real thing, muted

At full throttle on late rivers up to 6 percent of the frames are missed.
