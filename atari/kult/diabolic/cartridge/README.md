# Into the Dark • 1MB Arcade

Load Into-the-Dark-1MB.car as a cartridge in Altirra on a PAL 800XL with
64 KB RAM. The .rom file is the same payload without the 16-byte CART header.
Select MegaCart 1 MB (type 32) if your loader needs a mapper. A physical
cartridge must support this mapper.

The default opening is the animated fighter and Kraken sequence. Fire or Esc
skips to the title. Hold the Atari SELECT key during boot for the illustrated
Bimbaj story instead. There, Fire advances and Right or Esc skips the story.
The cinematic is silent. The game has its usual sound effects.

Joystick 1 steers. Hold Fire to shoot, tap to cycle weapons. Space activates
the shield, Shift drops a bomb and Z slows time. The cartridge starts on
Normal. Easy disables ordinary enemy fire. Hard shortens the regular firing
interval from 17 to 12 movement updates. Mixed encounters retain their own
cadence. Ordinary projectiles advance four horizontal units per update.
Bosses, meteor waves, mixed encounters and laser routes keep their controllers.

## Attacks

* Orbit rotates eight enemies around an ellipse. An aimed shot fans out by
  two vertical units per tick on either side if the missile pool has room.
* Gate closes two staggered squads toward the middle and opens them again.
  Its shots bounce off the upper and lower boundaries.
* Snake trails eight enemies along a sine curve. A shot flies straight for
  its opening phase, then locks on once at the sixth update if still at least
  32 units away. Change lanes after the bend.
* Aim keeps the wave's original motion and single aimed shot.

The original 52-unit minimum firing distance still applies. Shots use four
hardware missile slots and respect the existing time, damage and shield logic.

## Edit and build

Open Wave-Editor.html locally. The stock cartridge is embedded. Click ordinary
waves to cycle patterns and download a custom .car. Grey cells use the existing
special encounters. Edits live only in the open page until downloaded.
The editor changes the 96-byte formation table and CART checksum.

For source changes, edit formations.json, one 48-character string per sector.
A, O, G, S select Aim, Orbit, Gate and Snake. Hyphens mark special encounters.
From this directory, with MADS, Python 3, py65 and Pillow installed, run

    MADS="$HOME/.local/bin/mads" python3 -B make_cart.py
    MADS="$HOME/.local/bin/mads" python3 -B test_cart.py -v
    node test_editor.cjs

The last test uses Playwright and Chromium. PLAYWRIGHT_MODULE and CHROMIUM_PATH
can point to local installations. The build regenerates the standalone editor.
The cinematic XEX and story XEX must end with the same game-only XEX. Rebuild
both after editing the native game. The cartridge builder checks patch sites.

## Layout

Each 16 KiB bank ends with the same 256-byte boot routine. Writes to $D500
select the bank. Bank 0 installs the selected player. Banks 1–3 hold the
decoded game. Banks 4–7 contain eight story slides. The film occupies banks
8–50 in this build. The remaining 13 banks reserve 208 KiB including tails.
The boot routine disables the cartridge before entering $7FEE so the game
can use both RAM framebuffers. The AI runs entirely from RAM.

The star updater advances both glyph rows together and clips a constant
single-bit glyph. Its original source and mask pages now hold movement,
firing logic and the table at $2CA0. At four patterns per byte the low two
bits represent the earliest wave. Special encounters bypass that table.
The 6502 star test compares positions and pixels for 560 updates.
