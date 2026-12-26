# River Raid • VBXE vehicle edition

Based on the supplied 8 KiB Homesoft disassembly of River Raid by Carol Shaw.
This is a graphics modification of the supplied game. The adjacent Kestrel Run project is independent.

## Play

Load river-vbxe.xex on a 64 KB Atari XL/XE, BASIC off, PAL, VBXE FX 1.26 at $D600.
Use SELECT for the game variant and START to reset and prepare a flight. Move joystick 1 or press fire to launch. Steer left/right, push up for speed, pull back to slow down. Fire at enemies and the bridge. Fly over the orange barge with a cyan tank to refuel. Shooting it destroys it.

## Build

In this directory run `python3 build.py` with MADS on PATH, Pillow 10 and NumPy installed.
The build first assembles rr.asm, then extract.py decodes the normal and mirrored player/missile graphics to original-pm.png. The player, enemy and fuel masks provide dark backing at the original collision footprints. The art directory contains a generated master atlas and vehicle sheets from the local VBXE project. build.py resamples the sprites and creates one indexed palette, frame tables and the patched game.asm. fx.asm installs the VBXE overlay and assembles the executable. Editing rr.asm can invalidate fixed offsets in the extractor.

## Scope

The original 6502 game still renders the terrain, shots, interface and scrolling credits. Its player/missile layer still handles collisions. The overlay uses the same positions and a separate palette for vehicles, fuel and bridge graphics. The playfield colours are retuned. The artwork extends slightly beyond some collision masks. The overlay has 12 draw slots and reserves the final slot for the player. A crossing aircraft can revert to its original graphic in crowded scenes.

The vertical blank hook erases the previous rectangles and queues a new blit list in VBXE memory. The initialisation hook runs after the original hardware clear. Both $D600 and $D700 are detected. With neither present, the overlay is bypassed.

## Verification

Altirra 4.40, XL 64K PAL, BASIC off, FX 1.26 at $D600. Scripted debugger inputs exercised START, acceleration, firing, scoring, fuel use, collision and the variant beginning at bridge 50. Screenshots are from Altirra. No physical hardware, NTSC, two-player or full campaign test was performed.
