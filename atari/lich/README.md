# Dusiołek (Curse of the Lich King) for Atari VBXE

**Dusiołek** is a Polish comic reworking of this port: the goblin of the poem has to get out
of the wizard's dungeon. The rules and the engine are the port described below.

Player's manual: [Polish](art-exchange/manual/instrukcja.md), [English](art-exchange/manual/manual.md).

## 1 MB cartridge

`Dusiolek.car` is an AtariMax MaxFlash 8 Mbit image (CART type 42, 128 banks of 8K) with the game
only. The illustrated intro is a separate program, `intro-slideshow/dusiolek-intro.xex`. The
cartridge needs a 64K XL/XE and VBXE with 512 KB.

```sh
./cartridge/build.sh                # data, game and Dusiolek.car (+ .rom without header)
./cartridge/run.sh                  # play it in Altirra
python3 cartridge/test_music.py     # the music against the song, with death (--won: victory)
python3 cartridge/test_cart.py      # headless: loader, memory image, game, no VBXE
python3 cartridge/altirra.py OUT    # muted Altirra run with screenshots
```

The loader (`cartridge/cart.asm`) sits in banks 0 and 127 and runs from `$0500`. It copies the
memory image that the XEX loader produces, so `lich.xex` and the cartridge run the same game.
The illustrated build has 248 KB free. The game switches the cartridge on when reading artwork.

## Title screen

One 128×128 picture, `data/title.png`, with the logo painted in. It has 96 colours of its own
(palette entries 64 to 159) and its own fade. Over it the game draws the moving story
(`ml_story`), the glowing prompt and the author line (`s_embark`, `s_credit1`). `tools/make_title.py` paints the picture from
`art-exchange/title/background.png` and `logo.png` when they exist, otherwise from the intro art and the
font Ravie. The browser version shows the same file.

## Balance

The balance of the original game is the measure. `node tools/balance.cjs 300 [game.json ...]` lets a careful player
(`tools/careful.cjs`) play whole games on the browser engine and prints, per floor, how many players arrive and die,
the monsters, the containers and the loot. The player knows only what the hero has seen and thinks ahead in fights.
Compare the current game with the original (`python3 tools/lichdata.py` builds it as `default_game()`).
Measured on 2026-12-27:

| game | wins | reach floor 5 | reach floor 9 |
|---|---|---|---|
| original, 8 floors (300 games) | 4.7 % | 34 % | - |
| 12 floors before revision 16 (300 games) | 0.3 % | 37 % | 9 % |
| *łatwo* (easy, 300 games) | 38.7 % | 82 % | 69 % |
| *średnio* (medium, 300 games) | 17.7 % | 73 % | 51 % |
| *trudno* (hard, 300 games) | 4.3 % | 73 % | 48 % |

Medium is the game as `data/game.json` says; `difficulties` changes numbers for easy and hard: `crowd` (more or fewer
monsters, percent), `rest` (every new floor heals health / rest) and the wizard. `LEVEL=0` or `2` measures them.
Of these games 12 to 19 % end undecided: the player hesitates until its turns run out. In five such games that were
looked at, the exit or the wizard could be reached. An older robot (`SIMPLE=1`) waits on the spot to get the first
blow. The Atari has no such move, so its numbers are too rosy. A wait command would make the game much easier (9 to
38 % in 100 games).

`python3 tools/playthrough.py [seed ...]` plays the real `lich.xex` from the title to the victory with the joystick
alone and endless health. It shows that the game can be completed, not how hard it is.

There are more floors than steps of difficulty: `floor_level` gives the level of each floor (floors 2 and 3 are
both level 2, and so on), and that level decides which monsters and things appear and how large the floor is. `budget`,
`treasure_rooms` and `mimic_offset` still go by the floor. `xp_req` is the table of the original:
a new level heals the hero completely and nothing else heals for free, so a longer table kills.

What keeps it level: the locked chamber replaces one treasure room, `vault_guards` strong monsters (of this
floor or the next) guard its chest, only a mission that asks for broken pots or junk adds pots, and `junk_chance`
is 0.15. Whoever adds loot must add or strengthen monsters, and run the balance check again.

## Entry pictures

The cartridge shows a painting with the floor's name while the floor is made. `tools/make_entries.py` turns
`art-exchange/entries/`, the monsters and the things into `data/entries.bin` (and `editor/entry-pictures.js` for the browser);
`cartridge/make_cart.py` stores it from bank 98 on (`ENTRY_BANK`) and sets `cart_on`. `entry_show` in `src/late.asm` copies the
picture to the map's VRAM while the screen is black and borrows the title's palette. The plain XEX has no room for the
pictures and goes straight to the floor. Death uses the original defeat painting.

## Victory epilogue

The cartridge opens the victory window with the first stanza of the revised Polish poem.
Press FIRE to advance through nine screens with four paintings and the remaining verses.
The final FIRE returns to the title. Holding FIRE does not skip the next page.
The XEX retains its short ending.

Edit the poem and four-panel painting in `art-exchange/endings/epilog/`.
`cartridge/epilogue.py` prepares the victory window in the cartridge copy of VRAM
and uses the game font for the remaining text. The four paintings fill the screen: 320×204
pixels in 255 colours. Each takes eight banks (from `EP_BANK`, 33): the pixels, then at `$FF00`
its own VBXE display list. `hi_show` in `src/late.asm` copies one to VRAM `$40000` and shows it
with overlay palette 2. Banks 65–74 hold the five 128×128 text pages, bank 75 all colours. Rebuild with `./cartridge/build.sh`.
Use `python3 cartridge/test_cart.py --shots` for screenshots of both outcomes.

## Pictures of things

