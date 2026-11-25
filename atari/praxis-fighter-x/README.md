# Praxis Fighter X for Atari XL/XE and VBXE

A native 6502 adaptation of Eric Billingsley’s single-stage PICO-8 shooter. The playfield, fighter, enemy hulls, pipeline, terrain and title artwork come from the supplied cartridge. The renderer uses its extended screen palette, tile-colour passes and cached sprite poses. The VBXE blitter draws the terrain and enemies while the 6502 prepares projectile commands.

## Play

Load `praxis.xex` on an Atari XL/XE with a VBXE FX core. In the original project tree, `./run.sh --no-build` starts the repository’s Altirra VBXE profile.

- Press fire on joystick 1 to launch. Move with the stick and hold fire for the three-way spread shot.
- Hold Shift, button 2 or 3 on a compatible port 1 joystick, or the port 2 trigger to move precisely and charge the secondary weapon. Release when the marker appears to strike an enemy ahead of the fighter. You can hold primary fire throughout. Leave the extra joystick buttons released while loading so the game can detect their resting polarity.
- The left rail shows score and reserve ships. The right rail shows the charge meter and combo multiplier. Consecutive kills increase the multiplier.
- Defeat the final walker to clear the stage. Release and press fire to restart after victory or loss.

## Build and extraction

Run `./build.sh` here with Bash, Python 3, Pillow and MADS. Set `MADS` to the assembler executable if needed. The build reads `../../new/praxis_fighter_x-2.p8.png` using `../../scrip/pico_convert.py`. It never scans or rewrites the full collection.

The `pico/` directory holds the UTF-8 text cartridge and Lua, the raw cartridge memory, the expanded runtime memory, the uncompressed object and encounter tables, map and sprite PNGs, and the original flags, music and sound data. The Lua retains the author's minified variable names. `stage_map.png` shows the assembled scrolling terrain. `tools/make_data.py` compiles the graphics and encounters for the Atari build.

## Adaptation and verification

The build uses 12 enemy slots, 48 hostile shots, and 12 player shots. Bullets, weapons, deaths and stage transitions are gameplay objects. The sludge ripples through four dedicated VBXE palette entries. The fighter exhaust alternates between two cached poses, and a successful hit lights the enemy hull for three updates. These effects reuse existing draw commands. Movement scripts, firing patterns, bomb targeting, combo scoring, and boss behaviour are native adaptations. The soundtrack consists of short POKEY effects for cannon fire, charge, secondary blast, impacts, explosions and loss of a ship. The intro moves directly into the first combat wave.

With NumPy and py65 installed, run `python3 tools/verify.py` to boot the XEX and run the input, charge, firing, saturated-pool timing, final encounter and restart checks in the repository’s headless emulator. The timing test exercises 16 consecutive video frames in each of the PAL and NTSC configurations. The final encounter and death tests seed game state to reach those paths directly.
