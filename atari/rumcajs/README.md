# Rumcajs for Atari VBXE

Run `./run.sh` in this folder to open `rumcajs.xex` in Altirra. The executable starts at the same point as *Captain Neat-O Time Nexus* by Paranoid Cactus. The six connected areas follow the cartridge's exploration order with revised mine passages, footholds and key placements. Rumcajs and the four opponents use the artwork in `sprites/`. Outdoors, the forest painting scrolls left and right at one quarter of the camera speed. Its horizon stays fixed during jumps, climbs and falls.

## Controls

| Input | Action |
| --- | --- |
| Joystick left or right | Move. Rumcajs accelerates and coasts when released. |
| Up or Shift | Jump. Hold for more height. Up operates a nearby switch when standing at its base. Shift lets you jump beside a switch. |
| Fire | Fire the pistol. Rumcajs starts armed. Press again for another shot. |
| Down | Hold to kneel and duck under shots. Add Left or Right to crawl. Release Down to stand. |
| Down + Shift or second trigger | Drop a bomb after collecting bombs. |
| Start | Return to your saved checkpoint. |
| Hold Select | Show the number of secrets discovered. |

Land on a walking spider or beetle to defeat it and bounce. Side contact costs a heart. The two guardians keep their own combat rules.

Human guards patrol up to five tiles either side of their starting point. When one raises a pistol, hold Down to duck or jump over the shot. If the guard ducks your first shot, fire again as soon as the pistol is ready. You can also stomp a guard.

Ravens dive toward you and bats drop from cave ceilings. Jump as they descend or shoot them when they reach pistol height. A yellow strip warns that spikes are about to extend. Jump over them or wait for the metal points to retract.

Collect hearts to restore health. Every hundred gems increase the heart capacity. Keys fit particular locks. Switches move gates and platforms, and bombs can open cracked blocks. Checkpoints and area transitions save progress for the current play session.

## Cartridge and build

The reference cartridge is `insp/neatonexus-3.p8.png`. Its decoded Lua, editable PICO-8 cartridge, sprite sheet, sprite flags, sound effects, music, packed map and six decoded block lists are under `insp/neatonexus/`. The original game encodes most of its world as block records. `levels.json` contains those records in cartridge order, before the game's area-order mapping.

`./build.sh` uses Python 3, Pillow, cc65 and MADS. It extracts the cartridge with the archive's existing decoder, builds the terrain and artwork, and assembles the native executable. `nexus/game.c` handles gameplay, and `nexus/render.s` handles the VBXE tile cache, blitter and display. The terrain uses 128 by 120 logical pixels. The VBXE composes a 256 by 240 display so characters retain every pixel of the standalone artwork. The PICO-8 original shows 128 by 128. Velocity uses 8.8 fixed point. Decorative tile variation is seeded at build time, and POKEY plays action sound effects.

After building, run `python3 tests/nexus_smoke.py` from this folder for the emulator checks. The tests drive the opening through the joystick, then use individual encounters to exercise area transitions, weapons, locks, platforms, checkpoints and boss rules.

## Level editor

Run `./editor.sh` and open http://localhost:8743. Select an area, pick a brush, and click **Place brush**. Drag a rectangle for terrain or a platform. In Select mode, drag a record to move it or enter its tile coordinates and dimensions. Alt-click cycles through overlapping records. **Save** writes the editable six-area project to `nexus/levels.json`. **Build XEX** saves and rebuilds the executable used by `./run.sh`. The extracted cartridge records remain in `insp/neatonexus/levels.json`.

Use **Play area** in the level editor to play the current draft directly in your browser. The opening forest starts at the usual spawn. Other areas start near their left entrance. The playtest builds a temporary copy of all six areas so you can test unsaved changes and cross area boundaries. Use the arrow keys to move, jump and operate switches, Space to shoot, and Down + Shift to drop an unlocked bomb. P pauses and Esc returns to editing.

The **Flying enemies and traps** brush places a raven or bat three cells above its attack floor, or spikes directly on the floor. Put the bat just under the ceiling and leave a clear diving lane. Place the marker in the cell immediately above the floor for spikes.

Run `node tests/encounters.cjs` after building to exercise the campaign placements. It stages each approach 34 pixels away, walks toward the hazard, then tries 28 start times for a held jump. Success requires landing beyond the hazard without damage. The spike tests also cross during the retracted phase. The test assumes the current campaign's floor heights and directions. Add `--web` to check the editor build.

Open **Tested paths** in the editor for the nine stages of the winning run. After building, run `node tests/campaign_replay.cjs` to replay the recorded joystick inputs against the Atari executable. With the editor running, add `--web` to check the Play area build against the same replay.