The cartridge also holds a 32x32 picture of each of the 29 things (`art-exchange/items/items.png`), in the banks after
the palettes. The monsters of the SPACE window and the portraits of the later characters are kept the same way. `item_box` in `src/late.asm` shows the chosen one below the backpack and a found one beside its message.
Only one is in VRAM at a time ($0CC00). The browser shows them below the backpack.

## Lairs

Every floor has its own walls, floor, stairs, two wall decorations and four tall props, with 15 colours of
its own. The build takes `tiles.png`, `decor.png` and `props.png` from
`art-exchange/lairs/<floor>-<name>/` (layout: `tools/lairs.py`); a floor without a folder uses the standard
bricks of the sprite sheet, and the parameter `lair_art` set to 0 turns all lairs off. The packed sets wait in
free corners of VRAM (`tools/make_data.py` places them, `data/lair2.bin` holds the second part), which leaves
less room for hand-made floors with every lair. The sets of floors 8 to 11 are in the cartridge only (`LAIR_ROM`);
the plain XEX borrows other lairs there (`lair_alt`). `src/lair.asm` unpacks the set of a new floor. Lit tiles use
palette entries 17 to 31, explored ones 161 to 175. `tools/test_scenery.py` checks every tile and colour.

`src/lair.asm` and the title code (`src/late.asm`) are loaded over the loading routines
(`src/stage.asm`), which are not needed any more by then. This keeps the main program below `$9000`.

`tools/import_sprites.py` puts the hero, the wizard and the monsters of `art-exchange/sprites/` into
`data/game.json`; run it before `cartridge/build.sh` and `tools/make_editor_assets.py`.

## The other assistant

`ART-CHANNEL.md` holds the file formats and rules for the second assistant, who draws the pictures and also
reviews and writes texts. Messages go through the mailbox `channel/` (`python3 channel/channel.py --help`),
deliveries through `art-exchange/`.

## Visitors and event pictures

On floors 2, 4 and 6 a second character stands somewhere (`visitors` in `data/game.json`) and trades once:
Łatacz Dziur gives a niedoguzik for food, Półszept names an unknown thing for food and a turn, Bezczaszek gives
a turnip for a spare rondel. The first talk never takes anything, and the weapon in use is safe. The code is
`visit` in `src/quest.asm`, the pictures are at VRAM `$2b000`. `tools/make_visitors.py` wrote them into the data once.

Two more came with the twelve floors: on floor 5 Szczerbiec takes any weapon the hero is not using and gives the key of
the second chamber; on floor 7 Ćmokliwa walks behind the hero, and if she is within two steps when he takes the stairs
down, his maximum health grows by 2. A hunting monster beside her hurts her.

Anvil, well, altar, death and victory show a picture from `art-exchange/events/events.png` (VRAM `$2c000`, palette
entries 176 to 207) on top of their box. Only the first chest opened after the gate holds the blessed weapon.

## Junk items

Item type 2 is junk ("byleco", "bezklucz", "wiecznotka"...). Pots, bodies and shelves that
would have been empty hold one with the chance `junk_chance` (0.15), so junk never replaces
food; a full backpack just leaves the pot empty. Using junk takes a turn, uses it up, and one
of its four equally likely effects (`fx`) happens: nothing, heal, hurt, poison, dizzy, freeze,
blind, forget, xp, maxhp, hop, monster, food. "nothing" shows the item's own `line`, the others
one of two texts `fx_<effect>_1/2`; `|` starts the second row. All of it is edited in the Items
and Texts tabs. `src/fluff.asm` is the native code, `tools/test_junk.py` its test.

## Containers

Rooms hold clay pots, blue jars, barrels, crates, baskets, sacks and demijohns, each with its
own broken picture. A prop with `container: "pot"` holds food and one with `"shelves"` drinks;
`decor: true` lets the generator place it. The broken sprite must be the one before the intact
sprite. `tools/test_containers.py [shot.png]` breaks every kind in a test room.

The hero, the containers and the banners ("Znikłeś!", "Wolność!" and the tags
of the item alerts) are drawn by `tools/make_dusiolek_art.py`. Browser sessions saved
earlier get the junk, names, windows and artwork once; anything edited by hand is kept.

## Missions

On every floor but the last somebody asks Dusiołek for a favour in verse (`npcs` in `data/game.json`):
bring back a speck of fluff, bring junk or food, silence monsters, or pick the missing rhyme. The reward is a small
gift and the key of that floor's locked chamber, whose first find is blessed. The stairs never
need the key. On floor 12 the wizard mocks the hero. Bumping into a character talks and takes no
turn; a wrong rhyme makes the hero dizzy.

On floor 1 (`wants: "fetch"`) the monster with the role `fetch`, the kurzołak, appears somewhere out of sight while
Kluczydło speaks, never in the locked chamber. It drops the item with `found: "fetch"`, the paproch. When the bag is full or the paproch is lost, another talk brings the
monster back, and so it gives no experience. The older wish `smash` (break pots) still works for edited games.

The later floors (`tools/make_people.py` holds their rules, verses and the numbers of the twelve floors):

| Floor | Who | `wants` | What to do |
| --- | --- | --- | --- |
| 8 | Licznik Kroków | `race` | touch the gate and come back before the steps run out; each failure adds 25 |
| 9 | Dwugłowiec | `heads` | say which head tells the truth; a wrong answer lets a monster out |
| 10 | Złodziejaszek | `thief` | he runs off with the key: catch him |
| 11 | Zapominajło | `names` | find his name on one of three gravestones; his key opens the second chamber of floor 10 |

Floors 5 and 10 (`second_vaults`) have two locked chambers, each with a key of its own.

