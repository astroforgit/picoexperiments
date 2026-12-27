# Operation Carnage • Atari XL/XE

Open **carnage-xl.car** as an AtariMax 8 Mbit cartridge (CAR type 42). Use a 64 KB 800XL or XE, standard ANTIC/GTIA, one POKEY and joystick port 1. No VBXE, extended RAM or disk files are needed. PAL is the tested configuration.

## Playing

Move left or right on the title screen to choose a starting sector from 1 to 8. Sectors 1–4 are Alien Fortress. Sectors 5–8 are Alien City. The two episodes form a continuous campaign. Press Fire to begin. Hold SELECT on the title screen to view the Field Supplies guide. Release it to return. During play SELECT still triggers a bomb.

## Field supplies

Drops are framed with a moving glint. The cross restores armour, three arrows give spread fire, the up arrow boosts damage and chevrons speed up firing. Lightning supplies plasma, a flame supplies fire, the round bomb adds a bomb to inventory and the shield grants temporary protection. Walk over an icon to collect it.

- Move in eight directions. Hold Fire to shoot and keep your aim locked while moving.
- SELECT or Shift uses a bomb against enemies currently on screen.
- OPTION toggles the last collected special weapon and the standard cannon.
- START pauses and resumes play.
- Clear every wave, then walk onto a flashing double-chevron exit. Multiple markers lead to different rooms.

The top line shows the room, lives (L), bombs (B), remaining foes including reinforcements (F), weapon, special ammunition and score (SC). T, D and R show triple shot, extra damage and rapid fire. The adjacent digit counts down in 32-tick units.

The second row tracks your health and the fraction of the wave left. During a boss fight the centre meter follows the boss instead. SHIELD shows the remaining protection after entry, a hit or a shield pickup, also in 32-tick units. Pickups play a short chirp and briefly replace the wave bar with the item name. The room-clear fanfare and EXIT OPEN indicate that you can leave.

## Source and build

The executable cartridge runs by itself. To rebuild, supply your own copy of the DOS game as ocfull.zip one directory above this folder or set ARCHIVE to its path. The archive is not part of the repository. Run ./build.sh under Linux or WSL with Python 3.8+, NumPy, Pillow, DejaVu Sans Bold and MADS. The launcher ./run.sh uses the nearby workspace's AltirraTools module, Altirra executable and stock profile template. Outside that workspace open the CAR directly. The gen/game.xex intermediate holds ROM sections and is not a standalone executable.

The cartridge contains a 1 MiB ROM plus the 16-byte header. Banks 1–94 each contain one 160×96 ANTIC D playfield with double-height scanlines plus floor and encounter metadata. Banks 95–120 are available for sprites, 121 holds the supply guide, 122–124 hold ANTIC E menu screens, and 125–126 store the tables and program copied into RAM at startup. The final page of each bank holds the boot routine and vectors. The renderer uses two screen buffers at $4100 and $6100, two native text status lines and compiled sprites for every size including bosses. The CPU restores only the rectangles touched on the previous use of each buffer.

## Arcade graphics and performance

The new arcade.png sprite sheet was generated for this edition. convert.py turns it into four-colour Atari art at build time. pickups.py holds the supply icons. The desktop image is only a build input. The cartridge contains all graphics.

The 6502 draws bullets directly, keeps a separate erase list for them, precomputes hitbox sizes at spawn, tracks the highest occupied enemy slot and caches HUD fields. The simulation can advance twice when the previous frame took longer than a TV refresh. Run python3 bench.py to measure CPU work in the five main routines. It averages 14 updates after warmup in a scripted horizontal firing lane. The values below are cycles per update, excluding ANTIC bus steals, interrupts and waiting for refresh. They do not measure display FPS.

| Sustained cannon fire | Prior arcade build | Current build |
|---|---:|---:|
| 2 enemies | 8,446 | 6,734 |
| 12 enemies | 22,118 | 19,023 |
| 24 enemies | 38,642 | 33,895 |

The separate boss probe averages eight updates starting at room entry. Drawing alone in 1I dropped from 38,184 to 20,378 cycles and in 8L from 85,601 to 45,326 cycles. Large encounters can still exceed one refresh.

## Verification and limits

Run python3 verify.py with py65 after building. The test boots the ROM, exercises menu and joystick inputs, weapons, pause and progression to room 1B, then checks all 94 room loads, enemy totals, exit destinations and sprite restoration. It also exercises the item guide, all eight pickups and their animation phases, the boss meter and room-clear sound. The bus rejects access to the VBXE register pages. Altirra testing used a PAL 800XL with 64 KB and expansion devices cleared. No physical hardware test or full playthrough has been performed.

The graphics use four colours per sector, reduced horizontal resolution and fewer animation frames. Frame rate drops with large sprites or many enemies. The gameplay is adapted from the prior 6502 port, with simplified movement, collision, bosses, items, scoring and POKEY effects. Original DOS music, speech, cutscenes, passwords and some special encounters are omitted. Original game and artwork by Midnight Synergy.
