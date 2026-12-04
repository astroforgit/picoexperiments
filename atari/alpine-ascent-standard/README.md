# Alpine Ascent for the standard Atari XL/XE

A stock 64 KB Atari version of Tyler R. Davis's PICO-8 game. Load
`alpine-ascent-standard.xex` on an XL/XE or start it in Altirra using
`./run.sh` from WSL. Use `./run.sh -Ntsc` for NTSC. The launcher selects
a 64 KB 800XL, one POKEY, BASIC disabled, and a separate emulator profile.

## Controls

| Action | Joystick | Keyboard |
| --- | --- | --- |
| Start / jump | Port 1 fire | O or X |
| Walk | Left / right | A / D |
| Climb | Up / down against a wall | W / S |
| Use a green stamina reserve | Port 1 second fire or port 2 fire | Space, Shift, C or P |
| Toggle music | | M |

Music starts muted. The climber starts with 56 stamina, enough for four 14-point jumps.
Green fields show remaining stamina, black shows spent stamina, and gray
fields are locked. Each gold coin unlocks another 14 points. Green coins provide
up to three refills. Reach the flag in the seventh section for the final score
and time.

## Stock hardware implementation

The port shares the VBXE edition's climbing physics, camera easing, controls,
POKEY soundtrack and effects. Its renderer expands the current section into
an ANTIC 5 character map with 32 columns. ANTIC 5 is the double-height version
of the ANTIC 4 multicolor character mode. ANTIC scrolls the map by scanline
while a fixed status panel shows stamina, reserves, altitude section and score.
Two GTIA players form the climber. The remaining players show nearby coins or
the summit flag.

The stock viewport shows 96 world pixels vertically. Cloud and star tiles
scroll with the terrain. The character set converts the original terrain into
a small Atari palette, using bright streaks for ice, a warm pulsing color for
magma, and dark patterned rock for obsidian.

## Build

Run `./build.sh` with Python 3 and cc65 installed. It also supports the local
toolchain from the sibling VBXE checkout. The shared game, cart, font and
Piraci RMT arrangement are read from the existing pico repository. Output
includes the standalone XEX and a linker map under `build/`.

For an emulator test, `python3 tools/replay.py` builds
`build/summit-replay.xex`. It applies the recorded control masks once per
game tick, starting at the title and ending at the flag. The distributed
game uses the normal keyboard and joysticks.

After building, run `python3 tools/verify_stamina.py` with Lupa, py65 and NumPy
to check the 6502 stamina logic against the original cartridge and verify the meter pixels.