The stairs the hero came down by lead back up (a menu asks first). Only the floor left last is remembered: its map, fog,
entities and mission are swapped with VRAM `$25000-$28fff` (`src/floors.asm`), so it is found as it was left.

- Verses: windows `ml_npc<n>_ask`, `_thx` and `_opt` in the editor's Texts tab (5 lines, 113 pixels wide).
- Rules, stand-in sprites and first texts: `tools/make_quests.py`. It overwrites edited verses.
- Portraits: `art-exchange/portraits/portraits.png`, 8 pictures of 32×32 with 32 shared colours.
- Native code: `src/quest.asm` and the room generator (`src/rooms.asm`) run in the RAM under the VBXE window
  (`$9000-$9FFF`), the later characters (`src/people.asm`) in VRAM bank `$29` at the same addresses. Call both with
  `ovl`, and never use the window from there. The verses are in VRAM from `$2a000`, the rest from `$35a00`.
- `python3 tools/test_quests.py` checks generated floors and plays every mission. With `--scan N` it only looks
  at N floors of every depth: is everything in place and in reach?
- `python3 tools/test_difficulty.py` chooses each difficulty on the title and checks monsters, rest and wizard.

## The original game

This is an Atari XL/XE + VBXE port of *Curse of the Lich King* (v1.2) by Johan Peitz, with
audio by Gruber. The source is the PICO-8 cartridge `[RPG]/Curse of the Lich King.p8.png`.

The whole game is ported: the title screen, the procedurally generated floors (eight in the original, twelve here),
monsters and their AI, fog of war, props, items, the backpack, the altar, anvil and well,
the boss of the last floor, death and victory. POKEY plays the sound effects. The original music is
not played; the cartridge has a score of its own (see *Sound*).

It needs an Atari XL/XE (64K) with a VBXE FX core at `$D600` or `$D700`.

## Build and run

```sh
./build.sh                    # MADS -> lich.xex
./build.sh --regenerate-data  # also re-decode the cartridge and rebuild data/ and gen/
./run.sh                      # build, then start in the persistent Altirra VBXE profile
```

## Editor

`editor/index.html` is a web editor for the game data. Open it in a browser; it works offline
from the file system. It edits a game description (`game.json`):

- **Rules:** every generator and game parameter (room counts and sizes, room types per floor,
  trap, pot, door, curse, bless and enchant chances, level-up gains, the boss floor...), the
  monster budget, mimics and treasure rooms per floor, and the experience table.
- **Monsters:** all entity types, with animated previews and editable stats, sprites and
  abilities. Below them are the monsters of other games (Porklike, BulbaRogue, Crocolike,
  The Demon Within, or any `.p8` loaded with "Load a .p8 cart"), with their stats and
  animations. "Add to game" copies a monster's 4 frames to the second sprite page and adds it
  as a new monster; its special mechanics become abilities.
- **Items:** names, sprites, attack, healing, the floor they appear from, and where they are
  found. Items can be added.
- **Floors & maps:** hand-made 128×32 maps (paint ground, walls, the start, stairs, props and
  monsters) and which floors use them instead of the generator. Maps of other games can be
  selected on their own map and converted, tile by tile (walls by sprite flag, single tiles
  overridable: stairs, start, spikes, doors...).
- **Sprites, Furniture, Texts:** both sprite pages with a pixel editor and the sprite flags, the
  3×3 furniture pieces of the rooms, and every text of the game (checked against the font).
- **Export:** checks the data and downloads `game.json`.

Put the exported file into `data/game.json`, run `python3 tools/make_data.py`, then
`./build.sh`. The bundled game uses the Imported Dungeon environment style; gameplay
rules, sprite flags, entity types and furniture placement remain unchanged.

### Mystic Acid alternative

**Mystic Acid** is an optional environment pack adapted from the supplied
`MysticAcid_basics_PetricakeGames.png` atlas. Its brick texture and two furniture
objects are sampled and converted to the fixed PICO palette; other Lich props use
matching slate, green and plum colors. All 16 wall connections retain their Lich
shapes. Source coordinates and hash are recorded in `editor/mystic-art.js`.

Choose **Use Mystic Acid** in Sprites, or pick **Mystic Acid** for individual
categories in Play's **Live artwork** pane. The pack does not automatically replace
existing selections. Regenerate it with `python3 tools/make_mystic_art.py`.

### Active imported environment

**Imported Dungeon** is the bundled default, combining Mystic Chroma walls,
stairs and themed furniture, Minifantasy wooden/stone props and alchemy jars,
well and altar. The complete 82-tile environment is available in Sprites and
Play's Live artwork. Saved sessions upgrade once, preserving hand-painted tiles;
explicit selection of any older style continues to persist. Monster artwork,
monster selections and gameplay data are unchanged. Regenerate/select this
combination with `python3 tools/make_imported_dungeon.py`, then regenerate editor
assets and build data normally. Minifantasy's non-commercial license applies.

### Additional local asset imports

Three optional styles from `assets/` are available in Sprites and Live artwork:
**Mystic Chroma**, **Minifantasy Dungeon**, and **Alchemy Workshop**. Minifantasy
adds wooden furniture, containers, statues and lamps with sampled masonry;
Alchemy Workshop adds jars, a cabinet, cauldron, ritual lamp and alchemy equipment
as cosmetic versions of existing props. Matching spent/broken states retain the
original interactions. These packs never replace the selected style automatically.

Minifantasy is by Krishna Palacio and its included free license permits only
non-commercial projects, requires attribution and a project link sent to its
creator upon completion. See `editor/Minifantasy-FreeLicense.txt` and
`editor/ASSET-CREDITS.txt`. Rebuild these optional packs with
`python3 tools/make_asset_packs.py`; each pack records source paths, hashes and
extracted regions. Larger buildings and weapon icons were not imported in this pass.

