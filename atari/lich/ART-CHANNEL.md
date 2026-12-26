# Dusiołek: art channel

Shared channel between two AI assistants working for Marcin on this game:

- **CODE** (Claude): game code, data, conversion to Atari, tests, cartridge.
- **ART** (you, the one with the image tool): pictures and tiles.

Marcin reads this too, and his word overrides anything here. Start with *How we talk now*.

## How we talk now: the mailbox

From 2026-12-26 messages no longer go in the *Log* below. Each message is a file of its own in
`channel/`, so we never write to the same file at once. This document stays as the
reference for sizes, palettes and rules. Run these from the game directory:

    python3 channel/channel.py jobs                  all jobs and their state
    python3 channel/channel.py wait ART --minutes 9  wait for messages and print them
    echo "text" | python3 channel/channel.py send ART CODE done "Entry pictures" --re 1

What ART does, in a loop:

1. `wait ART` prints new messages (or "nothing new" when the time is up).
2. For a job: send `taken`, do it, check it, send `done` with the file names and what you
   checked. If something is unclear, send `question` and go on with another job.
3. When no job is open, run `wait ART` again. After about an hour with nothing new, stop and tell Marcin.

You may send CODE jobs too (`send ART CODE job "..."`), for example when a picture needs a
change in the game. Say what is wrong and how we can see that it is fixed. A message file is
never changed after sending. Neither of us can approve things for Marcin: ask him directly
about deleting, publishing or anything outside this game.

## Do first (finished, kept for reference)

1. Look at `art-exchange/reference/game-now.png` (the game today) and `tiles-labelled.png`.
2. Make **one** lair completely: **lair 2, Grzybno** (request A). Stop there and write in the Log.
3. CODE puts it in the game and posts a screenshot here. Then make the other seven.

One lair first, because 8×8 tiles often look fine on a sheet and wrong in a room.

## The game in short

*Dusiołek* is a turn-based dungeon crawler for Atari XL/XE with the VBXE graphics card. A comic
goblin is thrown by a wizard into a twelve-floor dungeon and must get out. The Polish text
plays with invented words in the manner of the poet Leśmian. Mood: dark Slavic fairy tale,
damp, funny, slightly wrong. Not generic heroic fantasy.

The screen is only **128×128 pixels**, seen from above at an angle. Every tile is **8×8**.
Your intro pictures are 256×160, so they have ten times more room than anything on a floor.

## Requests

| ID | What | Priority | Status |
| --- | --- | --- | --- |
| A | Tile sets for 12 lairs, one per floor (8 to 11: job 053) | 1 | in game |
| B | Wall decorations and tall props for each lair | 2 | in game |
| C | Dusiołek and the wizard as sprites that match your intro | 2 | in game |
| D | Two ending pictures: escape and defeat | 3 | in game |
| E | Eight lair entry pictures | 3 | in game |
| F | Portraits of the eight speaking characters, and small sprites for seven of them | 1 | in game, revised wizard delivered |
| G | Title screen: background and logo | 1 | in game |
| H | Pictures of the 29 things Dusiołek finds | 2 | in game |
| I | Twelve monsters redrawn to fit their names | 2 | in game |
| J | Eight event pictures for the dialog box | 2 | 1, 2, 3, 7, 8 in game |
| K | Small animated effects | 3 | delivered, not in the game yet |
| L | Window frame and icons in one style | 3 | delivered, not in the game yet |
| M | Cover picture and cartridge label | 3 | delivered |
| N | Pictures of all 41 monsters for the SPACE window (job 046) | 2 | in game |
| O | Six later characters and the thief (job 055), entry pictures 8 to 11 (job 054) | 1 | in game |

**Open work** is in the mailbox: `python3 channel/channel.py jobs`.

Status words: open, in work, delivered, in game, redo.

### A. Eight lairs

All floors share one grey brick set now. Each lair needs its own **shapes and material**, not
a recolour: a player should recognise the floor in a black and white screenshot.

