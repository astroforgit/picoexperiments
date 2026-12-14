# Prince and the Nymph for stock Atari XL/XE

Game by astrofor. Load **prince-stock.xex** with 64 KiB RAM,
the standard XL/XE OS and BASIC disabled. The executable contains its art
and game data. No VBXE, extended memory or story disk is needed.

## Playing

- Choose Easy, Medium or Hard with left/right and press Fire.
- Use joystick port 1 or WASD. Fire, Space or Return selects an action.
  Select or Escape backs out. Release between steps.
- In town, go up to the gate for the world map, down to inspect your army,
  or right to the dock. The Barracks tavern tells one rumor per visit.
- The dock holds one temporary checkpoint. Choose left (A) to save or
  right (D) to load. Fire returns to town. Reset or power off loses the save.
- Start in the Dark Forest. Fight to unlock the next region or try a duel
  for gold. Return to town to recruit and upgrade between encounters.
- In battle, the cursor outlines a hex. The active unit has a solid light bar.
  White dots mark legal destinations. Gold and white corners mark targets.
  Fire selects a soldier, moves or attacks. Double Fire on the active soldier
  skips its turn. Select opens Skip, Retreat and Back. Retreat costs gold.
- Win the final battle in the Necromancer Ruins to rescue the nymph.

## Preview scope

The build reuses the native campaign, unit prices, AI, abilities, POKEY cues
and difficulty tables. All regions use the same tactical grid. Graphics use
four colors and simplified movement and impact frames. The introduction and
ending are short text scenes. The Chapel explains its bonuses in place of
the picture gallery. Mouse input and persistent disk saves are absent.

## Development

From this directory run `python3 build.py` with MADS, ImageMagick
(`convert`) and Pillow installed. The builder extracts shared routines by named boundaries from
../city and reads its checked-in generated tables. The three original sheets in `art/`
were generated with ImageGen for the stock edition. The builder packs
the title, world, courtyard, 15 building tiers and 25 fighter designs into
two-bit ANTIC D data. Some allied tiers share a sprite. Inverse video
marks the current choice. The four regions use different grid colors.
Run `python3 test.py` with py65 installed. An optional path to a 1024-byte
Atari character ROM as the first argument enables diagnostic PNG output.

Code and data occupy $2000 through $A3FF at most. Each display uses 2560
bitmap bytes and 320 mode 2 text bytes. Buffers begin at $A400 and $B000.
Both display lists sit at $AF50-$AFEF. The title reuses the first bitmap
until play begins. The checkpoint uses $BB40-$BB5E. BASIC must be off
before loading the XEX so the top 8 KiB are writable.

Tested in Atari800 XL emulation and with a py65 harness. The tests exercise
one battle through victory, retreat, recruitment, movement, a duel and a
RAM checkpoint. Later regions and the ending are checked with fixtures.
A physical-machine run and full campaign playthrough are still outstanding.
