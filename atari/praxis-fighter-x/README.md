# Infected Saturn for Atari XL/XE and VBXE

A native 6502 adaptation of Eric Billingsley’s single-stage PICO-8 shooter Praxis Fighter X. The port combines cartridge terrain and a new infected-Saturn title screen with a twin-boom player interceptor and alternate enemy hulls. The renderer uses its extended screen palette, tile-colour passes and cached sprite poses. The VBXE blitter draws the terrain and enemies while the 6502 prepares projectile commands.

## Play

Load `praxis.xex` on an Atari XL/XE with a VBXE FX core. In the original project tree, `./run.sh --no-build` starts the repository’s Altirra VBXE profile.

- Load normally for the default mix of Salvage and Abyss hulls. Hold the Atari console SELECT key while launching the XEX to swap the two sets on the ground units, larger craft, bosses and walker feet. Fighter waves use both designs in either loadout.
- On the title screen and during flight, the number keys switch ships immediately: 1 Kestrel, 2 Luna Ray, 3 Interceptor, 4 Sunhammer, 5 Needlefin, 6 Blue Wasp, 7 Lamplighter. A new game restores the starting ship selected in the editor.
- Play Game starts gameplay with the active ship. Select a Ship opens the crew carousel. Browse with Left/Right or keys 1–7 to see each pilot portrait, biography, and assigned ship icon. Press Fire to confirm and return to the title. Move with the stick and hold Fire for the three-way spread shot.
- Credits opens an author and inspiration popup. Press Fire again to close it.
- Hold Shift or button 2 on a Joy2B+ joystick in port 1 to move precisely and charge the secondary weapon. The blue ground reticle moves farther ahead as you hold the button, up to 80 pixels. Release at any time to send a bomb there. It can strike an airborne target on the way and damage enemies and destructible terrain in the blast. You can hold primary fire throughout.
- The upper-left panel shows the five-digit score and one illuminated ship icon per remaining life. Consecutive kills increase the score multiplier. The ground reticle shows bomb charge.
- Each new game gives you three continues. After the last ship, move up or down to choose Continue or Game Over and press Fire 1 within ten seconds. Continue spends one credit and replays the most recently entered wave with three ships and a fresh score.
- Defeat the final walker to clear the stage. Release and press fire to restart after victory or loss.

## Council briefing and crew

The standalone `infected-saturn-intro.xex` opens directly on the illustrated briefing. Press Fire for the next page. Press Fire on the final page to replay. From the project tree, `./run.sh --intro --no-build` opens the intro in Altirra.

The council meets in 2230. Its archive identifies the real February 6, 2018 Falcon Heavy test flight before the fictional party wager and the Roadster's arrival at Saturn in 2026. NASA's account of the real flight is at https://www.nasa.gov/history/5-years-ago-first-flight-of-the-falcon-heavy-rocket/.

Before pilot selection, Dr. Elias Ward, Cassian Rook and Dr. Lyra Sen present their proposals. A final panel shows the general reflecting on them. The seven Orpheus pilots have individual pixel-art portraits depicting their professions. The council general's visual reference is the general in the local Kult storyboard, scene 02, adapted with a cybernetic eye.

## Build and extraction

Run `./build.sh` here with Bash, Python 3, Pillow and MADS. Set `MADS` to the assembler executable if needed. The build reads `../../new/praxis_fighter_x-2.p8.png` using `../../scrip/pico_convert.py`. It never scans or rewrites the full collection.

The `pico/` directory holds the UTF-8 text cartridge and Lua, the raw cartridge memory, the expanded runtime memory, the uncompressed object and encounter tables, map and sprite PNGs, and the original flags, music and sound data. The Lua retains the author's minified variable names. `stage_map.png` shows the assembled scrolling terrain. `tools/make_data.py` compiles the graphics and encounters for the Atari build.

## Waves and difficulty

`tools/waves.py` retunes the cartridge's encounter list. It spreads repeated two-column streams into chevrons, sweeps, a pincer and a snake, separates the two spiral skimmers, and adds 25 spawns to the long empty stretches. Edit its tables and rebuild to change them.

The hidden difficulty value shortens the pauses between enemy volleys. Small fighters raise it by two per kill and everything else by five. It drifts down while no kill chain is running. A floor and a ceiling rise along the stage, from 10 and 58 at launch to 33 and 81 at the walker.

## Bosses

A two-tone alarm and a flashing WARNING sign announce the midboss and the walker for the last 60 rows of scroll. An energy bar at the upper right follows either boss or a barrage heavy. The hull burns once a third of its energy is left. The code is in `boss-show.asm`.