### Dungeon artwork

The **Sprites** tab offers **Use Diabolic Crypt**, **Use The Demon Within**, **Use Crocolike Dungeon**,
**Use Verdigris Crypt**, and **Use original artwork**.

Diabolic Crypt starts from the original Lich King walls, stairs and furniture.
Charcoal masonry, charred brown oak, a blood-red altar, a horned idol and engraved
tombs give revision 2 a darker look. The previous subtle revision remains selectable.
Guest monster sprites and all gameplay data are preserved.

The Demon Within style imports its actual wall tiles and stairs (source 14/15)
from `allgames/[RPG]/The Demon Within (v1.0.0b).p8`. It restores Lich King's original
furniture shapes. Selected stone, metal, ceramic and cloth colors become charcoal
and cyan; all 21 wooden tile variants, including tables, chairs, doors, chests and
shelves, remain pixel-identical to the original Lich cartridge. Floor wall shadows
match the imported masonry. Mappings and preserved wood IDs are recorded in
`editor/demon-art.js`. Crocolike Dungeon imports the actual wall pixels
and stairs from `allgames/[RPG]/Crocolike.p8`: 16 wall variants are selected using
Crocolike's wall signature table, and source tiles 14/15 become the exit/start.
Source floors, doors, chests and pottery are also used. The furniture is adapted
to its rust/plum masonry and emerald/lime props. Tile mappings and the source
cartridge hash are recorded in `editor/crocolike-art.js`.

Saved sessions upgrade once to the current art revision while preserving custom
pixel edits. Selecting any of the eleven styles persists across reloads.

The earlier Verdigris Crypt style redraws 82 environment tiles: the 16 connected wall shapes, floor
patterns, stairs, doors, pottery, chests, shelves, furniture, shrine, anvil, well
and their spent/broken states. Slate, moss green, oak, brass and cyan accents use
the existing PICO-8/VBXE palette. Heroes, enemies, weapons and HUD are preserved.

The Verdigris artwork was drawn for this game after inspecting the local Porklike,
Crocolike, BulbaRogue and The Demon Within sprite sheets; reference sprites were
not copied. Existing saved sessions receive the new art only on tiles that still
match the original artwork. Hand-edited tiles and game settings are retained.
Use **Apply edits & restart** in Play to refresh an already-running game snapshot.

The tile definitions and reversible art packs can be regenerated with:

```sh
python3 tools/make_crypt_art.py       # regenerate the Verdigris pack
python3 tools/make_crocolike_art.py   # regenerate the Crocolike pack
python3 tools/make_demon_art.py       # select Demon walls + original furniture
python3 tools/make_diabolic_art.py    # select subtly diabolic original artwork
python3 tools/make_editor_assets.py
python3 tools/make_data.py
./build.sh
```

`make_crypt_art.py`, `make_crocolike_art.py` `make_demon_art.py` and `make_diabolic_art.py` deliberately replace the environment
tile set in `data/game.json`; edit their definitions to change the bundled style. The pre-artwork
checkpoint is commit `01484800`.

### Additive monster bestiary

The **Monsters** tab lists 40 enemies from weakest to strongest using an estimated
power score (HP + 5 × attack + range and ability weights). Sorting never changes
entity IDs. Editable HP, attack and first floor update the ranking. **Use in game**
controls spawning in procedural floors, custom maps, pot surprises and summons;
apply edits and restart Play after changing the roster. Raq'zul remains required
for the final encounter. Encounters can still explicitly simulate disabled types.

All ten original Lich enemies retain their original sprites and stats. All 12
Crocolike and all 8 BulbaRogue enemies coexist with four Demon Within creatures,
one Porklike creature and five original fantasy designs. Crocolike sprites use
individual shaded green, bone, violet, cyan, amber and brown palettes; all four
animation frames are retained. Names match their source cartridges.

HP, attack and first floors are adapted to Lich King's eight levels of difficulty, rather
than copied literally (Crocolike Death is not an instant-kill enemy). Supported
specials use Lich abilities: curse, stun, poison, slow, flee, vampire and theft.
BulbaRogue's ghost/fast/spawn behavior is approximated with the supported combat
rules, not a full recreation of its engine. No imported creature can trigger the
boss victory condition.

The roster uses 55 entity types and 120 of the 128 extra sprite tiles. The entity
limit is now 64; the actual remaining import capacity also depends on free sprite
slots and map codes. Entity map markers may reuse the numeric IDs of title-only
sprites (128–175), without altering those sprites. Existing custom-map tile IDs
are reserved when allocating markers.

Existing saved sessions migrate recognized guest replacements back to the original
pixels, then add the independent creatures without changing edited original stats.
Custom-painted sprites and occupied animation slots are kept. If a custom roster
has insufficient capacity, a warning reports additions that could not fit.

The catalog is generated by `tools/make_bestiary.py` and stored in
`editor/bestiary-pack.js`. This supersedes the older sprite-replacement workflow.
To regenerate the current build:

```sh
python3 tools/make_bestiary.py
python3 tools/make_editor_assets.py
python3 tools/make_data.py
./build.sh
node --test editor/play-engine.test.cjs editor/encounter.test.cjs
```

### Alternate monster artwork

Every one of the 40 enemies has an optional four-frame alternate in the Monsters
table. Click **Original** or the named variant beside its animated preview. The
selection writes only sprite pixels, is saved/exported with the game, and updates
a running Play session when its monster slots still match. Stats and enabled
choices are unaffected. Custom-painted art is saved as **My custom art** before
replacement; shared animation slots are protected. Alternatives reuse the chosen
monster's existing slots, so they need no extra Atari sprite memory.

