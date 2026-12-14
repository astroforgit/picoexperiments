# Prince and the Nymph for stock Atari XL/XE

Game by astrofor. Load **prince-stock.xex** with 64 KiB RAM,
the standard XL/XE OS and BASIC disabled. The executable contains its art
and game data. No VBXE, extended memory or story disk is needed.

## Playing

- Move up or down on the title menu and press Fire to choose. Left or
  right changes the difficulty directly. Fire on Level cycles through
  Easy, Medium and Hard. Fire or Escape closes How to Play and Enemy Info.
  Sound toggles the effects. Choose Start Game to enter the city.
- Use joystick port 1 or WASD. Fire, Space or Return selects an action.
  Select or Escape backs out. Release between steps.
- In town, go up to the gate for the world map, down to inspect your army,
  or right to the dock. The five boxes show your troops. A plus marks an
  empty slot and a padlock marks a locked slot. Move left or right along
  the row to inspect health, attack and range.
  The Barracks tavern tells one rumor per visit.
- The dock holds one temporary checkpoint. Choose left (A) to save or
  right (D) to load. Fire returns to town. Reset or power off loses the save.
- Start in the Dark Forest. Fight to unlock the next region or try a duel
  for gold. Return to town to recruit and upgrade between encounters.
- In battle, the cursor outlines a hex. The active unit has a solid light bar.
  White hexes show legal moves. Point at an enemy to see its potential
  moves in gold. Split white and gold outlines mean both sides can reach
  the same hex. A solid gold background marks an enemy you can attack.
  The cursor has a white frame and a crosshair on empty cells.
  The header identifies the active unit. Inspecting another ally hides
  the old range until you press Fire to select or move the cursor away.
  The move prompt shows the cost and remaining movement points.
  Fire selects a soldier, moves or attacks. Double Fire on the active soldier
  skips its turn. Select opens Skip, Retreat and Back. Retreat costs gold.
- Win the final battle in the Necromancer Ruins to rescue the nymph.

## Preview scope

The build reuses the native campaign, unit prices, AI, abilities, POKEY cues
and difficulty tables. All regions use the same tactical grid. Graphics use
four colors. Each of the 15 allies and 15 enemies has four movement
poses and two attack poses. The eight-frame attack sequence includes
a windup, lunge or projectile, contact and recovery. Damage triggers
recoil and sparks. A charging ogre holds its raised club. The warlock
reveals a summoned skeleton, the nymph casts a heart and an injured
vampire draws light from its target. The introduction and ending are short text scenes. The Chapel explains its bonuses in place of
the picture gallery. Mouse input and persistent disk saves are absent.

## Development

From this directory run `python3 build.py` with MADS, ImageMagick
(`convert`) and Pillow installed. The builder extracts shared routines by named boundaries from
../city and reads its checked-in generated tables. The world map comes from `art/scenes.png`. The two ImageGen sheets
`art/town-valley.png` and `art/town-buildings.png` supply the city scenery
and all three building tiers. `town.py` converts them to four inks, adds
roads and restores small features at native resolution. `details.py`
defines the obstacles and base silhouettes. The ImageGen sheet
`art/pose-study.png` is a visual reference for the native sprite work
in `poses.py`. Each 16 by 10 pose occupies 40 bytes including the
team stripe. The world, courtyard, buildings and fighters use two-bit
ANTIC D graphics. Inverse video
marks the current choice. The four regions use different grid colors.
Run `python3 test.py` with py65 installed. An optional path to a 1024-byte
Atari character ROM as the first argument enables diagnostic PNG output.

Load the complete XEX with INITAD support. Before the main segment loads,
`pose-loader.inc` installs one 256-byte page per fighter in RAM under
the OS ROM at $D800-$DFFF and $E400-$F9FF. The intervening $E000-$E3FF
mirrors the OS character generator for ANTIC during transfers. `pose.inc`
fetches each requested pose and restores PORTB before returning.

Main code and data occupy $2000 through $A1FF at most. Each display has a
2560-byte bitmap and two text rows above it. Below the bitmap are six
text rows or two text rows plus a 640-byte army strip. The buffers occupy $A200-$AF1F and $B000-$BD1F.
The checkpoint uses $AF20-$AF3E. The display lists start at $AF40 and
$AFA0. The title uses both buffers until play begins. Its lettering and
landscape are drawn in `title.py`. The top 48 scanlines use ANTIC E.
The remaining 144 scanlines use ANTIC D. The menu draws its own 3 by 5
pixel type directly into the bitmap. The game reuses that memory for
the normal display buffers after Start Game. BASIC must
be off before loading the XEX so the top 8 KiB are writable.

Tested in Atari800 XL emulation and with a py65 harness. The tests exercise
one battle through victory, retreat, recruitment, movement, a duel,
range outlines, all 180 pose transfers, melee and ranged sequences,
idle animation and a RAM checkpoint. The enemy animation fixtures save
four movement and eight attack frames per enemy to `build/enemy-frames.bin`
as 160 by 64 packed two-bit bitmaps. Later regions and the ending are checked with fixtures.
A physical-machine run and full campaign playthrough are still outstanding.