## Adaptation and verification

The build uses 20 actor slots, 64 hostile projectile slots and 12 primary shots. The build-time compiler in `tools/behaviour.py` reads the enemy definitions and encounter scripts extracted from the cartridge. It translates waits, branches, loops, mount aiming, alternating barrels and fan angles into 6502 routines. The stage includes the original encounter offsets, paired pods, multi-part enemies and the walker's two feet and four weapon mounts. A heavy ship opens with a rotating four-arm spiral. Each heavy sweeps horizontally across the top. After five regular waves, the next heavy waits for the airspace to clear. If a ship lingers, the stage resumes and the heavy tries again at the next wave checkpoint. Ground batteries A and B occasionally replace a shell with a slow three-shot aimed fan. Every hostile round carries a velocity accurate to 1/256 pixel, and guns take their bearing from a six-bit division, so aimed shots pass within about two pixels of the point they were aimed at. Curved rounds rotate that velocity a little every four updates. Heavy patterns cycle through a blooming flower, an aimed fan, wavy rings, a delayed accelerating burst, and a curving vortex before returning to the spiral. Destroy the heavy or survive until it flies off to resume the cartridge wave. Multipart bosses share one checkpoint across their sections.

The organic terrain follows the cartridge map. Segmented worms span the former pipe runs, gill-like folds cover machinery, and rows of slit-pupil alien eyes occupy the old barrels. The banks retain their shoreline contours, and the water uses a four-color animated ripple. The build bakes these materials and their damaged poses into the existing terrain banks. The player starts in the twin-boom Interceptor (ship 3). The wave editor previews all seven ships with their banking, exhaust and hit frames. Each fighter script has its own hull with an animated engine: orange darts loop around the ship (script 1), violet mantas dive in formation (2), green gunships stop to aim (4), yellow crescents tow tethered pods (8) and red lances cut in from the right (13). The walker's arms and the midboss claws wear matching salvage armor. Ground batteries, missile pods, paired wings, heavy ships, bosses and walker feet use their fitted Salvage or Abyss hulls. Continue rewinds the spawn cursor and terrain to the start of the current wave. A walker retry includes both feet and the body. All use the fighter's original collision footprint and encounter program.

The fighter exhaust uses the cartridge’s two-frame plume for each vertical stick direction. The bomb uses three flight poses and a seven-frame ground blast with a bright core, flame and an expanding shockwave. Sound runs from the deferred vertical blank at a steady 50 or 60 ticks a second, so slow pictures do not stretch it. Each POKEY channel has its own job: the gun and the loss dive; the bomb and the boss alarm; hits, heavy volleys and menus; explosions. The gun is a short laser crack that ends before the next volley. `GUN=2 ./build.sh` builds it as a double pulse and `GUN=3 ./build.sh` as a dry cannon. Fighters pop, larger hulls boom, and both bosses go down in a long chain of blasts. The bomb has a three-note ready signal, a falling whistle and a deep concussion. The title, the crew carousel and the continue prompt have their own notes. The segment tables are in `arcade-sound.asm` and the driver is in `voices.asm`.

On fighter loss the playfield pauses for the cartridge's 30-flip hit sequence. The hull flashes twice and a white cross contracts toward the impact. A radius-18 explosion throws sparks and overlapping clouds from the fighter's position. The VBXE build caches a repeatable particle arrangement and plays a falling dive through the hit flash, followed by an explosion at breakup. A reserve ship returns at the bottom of the playfield, or the continue prompt appears after the final explosion if credits remain.

The ground reticle uses the cartridge's charge and range curves. The bomb follows a 20-update flight curve. Its two damage regions use radii of 10 and 22 pixels against actor bounds. Destroyed ground groups have individual stage records so bombing one occurrence of a reused map strip leaves the others intact.

Steering and shot velocity use native fixed-point arithmetic, quantized angles and an Atari-side random sequence. These affect individual trajectories and random boss choices. The native score, difficulty scaling, primary gun and reduced visual effects also differ from PICO-8. The implementation covers the base bomb. The cartridge's pickup that adds side bombs is outside this build.

With NumPy and py65 installed, run `python3 tools/verify.py` here. Add `50` or `60` to check one TV rate, which lets both run side by side. The checks boot the executable with both VBXE register pages, exercise held inputs and releases under PAL and NTSC timing, test both blast radii and terrain damage, and run all 19 enemy type and encounter-script combinations. They compare the opening flight to a numerical reference and check the update numbers for the opening shot, turret burst, paired missiles and rotating fan. The final encounter is seeded to test the assembled walker and the transition after loss of all four mounts.
