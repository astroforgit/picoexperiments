# Into the Dark — Atari title menu

The native XEX now opens on a 256 × 192 monochrome title illustration with
New Game, Options and Credits. The illustration follows the supplied cover
composition and uses the current ship-2 Twin-engine fighter as its reference.

- Joystick up/down, W/S, or Atari up/down arrow keys: select.
- Fire or Return: activate. Escape: return from a submenu.
- Options: toggle sound effects; view the gameplay controls. Sound settings
  persist between games until the executable is reloaded.
- New Game starts a fresh game directly in flight; game over returns here.
- Finishing all eight sectors opens Credits.

`art/into-the-dark-title.png` is the generated source, with its exact prompt in
`art/into-the-dark-prompt.txt`. `title_assets.py` converts it to one-bit pixels;
`title-preview.png` is a native-resolution preview enlarged without filtering.
The small font is rendered using DejaVu Sans Mono (system package fonts-dejavu).
The gameplay ship is unchanged.

`title.asm` runs in the retired title-music area, $E460–$E7A3. Its bitmap decodes
into $8000–$97FF and is rebuilt whenever the page changes, including after game
over. The display list occupies $C010–$C0D9. Menu state is $C0E0–$C0E8; $C0E7
accepts one diagnostic input and clears itself (1 up, 2 down, 3 select, 4 back).
The compressed art uses $C362–$CDFF; the font and submenu text use $D800–$DABF.
Old stage-text writes and the old completion screen are bypassed so they cannot
corrupt these resources. Native gameplay initialization and sector progression
are retained. The sound toggle gates POKEY output while the sequencer advances.
Moving the selection updates only the old and new highlight rows, with display
DMA continuously enabled. Sound changes update only the highlighted ON/OFF label.

The original RLE loader is retained. Its input segment extends by 2 KB to $BAFF,
strictly below the loader at $BB00. Explicit blocks fill the original resource
gaps at $C7EA, $DA8C and $E460; they load in a third loader pass (see README,
*Memory*). Every output block is replay-verified during build.

Build: `./diabolic/build.sh`

CPU verification: `PYTHONPATH=diabolic python3 -m unittest diabolic/test_title.py diabolic/test_build.py`

Altirra: `diabolic/verify-emulator.ps1 -CheckTitle` captures all menu pages and
starts gameplay using the normal menu input handler. Existing gameplay checks
also select New Game before exercising their diagnostic waves.

Difficulty defaults to Easy. Options → Difficulty cycles Easy, Normal and Hard.
See [DIFFICULTY.md](DIFFICULTY.md) for the gameplay settings and native tests.
