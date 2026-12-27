# Maszynka do mięsa for the Atari 130XE

Formerly *Operation Carnage*, an Atari adaptation of the DOS game of that name by Midnight Synergy.

Use a stock 128 KB Atari 130XE with BASIC disabled, joystick in port 1, standard graphics and one POKEY. Both editions contain all 94 campaign rooms and all their scheduled enemies across eight sectors. No VBXE or cartridge is required. PAL is the tested configuration.

## Choose a format

- **Maszynka-130XE.xex** loads the entire campaign at startup. Use an XEX loader that supports INITAD segments and leaves 130XE extended memory available. No further disk reads are needed.
- **Maszynka-130XE.atr** is a bootable 90 KiB single-density image. Mount it as D1, remove any cartridge, hold OPTION during power-on to disable BASIC, then release OPTION. Keep the disk mounted. A progress bar appears while the engine and common graphics load. Each room uses two additional sectors on the first visit. The room remains cached in extended RAM until reboot. The game only reads from disk. If a sector read fails, check D1 and press START to retry.

Both editions rebuild the playfield and generate drawing routines between rooms. The loading time varies with the size of the enemies. The disk version adds drive time. Neither version accesses the disk during combat.

## Run in Altirra

From this directory under WSL, use `./run.sh` for the standalone XEX or `./run.sh -Disk` for the boot disk. From PowerShell use `.\run.ps1` or `.\run.ps1 -Disk`. If needed, pass `-AltirraPath` with the full Windows path to Altirra64.exe. The launcher uses an independent PAL profile per format and copies the selected image into the local Altirra launch directory. Alternatively open an image directly with a 128 KB XL/XE profile and BASIC off.

## Controls and progress

- On the title screen, use Left and Right for sector and Up and Down for Easy, Normal, Hard or Mayhem. Difficulty changes recovery time after damage, enemy fire and the timing of boss attacks. Fire starts the game. Hold SELECT for the supply guide.
- Move in eight directions. Hold Fire to keep aiming in the same direction while moving. OPTION cycles among the cannon, plasma and flame weapons that have ammunition. SELECT or Shift releases a scatterbomb. START pauses and resumes. Press M to toggle music.
- Clear all waves, then move into a flashing exit. Watch for warning lights at tunnels. The loading banner identifies the sector and room.
- Pause to read your four-digit room password. Press OPTION on the title screen, use Left and Right to select a digit, change it with Up and Down and press Fire. An exclamation mark means the code is invalid. OPTION cancels. These room codes work in both Atari editions. Restarting from a password gives you a fresh loadout.
- At game over, Fire spends one of three continues to restart the current room with three lives and a reset score. Move Left to return to the menu. The session high score survives a new run until the machine is reset.

## Field supplies

Walk over a drop to collect it. Plasma and flame have separate stores. Each pickup adds 60 shots up to a limit of 99, and automatically selects the weapon. The cannon has unlimited ammo. Fire the flamethrower into approaching enemy shots to intercept them.

| Pickup | Effect |
|---|---|
| Health | Restores health to ten points |
| Triple, damage, rapid | Three directions, stronger shots or shorter firing delay |
| Plasma, flame | Special weapon and ammunition |
| Bomb | Adds one scatterbomb, up to nine |
| Shield | A ring protects the player for a limited time |
| Killer | A satellite orbits the player, shooting independently |
| Megabomb | Immediately damages all active enemies and clears hostile shots |
| 1 Up | Extra life, up to nine |
| Bonus | Adds 2,500 points |

The HUD counts queued enemies as well as active ones. T, D, R and K show an active timed weapon boost or the Killer drone. The lower row shows health, wave progress or boss health, and temporary protection. A new timed power-up replaces the previous one.

## Boss fights

Each of the eight bosses has four stages. Aim up and hold Fire to strafe while shooting. Follow the glowing target. Shots through the armour do no damage. The dotted line follows you briefly, then locks in place. Move clear before the beam fires. In the last two stages the beam sweeps sideways, so leave a wider gap. Finish any remaining escorts to open the exit.

| Room | Code | HP | What to watch for |
|---|---|---:|---|
| 1I | `5109` | 200 | The shoulder target changes sides at 140, 80 and 40 HP. A second volley follows the dive. |
| 2N | `5923` | 100 | Ten reinforcements arrive from above, up to five at once while the walker is active. |
| 3W | `4737` | 80 | Shoot through gaps in the rotating swarm to hit the lead star. |
| 4O | `6752` | 160 | The winged boss dives low and alternates between wide salvos and a fan. Five attackers enter, up to two at a time during the boss fight. |
| 5I | `5561` | 120 | Shots from opposite sides cross under the boss. Move out of their path before they converge. |
| 6O | `6576` | 80 | The drone crosses the arena when it changes stages. Watch for pursuing escorts. |
| 7F | `9782` | 120 | Four sentries strafe and fire while the fast drone switches between crossfire and falling columns. |
| 8L | `4194` | 250 | Destroy the three gun pods and dodge a pair of mirrored beams. The surviving pods detach when the core falls. |