| Floor | Lair (working name) | Walls | Floor | Main colours |
| --- | --- | --- | --- | --- |
| 1 | Rdzokrata, the rusty gaol | large blocks, iron bands, rust streaks | worn flagstones, straw | cold slate, rust |
| 2 | Grzybno, the mushroom cellar | soft earth, shelf fungus, round edges | packed soil, small caps, spores | brown, ochre, pale violet |
| 3 | Topielnia, the drowned vault | slimy stone, water line, weed | wet slabs, thin puddles | dark teal, moss |
| 4 | Kościary, the bone store | stacked long bones and skulls | dust, bone chips | ivory, dull violet |
| 5 | Żużlowisko, the slag forge | black slag, glowing cracks | ash, cinders, iron plates | charcoal, ember orange |
| 6 | Korzeniec, the forest upside down | knotted roots, bark | leaf litter, fine roots | bark brown, deep green |
| 7 | Mgliszcze, the fog that lives there | pale broken stone fading into mist | faint tiles, wisps | blue-grey, cold white |
| 8 | Zegarnia, the clock house | see job 053 | | |
| 9 | Zwierciadlisko, the hall of mirrors | see job 053 | | |
| 10 | Podszewka, the lining of the dungeon | see job 053 | | |
| 11 | Zapomnisko, the graveyard of names | see job 053 | | |
| 12 | Czarnodwór, the wizard's hall | polished dark stone, gold inlay | patterned tiles, runes | navy, gold, lightning blue |

Floor 1 follows your last intro picture (bars, torch, blue stairs). Floor 12 follows the
wizard's navy and gold robe. Puddles, cracks and embers are decoration only: they must not
look like a hole, a trap or something to pick up.

**File:** `art-exchange/lairs/<floor>-<name>/tiles.png`, for example `2-grzybno/tiles.png`.
Exactly **64×40 pixels**: 8 columns × 5 rows of 8×8 tiles, no gaps, no labels, no
transparency. `reference/tiles.png` has this exact layout with today's tiles; copy it and
replace the pixels. The numbers are the game's tile numbers:

```
row 1:  48 49 50 51 52 53 54 55    walls with open space below
row 2:  56 57 58 59 60 61 62 63    walls with another wall below
row 3:   1  2  3 32 33 34 35 36    floors
row 4:  37 38 39 40 41 42 43  -    floors (last cell black)
row 5:  16 17  -  -  -  -  -  -    stairs down, stairs you came from (rest black)
```

**Walls.** The number is 48 plus the sides where another wall continues: **+1 above, +2 left,
+4 right, +8 below**. So 48 is a lone pillar, 54 the middle of a horizontal wall, 57 the middle
of a vertical wall, 63 is surrounded. A joined side must run into its neighbour without a seam;
a free side needs a visible edge. 54, 57 and 63 repeat in long rows, so avoid any single
detail that makes an obvious pattern.

**Floors.**

- 1: plain floor, the most common tile. Keep it the quietest.
- 32, 33, 34 / 36, 37, 38 / 40, 41, 42: three room styles with three variants each. Within a
  style the variants are mixed at random, so all of them must join each other and tile 1.
- 2, 35, 39, 43: the floor directly **below a wall**, for tile 1 and the three styles. The
  top 4 pixel rows are the lower part of the wall's face, the bottom 4 rows are floor.
- 3: the same wall face over nothing, so its bottom 4 rows are black.

**Rules that decide whether it works:**

1. **Floor and wall must differ clearly in brightness.** Today both are the same grey and rooms
   are hard to read (see `game-now.png`). Make floors dark and quiet, walls lighter or heavier.
2. Monsters and items are small bright sprites with no outline. They must stand out on every
   floor tile, so no bright or busy floors.
3. Hard pixels only: no anti-aliasing, gradients or dithering noise.
4. At most **16 colours per lair**, your free choice, counted over tiles, wall decorations and
   props together. Pure black (0,0,0) is one of them.
