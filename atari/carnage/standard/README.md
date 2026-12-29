# Maszynka do mięsa • Atari XL/XE

Formerly *Operation Carnage*, an Atari adaptation of the DOS game of that name by Midnight Synergy.

There is a second edition with new graphics, a space station with an orange hero: [Stacja](../station/README.md).

Open **maszynka-xl.car** as an AtariMax 8 Mbit cartridge (CAR type 42). Use a 64 KB 800XL or XE, standard ANTIC/GTIA, one POKEY and joystick port 1. No VBXE, extended RAM or disk files are needed. PAL is the tested configuration.

The cartridge has the same gameplay as the 130XE edition: music, four difficulty levels, continues, room passwords, twelve pickups and eight boss fights. Rooms appear at once, with no loading.

## Playing

On the title screen, Left and Right choose the sector and Up and Down choose Easy, Normal, Hard or Mayhem. Fire starts. Hold SELECT for the supply guide. Sectors 1–4 are Alien Fortress, 5–8 are Alien City, and they form one campaign.

- Move in eight directions. Hold Fire to shoot and keep your aim locked while moving.
- SELECT or Shift uses a scatterbomb. OPTION cycles through the cannon, plasma and flame weapons that have ammunition.
- START pauses and shows the four-digit code of the room. M switches the music on or off.
- Clear every wave, then walk onto a flashing exit. Some rooms have more than one.
- To use a room code, press OPTION on the title screen, pick a digit with Left and Right, change it with Up and Down and press Fire. Codes also work in the 130XE edition.
- After losing, Fire uses one of three continues to restart the room. Left returns to the menu.

A loaf beside a door marks the quieter way, a cleaver the harder one with a weapon waiting. If the room is empty, the next wave comes at once. A big monster crossing the room with an escort is a courier: stop it on its way for 1,000 points.

## Field supplies

Walk over a drop to collect it. Health refills armour. Triple, damage and rapid improve the gun for a while. Plasma and flame add 60 shots each, up to 99, and are stored separately. Flame also burns away enemy shots. There is an extra bomb, a temporary shield, a Killer drone that fires by itself, a megabomb that goes off at once, an extra life and a 2,500-point bonus.

## Bosses

Each sector ends with a boss that has four stages. Only the glowing target takes damage. The dotted line follows you, then locks before the beam fires, so step aside. The [130XE guide](../xe/README.md#boss-fights) describes each fight.

The top line shows the room, lives (L), bombs (B), remaining enemies (F), weapon, ammunition, active boost and score (SC). The second line shows health, the rest of the wave or boss, and SHIELD, or a boss warning.

## Source and build

The executable cartridge runs by itself. To rebuild, supply your own copy of the DOS game as ocfull.zip one directory above this folder or set ARCHIVE to its path. The archive is not part of the repository. Run ./build.sh under Linux or WSL with Python 3.8+, NumPy, Pillow, DejaVu Sans Bold and MADS. The launcher ./run.sh uses the nearby workspace's AltirraTools module, Altirra executable and stock profile template. Outside that workspace open the CAR directly. The gen/game.xex intermediate holds ROM sections and is not a standalone executable.

The cartridge contains a 1 MiB ROM plus the 16-byte header. Banks 1–94 each contain one 160×96 ANTIC D playfield with double-height scanlines plus floor and encounter metadata. Banks 95–119 are available for sprites. Bank 120 holds the shared feature code (../xe/modules.inc), which runs in place. Its variables are at $0600. Bank 121 holds the supply guide, 122–124 hold ANTIC E menu screens, and 125–126 store the tables and program copied into RAM at startup. The final page of each bank holds the boot routine and vectors. The renderer uses two screen buffers at $4100 and $6100, two native text status lines and compiled sprites for every size including bosses. The CPU restores only the rectangles touched on the previous use of each buffer.

## Arcade graphics and performance

The title picture and all 34 monsters are drawn for their exact size (../art, rules in ../ART-BRIEF.md, check with ../art/check_art.py). arcade.png supplies the player and the walls. convert.py turns it into four-colour Atari art at build time. pickups.py holds the supply icons. The desktop image is only a build input. The cartridge contains all graphics.

The 6502 draws bullets directly, keeps a separate erase list for them, precomputes hitbox sizes at spawn, tracks the highest occupied enemy slot and caches HUD fields. The simulation can advance twice when the previous frame took longer than a TV refresh. Run python3 bench.py to measure CPU work in the five main routines. It averages 14 updates after warmup in a scripted horizontal firing lane. The values below are cycles per update, excluding ANTIC bus steals, interrupts and waiting for refresh. They do not measure display FPS.

| Sustained cannon fire | Previous cartridge | Current build |
|---|---:|---:|
| 2 enemies | 6,734 | 6,984 |
| 12 enemies | 19,023 | 18,802 |
| 24 enemies | 33,895 | 33,246 |

The boss probe averages eight updates from room entry. Boss art now carries a black border that erases its own trail, so drawing takes about half the time: 10,943 instead of 20,378 cycles in 1I and 17,711 instead of 45,326 cycles in 8L. Up to five explosions can be on screen together. Large encounters can still exceed one refresh.

## Verification and limits

Run ../test.sh with py65 after building both editions. It runs all checks side by side: verify.py plus the feature, renderer and boss tests shared with the 130XE edition. playroom.py lets a bot clear the rooms of own_rooms.py. soak.py feeds random input to chosen rooms. altirra.py takes muted screenshots in the emulator.

verify.py boots the ROM, exercises menu and joystick inputs, weapons, pause and progression to room 1B, then checks all 94 room loads, enemy totals, exit destinations and sprite restoration. It also exercises the item guide, all eight pickups and their animation phases, the boss meter and room-clear sound. The bus rejects access to the VBXE register pages. Altirra testing used a PAL 800XL with 64 KB and expansion devices cleared. No physical hardware test or full playthrough has been performed.

The graphics use four colours per sector, reduced horizontal resolution and fewer animation frames. Frame rate drops with large sprites or many enemies. The gameplay is adapted from the prior 6502 port, with simplified movement, collision, bosses, items, scoring and POKEY effects. Original DOS music, speech, cutscenes, passwords and some special encounters are omitted. Original game and artwork by Midnight Synergy.
