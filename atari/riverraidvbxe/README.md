# Bikini Ace for Atari XL/XE + VBXE

An original river shooter: a pilot in a bikini and flying goggles takes her small
fan-driven plane up a wild river held by a rogue machine army. (First called Kestrel Run; the
source files and labels keep that name.) 320x200 in 256 colours, 50 frames a second on PAL. Needs a VBXE FX core at `$D600` or
`$D700`, 64 KB of RAM, and BASIC off.

    ./build.sh      # -> bikini-ace.xex   (Python 3 with numpy and Pillow, and MADS)
    ./run.sh        # build, then start it in the repository's Altirra VBXE profile

## Playing

Joystick left/right steers, up flies faster, down slower, fire shoots (hold it for more).
Fly over a fuel barge to refuel; slower means more. Shooting the barge destroys it.
Banks, islands, vehicles and an empty tank cost a plane. A steel floodgate closes the end of each
river and takes three hits; after a crash you start again behind the last gate.

| | Points |
| --- | --- |
| Patrol boat | 40 |
| Helicopter | 70 |
| Drone (from river 4, crosses the banks) | 150 |
| Submarine on the surface (from river 2) | 120 |
| Fuel barge | 20 |
| Floodgate | 400 |

The river waits until you move or press fire, and the plane is protected (it blinks) for two seconds.
You start with five planes. Tanks drive to the water's edge and fire across the river. In rivers 1 to 3 they
fire one early shot that passes ahead of you; from river 4 it is timed to meet you: change speed or
steer away. From river 7 they also fire in between. A tank is worth 250 points if a bolt reaches it.

A submarine changes between two states. Under water only its dark shape and the periscope show: shots pass
over it and it cannot hurt you. Foam warns that it is coming up; on the surface it is an enemy like any
other. It never starts to rise in the lower half of the screen, close to the plane.

An extra plane comes every 5000 points. River 1 is wide, slow and has no islands. Each river up to
number 12 is faster, narrower and busier, with less fuel. All of this is one table, `lv_...` in
`src/game.asm`, one column per river. Bunkers and radar posts are scenery. The four
regions (fern delta, copper canyon, glass frost, ember marsh) follow one another. A river is made
from its number, so it is the same every time.

## Pictures

The build takes `art/NAME.png`, then `art-interim/NAME.png`, then a plain shape. `ART-BRIEF.md`
has all names and sizes. `art/` holds the pictures by the ART assistant (job 001 in `channel/`).
`art-interim/` is the older insect set made by `tools/interim.py`. File names and code keep the first
names: strider = patrol boat, moth = helicopter, wasp = drone, nectar = fuel barge.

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