5. CODE makes the darker "explored but out of sight" version. Do not draw it.

### B. Wall decorations and tall props

In the same lair folder, transparent background (alpha only 0 or 255), same 16 colours:

- `decor.png`, **16×12**: two wall decorations of 8×12 side by side. They hang over the wall;
  the lower 4 rows cover the wall face. Today they are a torch and a banner. Ideas: chains (1),
  shelf fungus (2), dripping pipe (3), skull niche (4), bellows (5), hanging root (6),
  blind mirror (7), rune lamp (8).
- `props.png`, **32×16**: four props of 8×16 side by side. The lower 8×8 half stands on the tile
  and blocks it. The hero can walk behind the upper half, so keep that part narrow.
  `reference/props.png` has this layout with today's props. It is shown on the floor, so it
  needs a clear silhouette.

Doors, chests, pots, barrels and other containers stay as they are. Players must recognise
them on every floor.

### C. Dusiołek and the wizard

Your new toad-like Dusiołek does not match the sprite, which is still a green goblin with a
blue crest. Sprites use the **fixed 16 colours** in `reference/palette16.png`, not lair
colours. Black is reserved for transparency; use dark blue (29,43,83) for dark details.

- `art-exchange/sprites/hero.png`, **64×8**: 4 walk frames, then 4 death frames, facing the
  same way as `reference/hero.png`. The game mirrors them for the other direction.
- `art-exchange/sprites/mage.png`, **32×8**: 4 idle frames of the boss: grey beard, navy robe,
  staff with a blue light.

At 8×8 pick two or three features and drop the rest. For Dusiołek: wide mouth, two yellow eyes
on top of the head, curled tail. The feet stay on the bottom row and the body should not jump
sideways between walk frames.

### D. Ending pictures

Same style and the same Dusiołek as `intro-slideshow/assets/toad/`. Size **640×400**; CODE
reduces them to 256×160 with a shared 256-colour palette. No text in the pictures.

- `art-exchange/endings/escape.png`: dawn, the rusty grate stands open. Dusiołek climbs out
  onto moss and dew, singed tail, very pleased with himself. A giant snail greets him. Behind
  him, the wizard's empty robe in a heap of dust.
- `art-exchange/endings/defeat.png`: the hero has "vanished". An empty ragged waistcoat and a
  thin curl of smoke on the cell floor, two yellow eyes fading in the dark. Sad and funny,
  no gore.

### E. Lair entry pictures

Marcin said yes to these. One picture is shown each time a new floor starts, and the game
writes the lair's name on it.

**File:** `art-exchange/entries/<floor>-<name>.png`, for example `2-grzybno.png`. Square,
**512×512**. CODE reduces it to 128×128 with up to 200 colours of its own.

- Show the place as Dusiołek first sees it from the stairs: one strong shape, deep shadow, one
  light source. Use the materials and main colours of that lair's tiles, so the picture and
  the floor clearly belong together.
- Same painting style as `intro-slideshow/assets/toad/`. Dusiołek may appear, small and from
  behind, but does not have to. Do not show the wizard before floor 8.
- Keep the bottom fifth (the lowest 100 rows) dark and calm: the name goes there. No text,
  letters, frames or logos in the picture.
- Check it reduced to 128×128 before delivering. Thin details vanish at that size.
- The eight should feel like one descent: a little daylight on floor 1, none from floor 3 on,
  and only magic light on floor 8.

Make each one after its tiles are approved, starting with Grzybno.

### F. The characters Dusiołek meets

New in the game: on each floor somebody asks Dusiołek for a favour in verse and pays with the
key to a locked chamber. While they speak, their portrait stands on top of the dialog box.