These encounters were designed for the Atari editions. In particular, 3W uses the original star and its swarm as a boss formation. The original DOS behaviour of that encounter has not been verified.

## Memory and disk layout

| Area | Purpose |
|---|---|
| $0700–$097F | Resident boot and sector reader in the ATR edition |
| $1000–$3FFF | Engine, sprite descriptors, room generator and 6502 code generator |
| $4000–$77FF main RAM | Precompiled player, explosions and exits |
| $7800–$7BFF main RAM | Player/missile graphics for the glowing target, sight and laser |
| $8000–$8FFF | Game state, screen change lists, HUD, room metadata and cache flags |
| $9100, $B100 | Alternating 3,840-byte playfields |
| $A000 | Clean room bitmap used to restore changed spans |
| Extended bank 0 | 15,775 bytes of room slots, indexes and compressed menus |
| Extended bank 1 | 14,875-byte address range for graphics, wall tables, menus, music, extra gameplay code and sector patterns |
| Extended bank 2 | 2,672 bytes of pickup code and data plus up to 12,268 bytes of enemy code |
| Extended bank 3 | 3,508 bytes of pickup code and data plus up to 12,597 bytes of enemy code |

The upper bounds for the four extended banks total 61,536 bytes including alignment gaps and generated code. The loader checks for independent banks. The OS remains enabled. The title and guide reuse display RAM. Sector 1 starts the five-sector bootstrap. The ATR stores the campaign at sectors 533–720, two 128-byte sectors per room. It is a raw boot disk without a DOS file directory.

## Rebuild and verify

Keep the sibling standard and xe directories together. Install MADS, Python 3, NumPy, Pillow and DejaVu Sans Bold. Supply the original ocfull.zip one level above both directories, or set ARCHIVE to its absolute path. Run `./build.sh` from xe. The XEX files in gen are build intermediates. Use the two images next to this README to play.

With py65 installed run `python3 verify.py`, `python3 verify.py --disk` and `python3 bench.py`. The verification bus executes the loaders and game and substitutes an in-memory sector read for OS DSKINV. It checks room images, metadata, generated enemy routines, pickups, menus, exits, controls, screen restoration and disk cache use. The benchmark excludes video DMA, interrupt and disk overhead.

Run `python3 boss_test.py` and `python3 boss_test.py --disk` to check the first boss. Both tests start in room 1I, check that stationary fire from the entrance cannot win, then clear all four stages with joystick input and the standard cannon and enter room 2A.

Run `python3 features_test.py` and `python3 features_test.py --disk` for the joystick code screen, continues, audio registers, inventory and bonus effects.

Run `python3 guardians_test.py` and `python3 guardians_test.py --disk` to check all eight bosses. Append a sector number to test one encounter. These tests run game logic at every step and sample rendering periodically. They check stationary fire, a moving cannon-only clear, surviving escorts, the exit and the final victory screen.

Run `../test.sh` to run the checks for this edition and the 64 KB cartridge side by side.

Run `python3 renderer_test.py` to compare rapid boss movement against a full background redraw, pixel by pixel.

## PAL performance

I counted completed gameplay buffer swaps over 200 PAL refreshes in Altirra with 128 KB, standard graphics and BASIC disabled. Each test jumped to the encounter, waited 110 refreshes for loading and held the standard cannon button without moving. Each sample covers approximately four seconds. The earlier build is the 63,085-byte XE executable. The new 3W encounter replaces a swarm and the redesigned escort schedules also affect the workload.

| Room | Earlier FPS | Updated FPS |
|---|---:|---:|
| 1I | 25 | 50 |
| 2N | 22.25 | 50 |
| 3W | 50 | 50 |
| 4O | 25 | 50 |
| 5I | 50 | 50 |
| 6O | 50 | 50 |
| 7F | 50 | 50 |
| 8L | 17 | 50 |

For a second test I ran the new ATR in Altirra. A scripted joystick followed the active core, dodged the tracking beam and held Fire. The table includes every two-second window up to and including the first one with zero boss health. It excludes later time waiting by the exit. FPS varies with scene complexity and input. These figures are emulator observations.

| Moving test | Seconds sampled | Average FPS | Lowest two-second average |
|---|---:|---:|---:|
| 4O | 16 | 48.4 | 40.0 |
| 8L | 24 | 49.1 | 42.5 |

The counters and scripted controls were installed in emulator memory for measurement only. The released game contains neither.

## Rendering

In open boss arenas the large sprites have an opaque border sized for the maximum four logic steps between uses of a screen buffer. The redraw itself removes the previous silhouette. On defeat, the normal restore path runs again. The 130XE compiles only the sprite variants needed by each room. ANTIC interrupts change the accent colour twice during the playfield, while hardware players render cores and beams independently of the bitmap.

The 64 KB cartridge shares these boss encounters and all gameplay code. Dense waves and very large bosses can still take more than one refresh. Altirra testing used accelerated disk I/O. Physical hardware and a complete playthrough remain untested.

Original game by Midnight Synergy. This adaptation uses simplified four-colour graphics, movement, collision and sound effects. The title and boss themes are new POKEY compositions. The DOS soundtrack, speech, cutscenes and original passwords are omitted.
