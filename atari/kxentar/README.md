# Knights of Xentar for Atari XL/XE + VBXE (work in progress)

An Atari port of the DOS RPG *Knights of Xentar* (Megatech, 1994). It is a
**MegaCart 4 MB** cartridge (CAR type 63) and needs a VBXE FX core and
64 KB of RAM.

The port runs the game's own scripts and uses its own graphics:

* The scripts in `KXICP.VOL` hold the story, battles, shops and menus. They
  are tokenized C. `tools/icp.py` parses all 162 of them, `tools/kxc.py`
  compiles them to a compact bytecode and `src/vm.asm` runs it. The game's
  native code (the host functions the scripts call: maps, walking, text
  windows, menus, the real-time battle engine, shops) is rewritten in 6502.
* The pictures in the `.VOL` files are decoded by `tools/gph.py`. They are
  shown in VBXE HR mode (640 pixels, 16 colours, the original palette) with
  half the original 480 lines.
* All the pictures are on the cartridge, story pictures included, most of
  them compressed (below), except the opening's. Music is left out.
* The opening is a separate program, `kxintro.xex` (`tools/intro.py`,
  `src/intro.asm`); the cartridge starts at the title. It shows the 19
  pictures of the original opening in its order, each with its text drawn
  in the game's font where the original's text picture was. Each stays at
  least 1.5 times the original's time (which was set for the spoken
  narration) and at least 3 s plus 60 ms a letter; a key or fire goes on,
  Esc ends. The OS XEX loader brings the next picture while one is shown.
* Text uses DejaVu Sans drawn for the 640x200 pixels (`tools/pfont.py`).
* Picture compression: KZ, an LZ format with Elias-gamma codes and
  row/column offsets (`tools/kz/kz.c`, built with gcc by the build;
  results cached in `gen/kzc`). The 6502 decoder (`src/kz.asm`, in RAM at
  `$FC00`) writes literals through the MEMAC window and copies matches with
  the CPU (same 4K window) or the blitter. A per-set match penalty trades
  size for speed (`media.KZ_PEN`): story pictures take about 2-4 s to
  appear, battle cells about 1 s; faces and the dialogue boxes are kept
  raw. The standard build uses 244 banks and the 26-scene censored build uses 250.
* `scenes.json` holds the choices for each story picture: censor (only
  with `KX_CENSOR=1 ./build.sh`: the original stays off the cartridge and
  the area black; by default every picture goes on), replace
  with another picture
  number, or replace by text (the game leaves the picture blank and draws
  the text at the bottom). `textonly` marks the pictures that are only
  text. Edit it with `python3 tools/cutscenes.py serve`, then open
  http://localhost:8765/ (a local page of every story picture with its
  dialogue; it needs `art/` from `tools/export_art.py`).
* Sound effects: the digital clips of `KXEFF0.VOL`, resampled to 5.8 kHz,
  4-bit, played by a POKEY timer IRQ straight from the cartridge
  (`tools/sfx.py`, `src/sfx.asm`). The long voice clips of `KXEFF1.VOL` are
  left out.

## Build and run

Copy the DOS game files (`KX*.VOL`, `KXASC.VOL`, `kx.exe`) into this
folder; they are not in git. Then:

```sh
./build.sh            # -> kxentar.car and kxintro.xex
                      #    (Python 3 with numpy and Pillow, MADS, gcc)
./build.sh --censored # -> kxentar-censored.car (requires local replacement art)
./run.sh --censored   # build and play the censored cartridge
./run.sh              # build, then open it in Altirra to play (sound on);
                      # ./play.sh does the same
./intro.sh            # build, then play the opening (kxintro.xex) in Altirra
./test.sh             # automated test: Altirra muted in debug mode, 100 frames,
                      # saves gen/alt/boot.png and closes
python3 tools/shot.py 60   # headless: boot, 60 frames, gen/shot.png
```

For the censored cartridge, run `python3 tools/export_art.py` once if
`art/manifest.json` is missing. Copy the replacement PNGs from the artwork
pack's `art/vbxe/` into `art/censored/`, keeping their filenames. The build
requires a valid indexed replacement for every cartridge scene marked
`censor` in `scenes.json`. These take precedence over general overrides.
The two cartridges share the original dialogue and save disk. The separate
intro XEX is built by the standard command.