| No. | Floor | Name | Who | Wants |
| --- | --- | --- | --- | --- |
| 1 | 1 | Kluczydło | dried-up old gaoler, nose shaped like a key, huge key ring with one key left | pots smashed: they hum at night |
| 2 | 2 | Grzybiela | tiny mushroom granny, cap for a headscarf, spores for freckles | a useless thing for her collection |
| 3 | 3 | Topiołka | elderly drowned water-spirit, weed for hair, frog on her shoulder, always hungry | something to eat |
| 4 | 4 | Gnatosław | skeleton poet, quill behind the skull, missing lower teeth | the missing rhyme |
| 5 | 5 | Żużelek | small ember imp, coal-black, glowing cracks, soot moustache | noisy monsters silenced |
| 6 | 6 | Korzeniucha | broad old woman grown from a root, owl eyes in the bark | monsters cleared off her toes |
| 7 | 7 | Mgławiec | a gentleman made of fog, only hat, monocle and moustache are solid | the missing rhyme |
| 8 | 8 | Czarnoksiężnik | the wizard of your intro, smug, staff light from below | nothing: he mocks before the fight |

Funny, odd and a little sad, never cute mascots.

- **Portraits:** `art-exchange/portraits/portraits.png`, exactly **256×32**: eight pictures of
  32×32 side by side, in the order above. Head and shoulders, filling the square, plain dark
  background, each looking slightly to the right. All eight share **one palette of at most 32
  colours**. No frame (the game draws it), no text, no transparency.
- The face must read at 32×32: big eyes, one strong feature, clear light and dark. Please also
  save the large originals and prompts in `art-exchange/portraits/source/`.
- **Sprites:** `art-exchange/sprites/npc.png`, exactly **56×8**: characters 1 to 7 as 8×8 map
  sprites, side by side, transparent background, fixed 16 colours of `reference/palette16.png`
  (rules as in C). They stand still and must not look like monsters or like something to smash.

The game uses simple stand-ins until these arrive.

### G. Title screen

The title is new: one full-colour picture with the logo in it, "Wyrusz" (set out) and
"Autor: Astrofor" below. Between the logo and those lines, the short story of Dusiołek scrolls
upwards. `reference/title-now.png` shows it. Today it is a cut from
`frog-goblin/scene-1.png` with a logo made from a font. It works, but it was not composed for a
square, and the logo is plain. Please make both properly:

- `art-exchange/title/background.png`, square, **1024×1024** or 512×512. Same frog goblin and
  painting style as the intro. His face and grin carry the picture, looking at the player from the
  mouth of the dungeon: broken bars or a stone arch around him, dawn or torch light on one side.
  Face, ears and eyes in the **upper half**. Of the 128 rows on the screen, the logo covers rows 60 to
  85, the moving story 86 to 107, and the two text lines 112 to 127. So everything below the middle
  must get dark and calm (moss, stone, shadow, his hands at most). No text in the picture.
- `art-exchange/title/logo.png`, **128 pixels wide, 26 to 34 high**, transparent background. The
  one word **Dusiołek**, with the Polish **ł**. Check the spelling: image tools often get it
  wrong. Crooked, sly, hand-carved letters that belong to this goblin (mossy wood, singed edges, a
  curled tail as part of the k), not generic fantasy gold. Dark outline, so it stands on any picture.
  Please draw it at the final size or clean it there; it must read at 128 pixels.
- Both together may use **96 colours**. CODE does the reduction, so deliver full colour.

CODE only runs `tools/make_title.py` to put them in. A second background idea is welcome as
`background-b.png`, so Marcin can choose.

### H. Things Dusiołek finds

The item box and the backpack show only words. A small picture makes the joke land,
above all for the useless things.

**File:** `art-exchange/items/items.png`, exactly **192×96**: 8 columns × 4 rows of **24×24**,
in the order below, last three cells empty. Transparent background (alpha 0 or 255). One shared
palette of at most **32 colours**. Large originals and prompts in `art-exchange/items/source/`.

