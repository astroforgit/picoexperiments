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
* Story pictures and music are left out by design. Where a story picture
  appears, only its text is shown. The opening slideshow (pictures, music
  and narration) is skipped; the title screen comes first.
* Sound effects: the digital clips of `KXEFF0.VOL`, resampled to 5.8 kHz,
  4-bit, played by a POKEY timer IRQ straight from the cartridge
  (`tools/sfx.py`, `src/sfx.asm`). The long voice clips of `KXEFF1.VOL` are
  left out.
* Saving and loading are not done yet.

## Build and run

Copy the DOS game files (`KX*.VOL`, `KXASC.VOL`, `kx.exe`) into this
folder; they are not in git. Then:

```sh
./build.sh            # -> kxentar.car   (Python 3 with numpy and Pillow, MADS)
./run.sh              # build, then run in Altirra and save gen/alt/boot.png
python3 tools/shot.py 60   # headless: boot, 60 frames, gen/shot.png
```

## Cartridge layout

| Bank | Contents |
|---|---|
| 0 | `src/boot.asm`: copies the program into RAM |
| 1-2 | program (6502 code), copied to RAM at start |
| 8-22 | sound effects (`tools/sfx.py`) |
| 30, 31 | code overlays, run from the cartridge (`src/far.asm`) |
| 32+ | data: graphics converted for VBXE, maps, scripts, text |

Every bank ends with the same 16-byte stub at `$BFF0` (select bank 0, jump
to `$8000`) and the cartridge vectors, so the cartridge starts whichever
bank is selected at power on. Data is stored in `$8000-$BEFF` of each bank
in whole pages, so copies into VBXE memory run a page at a time.

Memory while running: the OS ROM is off. Program code is at `$0800-$5FFF`,
buffers at `$6000-$6FFF`, the MEMAC window into VBXE memory is at
`$7000-$7FFF`, the cartridge window (overlays, data) is at `$8000-$BFFF`,
and the game's variables and script heap are under the OS ROM (`$C000-`).
Every bank switch writes the bank number to `cbank` first, so the sound
IRQ can select a sample bank and return to the program's bank.

## Status

Playable from the title screen: towns and dungeons, dialogue, chests,
random battles (real-time engine, spells, items, run away, level up, game
over), shops, inns, the item, magic, status and equipment menus, the
earthquake scenes and the ending credits.

Not done: saving and loading (File menu, "Restore game"), music, story
pictures (they wait for redrawn art), the opening slideshow, the bonus
gallery and the Japanese name entry.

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
