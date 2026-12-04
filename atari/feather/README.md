# Kurcze Blade for Atari XL/XE

Guide the bird through 29 rooms. Each room has an exit door and one optional feather. A death restarts the current room. A feather counts when you leave the room carrying it.

## Play

| Executable | Machine |
| --- | --- |
| feather-standard.xex | 64 KB Atari XL/XE, ANTIC and GTIA |
| feather-vbxe.xex | Atari XL/XE with a VBXE FX core at $D600 or $D700 |

Use joystick port 1. Move left or right and press Fire to jump. Release Fire early for a shorter jump. Walking off a ledge leaves a midair jump available. Press Fire against a wall to kick away. Hold Up and steer into a wall while rising to run up it. Keep Up held to cross the ceiling. Hold Down to drop faster along a wall.

On the title screen, use Up and Down to choose Play Game, How to Play, Choose Room, or Credits. Fire confirms. How to Play has five tutorial rooms. The room selector uses Left and Right, Fire to start and Up to return. Finishing a practice room returns to the selector. A campaign finish shows time, feathers, deaths and grade. The best result lasts for the current session.

## Launch from the original WSL project tree

Run `./run.sh standard` for the stock 800XL PAL profile, `./run.sh standard -Ntsc` for NTSC, or `./run.sh vbxe` for the toolkit's VBXE profile. Both XEX files can also be loaded directly in a compatible emulator.

## Rebuild

Run `./build.sh` with Bash, Python 3, Pillow and cc65. The script can use cc65 from PATH or the existing sibling Alpine Ascent toolchain. It reads the supplied cartridge PNG from pico/ and builds both executables in this directory.

The pico/ folder contains the original PNG, UTF-8 text cartridge and Lua, decoded cartridge memory, the 128-by-64 tile map, sprites, flag bytes, music patterns, sound effects and the decoded room/object definitions. The original sprites use the lower half of their sheet as shared map memory. The native source is in src/. The generator and verification scripts are in tools/.

## Atari implementation

Both builds use the cartridge room layouts, collision flags, collectible and hazard placements, saw paths and POKEY sound effects. Music is disabled throughout both games. The fixed-point movement engine supports slopes, variable jumps, wall jumps, wall runs, ceiling runs and collapsing platforms. Wide and tall rooms scroll in steps. Stock hardware uses a four-color bitmap. VBXE uses the cartridge palette and hardware blitter. Both flip between two display buffers.

Movement, sound synthesis, animation and timing are Atari adaptations. Fixed saws alternate between two blade poses around their original pivots. Travelling saws follow their original paths. Both versions sample the joystick and advance the same movement code at 30 ticks per second on PAL and NTSC. Rendering can skip intermediate poses in busy rooms. Stock uses packed sprites and cached terrain. A collapsing platform disappears in one step after its contact delay. Stock updates only that 8-by-8 tile in each cached blade pose and display page. VBXE draws precompiled camera views with the hardware blitter. Death and exit use brief flashes. Tutorial prompts and the menus use Atari text. Best results stay in RAM.

## Checks

From this checkout, run `python3 tools/verify.py` with NumPy, py65 and the sibling celeste/tools emulator harness. It drives the first room with the joystick and uses seeded player positions to check room data, exits, pickups and respawn. For the stock-machine test, pass a built Atari800 src directory containing libatari800.a and an XL/XE OS ROM to `bash tools/test-stock.sh ATARI800_SRC XLXE_ROM`.
Run `python3 tools/parity.py` to compare joystick trajectories through the opening exit on PAL and NTSC. Run `python3 tools/parity.py terrain` to compare every camera view in both fixed-blade poses after mapping the VBXE palette to the four stock colors.