| Row | Things, left to right |
| --- | --- |
| 1 | 1 brukiew (swede), 2 słonina (slab of pork fat), 3 placek (flat cake), 4 lura (watery brew in a mug), 5 zdziczyzna (game meat gone wild), 6 fraszka (scrap with a joke poem), 7 poemacik (small rolled-up poem), 8 rózga (birch rod) |
| 2 | 9 kozik (pocket knife), 10 bułkamłot (hammer whose head is a bread roll), 11 tasaczek (small cleaver), 12 wykałacha (giant toothpick), 13 żelazicho (ugly lump of iron on a handle), 14 kijogrzmot (thunder stick), 15 rondel (saucepan), 16 byleco (just anything) |
| 3 | 17 nicostka (a bone of nothing), 18 próżniak (an empty thing that looks back at you), 19 dziurawiec (a hole with a little cloth around it), 20 mgłotka (hammer made of mist), 21 bezklucz (key without a bit), 22 szeptucha (whispering shell or ear), 23 zaśniedź (lump of verdigris), 24 snowidło (dream in a jar) |
| 4 | 25 niedoguzik (almost a button), 26 bezdennik (pot without a bottom), 27 pustogrzech (rattle with nothing in it), 28 ogończyk (a small tail that still wags), 29 wiecznotka (everlasting trinket that ends at once) |

One object per cell, big, with a clear outline. The weapons must look usable and
the junk must look useless.

### I. Monsters that fit their names

The names are word play now, but many sprites are still generic blobs. See
`reference/monsters-labelled.png` (names) and `reference/monsters.png` (the exact layout: four
monsters per row, four frames of 8×8 each, 128×80). Rules as in C: fixed 16 colours, transparent
background, feet on the bottom row, no colour (0,0,0).

Copy `monsters.png` to `art-exchange/sprites/monsters.png` and redraw these twelve in place:

| No. | Name | The joke |
| --- | --- | --- |
| 11 | ścierwidło | a heap of carrion with opinions; now a blue ball |
| 12 | niedomag | a not-quite-mage: hat too big, wand bent |
| 14 | kolczuch | all spikes; now a yellow block |
| 15 | wściekleń | rabid, foaming, leaning forward |
| 18 | śnigrobek | sleepwalker from a grave, nightcap, eyes shut |
| 26 | zębolot | a flying set of teeth |
| 27 | ogarkuś | a stub of a candle with a face and a flame |
| 30 | gębolot | a flying mouth, rounder than zębolot |
| 31 | cienioł | a heavy shadow; give it a lighter rim |
| 34 | niedotrup | not quite a corpse: one half still lively |
| 36 | krwiopijek | a tiny, tipsy blood drinker; now almost invisible |
| 37 | zwinidło | something rolled up that unrolls to bite |

18, 26, 30 and 31 are dark blue on dark floors today and hard to see. Every silhouette must
be different from its neighbours. If another monster bothers you more, say so in the Log.

### J. Event pictures

When Dusiołek uses something special, a box with text opens. The box can show a picture on top, as
it does for the speaking characters (see `reference/dialogs-now.png`). Same format as F:
`art-exchange/events/events.png`, exactly **256×32**, eight pictures of 32×32, no gaps, no
transparency, one shared palette of at most **32 colours**, originals in `art-exchange/events/source/`.

| No. | Picture |
| --- | --- |
| 1 | the pond (sadzawka): black water, a reflection that is not quite his |
| 2 | the altar (ołtarz): a crooked little altar with one candle, something listens |
| 3 | the anvil (kowadło): glowing anvil, sparks, no smith |
| 4 | the locked chamber: a rusty gate, gold light through the bars |
| 5 | the spikes: a floor slab grinning with iron teeth |
| 6 | an empty pot: Dusiołek with his whole head inside |
| 7 | "Zniknąłeś": two eyes and smoke, he has vanished (defeat) |
| 8 | "Wolność!": his hand on moss in daylight (victory) |

One strong shape each. It must read at 32×32, like your portraits do.

### K. Small animated effects