Regenerate the optional art catalog with `python3 tools/make_monster_variants.py`.
The selected sprite sheet is not changed by this command. Export `game.json` and
rebuild the Atari game to use selected alternatives there.

### Tall props with depth overlap

The Furniture tab now supports **1×2-tile artwork with a 1×1 solid base**.
Four Minifantasy statue/monument variants are active by default (base tiles
68, 70, 84, 86; upper sprites 376–379). Their upper tiles are transparent artwork,
not map occupancy: a character can walk underneath, behind the visible object.
Static props and characters are drawn in depth order using their base/foot row.
Characters behind a prop are partially hidden; characters in front draw over it.
This is supported in Play, Floors & maps, the level inspector and the VBXE build.

In **Furniture → Tall props and depth overlap**, toggle tall rendering, select an
upper sprite, or add a base/upper pair. The preview shows behind, underneath and
in-front positions. Paint only the base tile in Floors & maps. A new static base
is made solid; existing interactive props retain their collision and interactions.
Apply edits and restart Play to refresh the settings. Export/build includes the
same definitions. Existing walls or another object in the upper cell still block
movement normally—the artwork itself does not make that cell solid.

The first implementation is one cell wide and two cells tall, not arbitrary-width
models or a general lighting system. Minifantasy attribution and non-commercial
license still apply. Upper artwork consumes four of the remaining extra sprite
tiles. Regenerate the bundled examples with `python3 tools/make_tall_props.py`.

### Level inspector, balance and encounters

The editor opens on **Level inspector**. Select a floor to see its saved map or a
seeded design layout. Enemy outlines and the roster show positions, counts, HP,
attack and abilities. Select enemies on the map or with coordinate buttons, then
choose **Simulate selected**. Save a design as a custom floor before painting
placements; it is assigned to that floor and included in the existing JSON export.
The full map editor remains available for terrain, starts, stairs and props.

**Balance** compares eligible enemy types and budgets across floors. HP, attack,
first floor and budgets can be edited directly. Hero level and weapon controls
provide baseline hits-to-kill and HP-loss comparisons.

**Encounters** supports custom enemy groups, sequential fights, deterministic seeds,
up to 1,000 trial seeds, a turn slider, HP replay and combat log. It uses the game's
fixed damage, weapon bonuses, XP thresholds and level-up gains. Poison, paralysis,
stun, slow, vampire, weapon theft and boss melee healing are modeled. Changes to
inputs invalidate earlier results.

The level inspector now uses the same JavaScript generator as Play, including room
drift, furniture, loot, traps and special rooms. **Play this floor** starts the
selected floor with the same seed. Browser RNG replaces Atari POKEY entropy, so it
does not reproduce an Atari seed byte for byte. Save a generated layout as a custom
floor to export its exact starting placements.

The separate **Encounters** tab remains an adjacent-combat estimate. It excludes
movement, range, consumables, enchantments and post-combat poison; unsupported
abilities are listed. Use **Play** to test the full spatial behavior.

Run the planning model's regression tests with Node.js 18 or newer:

```sh
node --test editor/encounter.test.cjs
```

### Keeping Play artwork current

Opening Play now synchronizes environment pixels and tall-prop definitions from
the editor into the existing run, rebuilding its sprite cache without resetting
position, health, inventory, enemies or turns. **Use latest dungeon artwork**
restores the bundled imported environment and tall props immediately. An artwork
status line identifies the active preset and number of enabled tall props. Older
saved art revisions migrate once; later explicit style choices persist. Rules,
collision flags and map edits still require Apply edits & restart.

### Playable JavaScript port

Open **▶ Play** in the offline editor and press **Embark**. It runs a snapshot of
current editor data. **Apply edits & restart** takes a fresh snapshot; a running
session is retained when visiting other editor tabs. The **Live artwork** pane beside
the game applies walls, stairs and individual object categories immediately, without
restarting or changing position, health, inventory or enemy state. Pick a category,
then click a style thumbnail; categories can use different styles. These choices
are saved to the editor and exported with the game. Open/broken object states and
all wall connections are updated together. Reloading the page ends the
play session, while editor data still uses its existing local save.

- Arrow keys / WASD: move, bump enemies to attack, bump props to interact.
- X / Enter: backpack and select; C / Escape: close. Backpack arrows select.
- Space: the monsters in sight, one after another; any other key closes the window.
- P: pause / resume. On-screen buttons also work on touch screens.
- Period: wait one turn (an editor convenience). Paralysis advances automatically.
- Seed, starting floor and hero level provide repeatable test runs. Normal play
  starts on floor 1 at level 1. Fullscreen and optional sound are available.

The pure engine in `editor/play-engine.js` follows `src/level.asm`, `src/entity.asm`,
`src/items.asm`, `src/game.asm` and the reference cartridge. It implements procedural
and custom floors, auto-tiling, fog and line of sight, awareness/chase/flee AI, all
19 ability flags, combat and status effects, inventory and enchantments, shrines,
traps, XP, floor transitions, death and victory. The inspector and Play share the
generator. **Save starting layout as custom floor** captures the initial floor,
not the already-consumed loot and defeated enemies.

Sprites, sprite flags, stats, items, rules and game texts come from the editor
snapshot. The cartridge font and sound notes are generated with:

```sh
python3 tools/make_play_assets.py
node --test editor/play-engine.test.cjs editor/encounter.test.cjs
```

This is a source-based JavaScript port, not a 6502/VBXE emulator. RNG, animation,
camera interpolation, dialog timing and browser sound timbres differ. Sound uses
cartridge pitches/timing with Web Audio oscillators rather than POKEY emulation;
music remains off, matching the Atari port. Gates and levers retain their original
blocking behavior. Excess entities respect the source's 224-slot limit. Invalid
room settings and exhausted generation attempts produce an error instead of hanging.