Saved games (File menu, "Restore game" on the title) go to an ATR disk in
D1:, `saves/kxsave.atr` (not in git). `./run.sh` makes an empty one the
first time and mounts it read/write. The disk holds up to 40 saves: a
5-sector directory, then 16 sectors (2012 bytes, the PC's save file) per
save (`src/save.asm`). The Atari has no clock, so the save list shows the
date as zeros. Keep a copy of `saves/kxsave.atr` to back up the saves.

Found a bug while playing? In Altirra use File > Save State... and save it
in the folder `./run.sh` prints (`%TEMP%\kxplay`). Then
`python3 tools/bugstate.py NAME` loads it in Altirra, dumps RAM, VBXE
memory and the CPU registers into `gen/bugs/NAME.npz` (with the cartridge
and labels of the build that was played), and
`Atari.from_snapshot('gen/bugs/NAME.npz')` (tools/emu.py) continues from
there in the headless emulator.

After a fix, `python3 tools/carry.py NAME` moves that state into the new
build (`%TEMP%\kxplay\NAME-new.atstate2`, also copied to Downloads), so play
goes on from the same place. The game's data are copied as they are. The
program's variables, the PC and the return addresses on the stack go to
the same label + offset in the new build. Then it runs headless for a check.
Load it only in an Altirra started by `./run.sh` after the build: a save
state does not bring its cartridge. With an older cartridge still loaded,
the overlays write to the old addresses and break the game.

## Cartridge layout

| Bank | Contents |
|---|---|
| 0 | `src/boot.asm`: copies the program into RAM |
| 1-2 | program (6502 code), copied to RAM at start |
| 3-7 | fonts and initial VM data in the censored build |
| 8-23 | sound effects (`tools/sfx.py`) |
| 30, 31 (censored 24, 25) | code overlays, run from the cartridge (`src/far.asm`) |
| 32+ (censored 26+) | data: graphics converted for VBXE, maps, scripts, text |

Every bank ends with the same 16-byte stub at `$BFF0` (select bank 0, jump
to `$8000`) and the cartridge vectors, so the cartridge starts whichever
bank is selected at power on. Data is stored in `$8000-$BEFF` of each bank
in whole pages, so copies into VBXE memory run a page at a time.

Memory while running: the OS ROM is off. Program code is at `$0800-$5FFF`,
buffers at `$6000-$6FFF`, the MEMAC window into VBXE memory is at
`$7000-$7FFF`, the cartridge window (overlays, data) is at `$8000-$BFFF`,
and the game's variables and script heap are under the OS ROM (`$C000-`),
then the script call frames (`$FA00-$FBFF`) and the KZ decoder (`$FC00`).
Every bank switch writes the bank number to `cbank` first, so the sound
IRQ can select a sample bank and return to the program's bank.

## Status

Playable from the title screen: towns and dungeons, dialogue, chests,
random battles (real-time engine, spells, items, run away, level up, game
over), shops, inns, the item, magic, status and equipment menus, the
earthquake scenes and the ending credits.

"Exit to MSDOS" (System menu and title menu) is "Credits" here, a popup
with the port's credit (`tools/media.py` CREDITS, `tools/scripts.py`
SCRIPT_PATCH).

Not done: music, the bonus gallery and the Japanese name entry. The opening's dissolve effects
are plain copies.

## Controls

Joystick or keyboard. Arrows (or `- = + *`) walk and move in menus;
fire / Return selects; Space opens the command bar; Esc cancels, skips a
whole dialogue and runs from battles.

## Tools

| Tool | Purpose |
|---|---|
| `tools/vol.py` | reads `.VOL` archives; KXTXE text decoding |
| `tools/gph.py` | decodes the GPH pictures (LZ77 + Huffman, 16 colours) |
| `tools/hr.py` | conversion to VBXE HR (640x240) |
| `tools/icp.py` | ICP script parser; `python3 tools/icp.py N` lists script N |
| `tools/cart.py` | MegaCart 4 MB image |
| `tools/build.py` | the whole build |
| `tools/emu.py`, `tools/shot.py` | headless emulator (MegaCart + VBXE HR) |
| `tools/altirra.py` | runs the cartridge in Altirra from WSL, muted |
| `tools/sfx.py` | sound effects: Creative Voice clips to 4-bit POKEY samples |
| `tools/cutscenes.py` | story picture editor / viewer (`serve`), choices in `scenes.json` |