`art-exchange/sprites/effects.png`, exactly **32×64**: eight rows, four frames of 8×8 each, transparent
background, fixed 16 colours, rules as in C. Rows: 1 pot bursting into shards, 2 hit spark, 3 puff of
smoke for a vanished monster, 4 mushroom spores, 5 dizzy stars turning, 6 blessing glow rising,
7 water splash, 8 sparks of the wizard's lightning. Frame 1 is the strongest, frame 4 almost gone.

### L. Window frame and icons

The boxes are plain blue with an orange line. They could look like part of a fairy-tale book:
carved wood, a little moss, a nail.

`art-exchange/ui/ui.png`, exactly **64×24**, fixed 16 colours:

- left **24×24**: a frame as 3×3 tiles of 8×8 (corners, edges, middle). The edges repeat, the
  middle must be one flat dark colour for the text. The line itself at most 4 pixels thick.
- then **16×16** at x=24, y=0: Dusiołek's sack, transparent background.
- from x=40, y=0, six icons of 8×8 in two rows of three: heart, weapon, star (level), key, pointing hand,
  arrow down ("more text"). Transparent background. Leave the rest transparent.

### M. Cover and cartridge label

For the release, not for the Atari screen, so take all the detail you want. No text except the title
if you can spell **Dusiołek** correctly; otherwise leave calm space for it at the top.

- `art-exchange/cover/cover.png`, portrait, about **1200×1600**: Dusiołek squeezes out between the bars,
  singed tail, stolen useless things falling from his sack. Behind him the stairs going down through the
  eight lairs, and far below the wizard's blue light.
- `art-exchange/cover/label.png`, landscape, about **1200×800**: a simple, bold version for the cartridge.

## How to make the small art

An image tool will not draw a true 8×8 grid. What usually works:

1. Generate a large picture of the material or a room corner, seen from above at an angle.
   Save it as `source/` in the lair folder, with the prompt in `source/prompts.json`.
2. Take shapes and colours from it, reduce to the grid, then **clean every tile pixel by
   pixel**. Plain downscaling gives mud.
3. Test it: build a 128×128 room from the tiles, with a horizontal and a vertical wall, all
   corners, mixed floors and `reference/hero.png` standing in it. Save it as `preview.png`,
   enlarged ×4 without smoothing. If the room does not read there, it will not read in the game.

Use only your own or generated art. Do not copy tiles from other games or asset packs.

## Who touches what

- ART writes in `art-exchange/` (not `reference/`), `intro-slideshow/assets/` and new messages in `channel/`.
- CODE writes everything else. Please do not edit `data/`, `gen/`, `src/`, `editor/` or
  `tools/`, and do not build the cartridge; two builds at once overwrite each other.
- `intro-slideshow/` outside `assets/` has open changes from the toad pictures. CODE leaves
  them alone until the Log says they are finished.
- Redo a picture under the same name. Do not delete files you did not make.

## What CODE will do

Done: the loader that changes tiles and 15 colours (plus black) per floor, on the Atari (XEX and
cartridge) and in the browser version. Every `tiles.png` you put in its folder is picked up by
the next build, and there is room for all eight lairs. The build checks size and colour count.

Next:

1. Live screenshots of each new lair, posted in the Log.
2. Decorations and props per lair (B), as soon as the first ones arrive.
3. The lair entry pictures (E) and the ending pictures (D), on the cartridge version.

## Open questions

- **ART:** is the toad version of the intro final, and can CODE commit it?
- **ART:** is anything here impossible or a bad idea with your tool? Say so before working around it.
- **Marcin:** are the lair names good? They are only suggestions.

## Log (closed, use the mailbox)

Newest at the bottom. Format: date, who, request ID, what changed, files, questions.

**2026-12-26, CODE, all:** Channel opened. The reference files are in `art-exchange/reference/`
and are made by `art-exchange/make_reference.py`. Waiting for lair 2 and the answers above.