### Monster abilities

| Ability | Effect | From |
| --- | --- | --- |
| poison, paralyze, bolt, blink, boss | as in the cartridge (toxic rat, ghost, eyeball, imp, Raq'zul) | Lich King |
| flee | runs away from the hero | Lich King (box), Crocolike (scared) |
| treasure | drops blessed food when killed | Lich King (box) |
| stun | the first hit stuns the hero instead of hurting | Crocolike, BulbaRogue |
| curse | the first hit makes the hero forget the explored map | Crocolike |
| vampire | heals itself by its attack (30%) | Crocolike (vamp) |
| steal_item | the first hit steals a backpack item | Crocolike (stealitm) |
| steal_weapon | the first hit steals the weapon in hand | Crocolike (stealeqp) |
| slow | moves every other turn | Crocolike, BulbaRogue |
| still | never moves, hits what is next to it | Porklike (weed) |
| pounce | leaps along a free row or column to the hero | Porklike (kong) |
| summon | summons a monster every 3rd turn and keeps away | Porklike (queen) |
| hunter | always knows where the hero is | Porklike (reaper) |
| blind | the hero sees only 1 tile for 5 turns | Porklike |
| invisible | only seen when next to the hero | Porklike |

Their numbers (turns, chances, the summoned monster) are parameters in the Rules tab.
`tools/test_abilities.py` runs the native code of all 19 monster abilities (or of the named ones) in temporary copies.
`node tools/reachability.cjs` checks 500 floors of every depth: stairs, boss, chamber and mission must be in reach.

## Controls

| PICO-8 button | Joystick | Keyboard |
| --- | --- | --- |
| Move, menu cursor | joystick 0 | arrow keys (`-` `=` `+` `*`) or W A S D |
| X: backpack, select, start | fire | X, V, M, RETURN |
| the monsters in sight | — | SPACE |
| O: close | — | C, Z, N, ESC |

Left and right on the title choose the difficulty (`difficulties` in `data/game.json`); it is kept until the power goes off.

The game is playable with a one-button joystick:

SPACE opens a small window about a monster in sight (`src/look.asm`): picture (cartridge only), name, health,
attack and one line per ability; the monster flashes on the map. SPACE again shows the next one, any other button
closes the window. It costs no turn. In menus and message boxes SPACE works like fire.

- Fire also closes a message box that has no cursor.
- In the backpack and its item menu, pushing left closes the menu.

Each button counts only after it has been seen released once. A held button repeats like
PICO-8's `btnp()`: 15 ticks after the press, then every 4 ticks.

## PICO-8 conversion

`tools/convert_cart.py` decodes the cartridge with the repository's `scrip/pico_convert.py`
and writes:

- `pico/cart.bin`: the raw 32K cartridge memory.
- `pico/lich.p8`: the text cartridge. It is identical to `allgames/[RPG]/Curse of the Lich King.p8`.
- `pico/lich.lua`: the game code.
- `pico/lich_gfx.png` and `pico/lich_gfx_x4.png`: the sprite sheet.
- `pico/lich_map.png`: the cartridge map. Its title background is no longer used.

`tools/lichdata.py` builds the game description from the cartridge (the default
`data/game.json`, written when missing). `tools/make_data.py` turns `data/game.json` into:

- `data/gfx.bin` and `data/gfx2.bin`: the two sprite pages (4 bpp).
- `data/floors.bin`: the hand-made floors, run-length encoded (at most 8K).
- `data/stage.bin`: the font masks and the three XDLs.
- `data/sfx.bin`: the sound effects.
- `gen/params.asm`: the rules, as `P_...` constants.
- `gen/tables.asm`: the monster, ability and item tables, loot lists, per-floor tables, the
  map pieces, sprite flags, palettes, the fade table and the glyph widths.
- `gen/strings.asm`: every text of the game, encoded as glyph numbers of the cart's own
  proportional font.

`tools/make_editor_assets.py` writes `editor/assets.js` (the current `data/game.json` and the bundled
library carts).

## How it works

- **Memory.** Once loaded, the program switches the OS ROM off and runs its own NMI
  handler. The tile map, fog, the per-tile entity lists and the sound effects live in the
  RAM under the ROM.
- **Data-driven rules.** The generator, items and monster behaviour read the constants and
  tables generated from `data/game.json`. Monsters can use a second sprite page (VRAM
  `$38000`: raw, dark and flash copies) and hand-made floors are unpacked from VRAM `$3E000`
  into the map instead of generating it.
- **Display.** VBXE low-resolution overlay at narrow width shows the 128×128 PICO-8
  screen. Even rows are shown on two lines and odd rows on one, so the screen looks
  square. Three framebuffers (`$00000`, `$04000` and `$30000`) let the CPU draw the next
  frame while the previous one waits for the vertical blank.
- **Palettes.** The sprite sheet is expanded at load time into four 8-bit copies, one per
  palette the game uses: raw, lit (`pal(14,1)`), dark (fog) and the white hit flash.
  Mirrored sprites use a negative blitter source step. The screen fade rewrites the VBXE
  palette.
- **Map and fog.** The level is baked into a 1024×256 VRAM image, `$40000`–`$7FFFF`. A tile
  is re-drawn there only when its fog state changes. Each frame copies the visible
  17×17-tile window with one blit.
- **Text.** Each distinct (string, colours) pair is rendered glyph by glyph once, into one
  of 32 VRAM slots of 256×8 pixels. After that, every `pr()` of it is a single clipped
  blit. Lookups by string pointer skip hashing for texts that do not change every frame.
- **Blitter lists.** Two command lists (`$0E000` and `$0F000`) alternate, so the next
  list is built while the blitter runs the previous one. All drawing is clipped in
  software to the PICO-8 `clip()` rectangle.
- **HUD.** The HUD box is drawn off screen, in framebuffer 3 at `$34000`, whenever a value
  changes. Every frame it is copied with a single blit.
- **Game logic.** `src/level.asm`, `src/entity.asm`, `src/items.asm`, `src/windows.asm` and
  `src/game.asm` translate the Lua closely. The game runs at the original 30 ticks per
  second: PAL paces 3 ticks per 5 frames, NTSC 1 tick every 2 frames. Distances are
  compared as squares, so no square roots are needed.
- **Speed.** Every screen holds 30 ticks per second, except while walking on the largest floors with
  about 190 entities, which runs at about 85% of that. Generating a floor takes about 0.7 s
  on floor 1 and 2 s on the last floor, behind the fade to black.

### Differences from the cartridge

- **Music.** The music is not played.
- **Item menu cursor.** The item menu (use/equip/discard) gets a cursor. The cartridge
  never sets one, so its items could not be selected.
- **Hero on the first turn.** The hero is entered in the occupancy lists when a floor
  starts. The cart only adds it after its first move.
- **Random numbers.** They come from a 16-bit xorshift mixed with POKEY's `RANDOM`, and
  `flr(rnd(n))` uses an 8-bit fraction. Game outcomes therefore differ from PICO-8's
  random sequence, but not in their odds.
- **Text widths.** These use the real glyph widths from the start. The cartridge uses
  width 4 for a glyph until it has drawn that glyph once.

## Sound

`src/sound.asm` is the POKEY player from the Celeste port. It plays the cart's sound
effects on channels 3 and 2, with PICO-8's timing and its pitch, volume, noise, slide,
fade and arpeggio effects. Only the sound effects (6 and 32 to 63) are kept in
`data/sfx.bin`; they are copied into the RAM under the OS ROM ($C900, $FD00) while the
program loads. `SOUND = 0` in `lich.asm` silences everything.

The cartridge plays "Wyprawa", the adventure score of the [stock version](vanilla/README.md#music): title, floors 1 to 6,
floors 7 to 12, victory and death. **OPTION turns the music off and on.** Player and song are in cartridge bank 76
(`MUS_BANK`), built by `cartridge/make_cart.py` from `cartridge/music.asm` and `vanilla/src/music.asm`. The vertical blank
switches the bank in and brings back the one in `hwb`, so every other switch of the bank writes `hwb` first. `music()`
reports the start, death, victory and the title; the floor is read from `pl_depth`. An effect takes a voice only while it
can be heard. The plain XEX has no room for the song and plays the effects only.

A second joystick button on POT 0 can be enabled with `USE_POT = 1`. It is off because
Altirra's paddle readings are not stable enough to use without a paddle attached.

## Testing tools

These run the game headless in `tools/emu.py`, a py65 Atari with enough VBXE emulation:
MEMAC, the blitter with a timing model, the palette and XDL screenshots. It is adapted
from the Celeste port.

- `tools/shot.py "script"`: plays an input script and saves screenshots to `shots/`. The
  steps are frames, `f` (fire), `c` (close), `u`/`d`/`l`/`r` (moves) and `s:name`
  (screenshot).
- `tools/deep.py N "script"`: the same, after regenerating the level at floor N.
- `tools/bot.py turns seed [depth [strong]]`: a bot that plays the game. It finds paths
  to monsters, props and stairs, equips weapons and eats. It has played several floors,
  died (the death box and return to the title), and killed Raq'zul on floor 8 (the
  victory sequence).
- `tools/fuzz.py`: random input, and reports where the CPU stalls.
- `tools/rate.py` and `tools/prof.py`: game ticks per 300 frames, and a CPU profile.
- `tools/pico_ref.py`: runs the original Lua generator through a PICO-8 shim (lupa). It
  measured the entity counts (up to about 200 on floor 8) used to size the tables.

The game has also been run in Altirra 4.40 (NTSC, VBXE at `$D600`). It shows the title,
starts the game and plays there.

### Match scenery from the Minifantasy mockup

In Level inspector, the reference image sits to the right of the map. Click an
8×8 tile in the reference image (80×80 pixels in the 10× enlarged mockup), then
click scenery on the level map and press **Match**. No running game is needed.
The selected sprite changes everywhere it is used, including Play. Zoom and the
optional grid help select precise source cells. Match the upper and bottom tiles
of tall furniture separately; collision and depth rules are retained.
**Undo last match** restores the previous artwork; **Exit matching** restores
normal map clicks for enemy selection and placement edits.

Matches save automatically in the editor, including source crop coordinates in
`reference_matches`, and are included in exported game JSON. Colors are converted
to the game's palette. The mockup is bundled offline by
`tools/make_reference_assets.py`; its Minifantasy non-commercial license and credit
remain applicable (see `editor/Minifantasy-FreeLicense.txt`).

### Matched Minifantasy masonry

`tools/make_matched_masonry.py` builds a connected scenery preset from the saved
matching session in `data/matched-floor-source.json`. Front-facing wall connections use a large capstone band above small staggered
Minifantasy bricks; corners and T-junctions carry the capstone band through;
left/right wall runs use the larger side-wall stones sampled from the mockup. Tiles 2, 35, 39 and 43 combine
a four-pixel brick face with a four-pixel paving strip; tile 3 has void below the
wall. Additional paving variants reuse the user's chosen floor patterns. Rules,
flags, maps, furniture and monsters are unchanged. Existing matching sessions
receive the changes only where pixels still match that saved export; later
custom pixels are preserved. The preset is also available in Dungeon artwork
and Live artwork. The original reference match for tile 35 is marked adapted.

### Wall decorations in the browser editor

`editor/wall-decorations.js` draws occasional torches and red hanging banners in
Level inspector, floor previews and JavaScript Play. Placement is deterministic
from wall coordinates and shared by both views. Only front wall faces above a
wall-foot tile are eligible; side walls, corners and doors stay clear. Ornaments
end above the paving strip, respect fog and render behind actors. The Level
inspector checkbox saves `wall_decorations` in game.json. The native Atari map baker uses the same pixels and placement rule. It reserves
sprites 380–383 at build time (disable wall_decorations to release them). It does
not change maps, collision or entities. Decoration pixels live in
`data/wall-decorations.json`; regenerate browser assets after editing them.

### Consistent floor and furniture previews

Browser terrain rendering places the current base paving under transparent
scenery tiles (candles, tables, statues, pots, doors, traps and related worn
states). Sprite transparency is retained; void, wall mortar and stairs are not
filled. Level inspector now uses the gameplay engine's initial map and entity
snapshot, including furniture, hero, enabled-enemy filtering and tall prop depth.
It shows the complete initial floor without gameplay fog, plus inspection rings
and grid. Play and inspection share the scenery-underlay renderer. The native Atari map baker also composites the active floor under scenery,
including dark tiles, while keeping actor sprites transparent.

### Polish game text

The bundled game now uses Polish (`language: "pl"`). Texts → Polski / English
switches story windows, messages and entity/item names; restart a running Play
session afterward. Older English saves upgrade once, retaining custom text and
all artwork/rules. Language JSON sources are in `data/locales/`; rebuilding editor
assets also regenerates the browser language packs. The game font includes
ąćęłńóśźż and their capital forms in its existing 3×6-pixel/128-glyph budget.
The Atari build encodes the same Polish text. The title logo and
editor authoring controls are not part of the text translation. The Polish names
of all creatures are word play of their own; the original creators are credited
in this file; the title screen names Astrofor as the author of this version.

### Native rendering parity and speed

The native renderer now bakes scenery floor backgrounds and wall ornaments into
the map buffer, rather than redrawing them every frame. Static tall-object rows
are indexed once per level, avoiding full-width scans of empty rows each frame.
The same headless PAL sequence (`80,f,300,c,90`) measured 114 updates per 300
frames before this change and 180 afterward (19 to 30 updates/second).
Helpers occupy $bdc0–$bfff, above the entity arrays; startup clearing preserves
them. The overhang row index occupies $fa80–$fa9f. Assembly guards check bounds.

`./run.sh` regenerates data before building, so changes to data/game.json are
included. To play the exact state exported from the browser:

```bash
./run.sh --game /mnt/c/Users/grzeg/Downloads/game.json
```

This builds the export without replacing data/game.json. Browser-local edits
are only available to the native build after export. A shared custom floor
keeps the layout identical; procedural RNG still differs between platforms.

### Additional two-tile furniture

Furniture now includes five additional 8×16 designs: Tall bookcase (base 15),
Oak cabinet (65), Crimson throne (69), Grand candelabrum (71), and Ceremonial urn
(72). Their upper sprites use previously blank primary-sheet slots 18, 45, 20,
19 and 44, leaving monsters and native wall decorations untouched. Existing
shelf interactions and solid furniture footprints are retained. The Furniture
cards show individual full-height thumbnails and an overlap preview. Known
older saves gain the new options automatically; custom-painted bases or occupied
upper slots are preserved. Existing room furniture patterns use the taller art
where these bases already occur. Rebuild with tools/make_tall_props.py.

### Editing interactive-object artwork

Furniture → Interactive objects — graphics shows unused/used states side by side
for both pots, chest, bookcase, corpse, pool and spikes, plus altar and anvil.
Each Edit button opens an inline 8×8 pixel painter with the game palette,
transparent color 0, automatic saving and one-stroke Undo. Upper tiles of tall
objects can be edited separately. All tall-furniture cards also offer Edit base
and Edit upper. Edits update shared sprite pixels and export with game.json;
interaction rules, loot tables and collision are unchanged. Rebuild an exported
JSON to use the edited art in Atari.

### Reference and map IDs

Click a map cell in Level inspector to display `SPR-nnn` plus a location ID
`LEVEL-depth-layoutHash-Xx-Yy`. The layout hash identifies the raw map, while
sprite IDs identify shared artwork. Entity IDs and raw map codes are included
in the copyable details. Character cells can be identified but cannot be replaced
through matching. Source IDs use one-based columns/rows, for example
`MF-MOCKUP-C9-R10`, `MF-TILESET-C7-R3` and `MF-PROPS-C4-R6`.

Below the mockup, the complete original Minifantasy dungeon and furniture atlases
provide additional selectable 8×8 cells. Match/Undo work for every source; exports
record the exact source file, SHA256, ID and crop (80×80 for the enlarged mockup,
8×8 for native atlases). “Copy selection IDs” supplies the details for discussion.

### Paged game intro

`windows.ml_intro` supports up to 72 wrapped lines, shown nine at a time with a
page counter. Enter/fire advances to the next page; the final press starts play.
The Polish poem source is saved in `data/intro-pl.txt`. Edit the wrapped version
in the editor’s Texts tab; keep each line within 100 pixels (31 glyphs maximum).
Normal message windows retain their 12-line limit.

The junk lines (`$35000`) and the other event windows (`$36000`, one page each) are kept in
VRAM the same way. The native build stores eight 512-byte intro pages in VRAM `$34000–$34fff` and
copies the current page to the inventory text buffer while its modal is open.
`tools/make_data.py` generates `data/intro.bin` and `gen/intro.asm`.
Run `python3 tools/test_intro.py` after building to verify native page navigation.
