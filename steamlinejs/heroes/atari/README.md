# Prince and the Nymph — Atari VBXE

For a 64 KiB XL/XE without VBXE see the [stock Atari preview](stock/README.md).

Author: **astrofor**.

The complete game starts with `./run-prince-and-the-nymph.sh` or the Windows
`run-prince-and-the-nymph.cmd`. The previous `run-heroes-vbxe3` launchers remain
compatible. See [release instructions](../release/README.txt) for the title menu,
controls, credits, story disk and current verification limits.

## Mouse controls

Connect an Amiga or Atari ST quadrature mouse to joystick port 1. In an
emulator, assign the corresponding mouse type to that port. The game starts
in joystick mode. On the title screen, press **M** or select the control
row below Sound and press Fire. Each press advances through Joystick,
Atari ST Mouse and Amiga Mouse. Stop on the matching type.
The keyboard remains active. A restart restores joystick mode.

Move the mouse to step the highlight through city buildings, army slots,
map locations and battle hexes. In menus either axis moves between choices.
Left-click confirms, just like Fire. Right-click acts like Select, including
opening the battle menu or backing out of a popup. If your adapter lacks
the second button, use Escape or Select. Both mice use eight quadrature
transitions per step.

The driver in `city/mouse.inc` polls during frame waits and uses the existing
selection as the cursor. Run `python3 tools/test-mouse.py` from `atari/city`
after building. Test signals follow the Amiga and ST phase sequences in
[Atari800 input.c](https://github.com/atari800/atari800/blob/master/src/input.c).
These tests model port input and do not measure physical device timing.

## The Crooked Crown

Open **Barracks → Tavern - Hear Rumors** from the city, even on the first
turn. Each visit reveals one rumor. Fire, Enter, Space, Escape or Select
returns you to the Barracks. Come back for the next rumor. After the sixth,
the stories repeat. Visiting costs
nothing and leaves the encounter seed alone. A new campaign starts with
the prince and his two arena notices.

The six stories and the tankard sign live in `city/tavern.inc`. The text
area fits eight lines of 36 characters per story. From `atari/city`, run
`python3 tools/test-tavern.py --screens /tmp/crown-preview` after building
to check both VBXE mappings and capture the Barracks and each page.

## Standalone cartridge

Mount [prince-and-the-nymph.car](prince-and-the-nymph.car) as an AtariMax
8 Mbit cartridge (CAR type 42) on an XL/XE with 64 KiB RAM and VBXE FX.
On Windows you can also run `run-prince-and-the-nymph.cmd -Cartridge`
with your existing Altirra VBXE profile. No disk is needed.

The loading bar advances before and after the three introduction screens.
Press and release Fire, Enter or Space on each screen. In town, use the
dock or Escape/SELECT to **SAVE RAM** or **LOAD RAM**. The one checkpoint
lasts only for the current session. Resetting or powering off loses it.
Use the boot ATR edition for persistent saves.

From `atari/city`, run `python3 tools/build-cartridge.py` with MADS on PATH
and liblz4 installed. This assembles the current game using the existing
generated assets. Run `sh build.sh` first after changing art or data, or
to generate the symbol file for the py65 tests. Run
`python3 tools/test-cartridge.py` to exercise the ROM, compare the city
and all twelve pictures, and check the RAM checkpoint without disk access.

## Earlier prototype notes

The native **[Greenhaven city screen](city/README.md)** is available separately
as [city/city-vbxe.xex](city/city-vbxe.xex): five selectable building plots,
three visual tiers per building, separate building and recruitment actions,
and five selectable army slots with unit upgrades and dismissal refunds. Duplicate fighters are allowed in all five slots. The city now enters its own
colorful VBXE battle view, with twelve contracts, rewards and region unlocks. It uses replaceable colorful fantasy PNG components. The battle
prototype below remains independently runnable.

Select the city's top-center wall gate and press Fire for the encounter map;
select its lower-left arch with the sunlit green landscape to return. Both
screens use the same controls.

This is a native 6502/MADS port of the browser prototype in `../web`. It uses
the same deliberately small data model: a fixed 7×6 odd-row hex board, byte
arrays for terrain and units, four table-driven battles, and deterministic
enemy turns.

## Implemented

- flicker-free 320×200, 256-colour VBXE FX overlay using two 64 KB
  framebuffers and an XDL swap at vertical blank;
- the exact reduced grass tile and six-frame sprite sheet used by `../web`,
  converted to palette-indexed VBXE data at the web renderer's 28×46
  nearest-neighbour display size and embedded in the XEX;
- four battles and the web version's hero/enemy statistics;
- knight and archer heroes, minibeasts, skeleton warriors, skeleton archers,
  ogres, bats, imps, and the warlock;
- two-action hero turns: move one hex and then move, attack, or skip;
- direct two-hex movement consumes the complete turn;
- darker radius-one movement fields after the first step;
- tapered grass-textured hexes: 84% brightness for the initial range and a
  closely related 82% for final one-step choices;
- white bracket cursor on empty and occupied cells, changing to red only for a
  valid enemy target;
- original-style lower HUD with pixel `SKIP`/`FLAG` labels plus movement,
  sword-damage, heart, and HP indicators; hovering any unit shows that unit's
  statistics;
- melee and ranged attack validation (only archers/ranged units shoot);
- automatic hero order and deterministic enemy phase;
- warlock imp summoning in battle 4;
- active-hero pixel bounce and attack-target cursor;
- pixel-stepped movement animation for heroes and enemies, with enemy actions
  played sequentially;
- an eight-frame hit flash that makes melee and ranged attacks readable;
- VBXE detection at both `$D6xx` and `$D7xx`.

The complete frame is always assembled in the hidden buffer. A cached textured
background is restored with one blit, dynamic graphics are added, and the XDL
switches buffers at vertical blank. The displayed buffer is never changed while
VBXE scans it. Units and trees are transparent VBXE blits from the original web
sprite sheet; darker movement hexes, cursor, HP bars, and hit flashes are native
overlays. No PNG decoder or runtime asset files are required on the Atari.

## Build

Requirements: MADS 2.x as `mads`, plus Node.js for generated lookup tables.

```sh
./build.sh
```

This creates `heroes-vbxe.xex`, a listing, a label file, `battle-data.inc`,
`assets.bin`, and `asset-palette.inc`. Asset generation reads the original PNGs
directly using Node's built-in zlib support; it has no third-party dependency.

## Controls

- Joystick: move the hex cursor
- Fire: move or attack the selected cell
- Space: skip the active hero
- `1` / `2`: previous / next battle
- `R` or SELECT: restart the current battle

The program requires a compatible VBXE FX 1.2x core.