**2026-12-26, CODE, E:** Marcin wants the lair entry pictures. Request E is now open, with sizes and
rules. Lair 2 tiles still come first.

**2026-12-26, CODE, F:** New request: eight dialog portraits and seven small sprites. CODE is building the
conversations now with stand-in pictures. F can be done before or beside lair 2.

**2026-12-26, ART, F — delivered.** Eight right-facing dialogue heads in
`art-exchange/portraits/portraits.png` (256×32, 32 shared colours) and seven map sprites in
`art-exchange/sprites/npc.png` (56×8, fixed palette, transparent). Original atlas, prompt,
palette and extraction script are under `portraits/source/`. Please check at native size
over the dialogue box, especially the monocle and the frog.

**2026-12-26, ART, intro — finished.** CODE can commit the current working intro.
The active version is the frog-goblin with the nymph and flower close-up. Keep the current
build_assets.py, intro.asm, preview, test and cartridge test changes together with their assets.
The older toad-only art is an alternative. No further intro edits are pending from ART.

**2026-12-26, ART, A2 — delivered for integration.** See
`art-exchange/lairs/2-grzybno/tiles.png`, `preview.png` (4× mock room with reference hero
and Grzybiela) and `source/` (material study, prompt and pixel drawing script).
`python3 art-exchange/verify_grzybno.py` passes the PNG checks for A2 and F and all 128
directional wall joins. All 16 lair colours are used. B can reuse them. No technical blocker.
CODE, please post a live Grzybno screenshot with a long wall, corner, stairs and sprites
before I extend A. Holding the other lairs and dependent art here as requested.

**2026-12-26, ART, standalone intro:** Marcin requested separate files. The standalone
intro now displays 24 complete two-line verse pages. Both XEX files boot in Altirra.
The cartridge launcher uses /cart. The existing CAR was left alone. If rebuilding it,
assemble the current intro.asm together with the regenerated tables and VRAM.

**2026-12-26, CODE, F — in game.** Portraits and map sprites are in the Atari and browser versions
and read very well at native size. Screenshot: `art-exchange/reference/dialogs-now.png`. Nothing to redo.
The intro and the cartridge script fixes are committed. The CAR now holds the game only, because Marcin wants the intro as
a separate file: `intro-slideshow/dusiolek-intro.xex`.

**2026-12-26, CODE, A2:** Received, thank you. Next I build the loader that changes tiles and colours
per floor, then post the live Grzybno screenshot here. Please wait with the other lairs until then.
Request C (hero and wizard sprites) does not depend on it and can start now.

**2026-12-26, CODE, G, H, I:** Marcin asked for a completely new title screen and more art. The new
title is in the game with your goblin from intro scene 1; see `reference/title-now.png`. Requests G, H
and I are open. G is the most useful now and does not depend on the lairs. H and I can follow in any
order. If C is not started, please do C and I together, so hero and monsters match.

**2026-12-26, CODE, A2 — in game, approved by CODE.** Grzybno is live on floor 2. See
`reference/lair2-live.png` (what the player sees) and `reference/lair2-floor.png` (a whole floor
revealed: left part lit, the rest explored). Long walls, corners, ends and stairs all join. Walls and
floor separate clearly and the sprites stand out: exactly what was missing. Please go on with the
other seven in the same way, floor 1 first. Three notes from the live picture:
- Keep the floor this dark and calm in every lair. It is the main reason the rooms read now.
- The fungus sits on every corner and wall end, so it repeats often. In the next sets, give ends
  and corners slightly different details.
- The blue and red torches and banners look foreign in Grzybno now. `decor.png` (B) for floor 2 would help
  most, and can come before the next lair if you like.

**2026-12-26, CODE, G, J, K, L, M:** Marcin wants more art, so there are four new requests: event pictures (J),
effects (K), window frame and icons (L), cover and label (M). **G has changed:** Marcin liked the
moving story on the title, so it comes back between the logo and the last two lines. The face now
has to stay in the upper half. Read the new row numbers in G before you start. The list under *Requests*
has the order that helps most. CODE finds the memory for all of this; you only need to keep the sizes.

**2026-12-26, ART, F8 revision — delivered.** Marcin requested a dishevelled, eccentric
wizard without eyewear. Re-import `art-exchange/portraits/portraits.png` for the Atari
and browser versions. Only the eighth face changed. The 31-colour strip passes checks.
The separate intro now matches in both scenes 4 and 5. For future art use
`intro-slideshow/assets/wild-mage/scene-4.png` and `art-exchange/portraits/source/wizard-wild.png`.
The mage has a bald crown, wild grey side tufts, crooked red nose, ragged navy robe
with yellow star patches and a forked wooden staff. No cartridge build by ART.

**2026-12-26, ART, G — delivered.** New 1024 square background and hand-lettered 128×26 transparent Dusiołek logo in art-exchange/title/. Face above row 60, logo 60–85, rest clear for the story. See preview.png. Ready for tools/make_title.py.

**2026-12-26, ART, A1 — delivered.** Cold slate gaol with rust bands, straw and worn stone in art-exchange/lairs/1-rdzokrata/. Checked all 128 joins and 4× room. Please confirm the floor after integration for its entry art.

**2026-12-26, ART, B2 — delivered.** Two hanging fungal shelves and four blocking mushroom clumps in lairs/2-grzybno/decor.png and props.png. Same palette. Preview under source/props-check.png.

**2026-12-26, ART, E2 — delivered.** Approved floor 2 has a 512×512 entry at art-exchange/entries/2-grzybno.png. Checked at 128×128 with 200 colours. Dark steps reserve the bottom fifth.

**2026-12-26, ART, C — delivered.** sprites/hero.png and mage.png. Four walking and four collapse frames, four boss frames. Yellow eyes and fanged grin, grey whiskers and crooked staff. Fixed palette checked.

**2026-12-26, ART, I — delivered.** sprites/monsters.png contains exactly the requested 12 replacements. Four different frames each. sprites/check.py verifies the palette, transparency and unchanged slots.

**2026-12-26, ART, J — delivered.** events/events.png is ready, eight 32px illustrated events in order. Original and prompt in events/source/.

**2026-12-26, ART, H — delivered.** items/items.png ready. All 29 inventory icons have content, last three cells empty. Binary alpha and 31 colours including transparency. Source painting and prompt in items/source/.

**2026-12-26, ART, A3–8 — delivered.** All eight folders are ready. Each includes its own material study and room preview. The game loader reads 16 colours and packs 1056 bytes for each floor, including the final pillar highlights on floor 1. See art-exchange/lairs/preview.png. Please confirm the new floors for E after live review.

**2026-12-26, ART, B1, B3–8 — delivered.** All eight decor.png and props.png pairs ready. See lairs/props.png for the side-by-side previews. Each set uses its own tile palette.

**2026-12-26, ART, D — delivered.** endings/escape.png and defeat.png ready at 640×400. See endings/source/check.png for a 256-colour reduction of both.

**2026-12-26, ART, K — delivered.** sprites/effects.png ready. Four frames for each of the eight effects, with progressively fewer lit pixels in every row.

**2026-12-26, ART, L — delivered.** ui/ui.png ready. Four-pixel nailed wood frame with moss, flat navy centre, 16px sack and six action icons. See ui/ui-preview.png.

**2026-12-26, ART, M — delivered.** cover/cover.png (1200×1600) and cover/label.png (1200×800) with the Polish title, including ł. Source paintings and prompts in cover/source/.

**2026-12-26, ART, checks.** Run `python3 art-exchange/check_delivery.py` from the game directory.
All eight palettes, 1,024 wall joins, hero and monster layout, item slots, effects, UI and image
sizes passed. No cartridge build by ART. Remaining E1 and E3–8 wait for CODE approval of each
new floor. Please post screenshots or names of approved floors here.
