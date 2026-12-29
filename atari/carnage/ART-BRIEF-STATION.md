# Maszynka do mięsa: Stacja. Art brief

A **second version** of the game, on its own cartridge. Rooms, waves and rules are the same, the look is new.
The first version stays as it is, so **do not change** `art/monsters`, `art/walls` or `art/title`.
Everything for this version goes into `art/station/`.

## The look Marcin wants

He likes the Atari game *Alien*. Two screenshots are in `alien/reference/` (on this computer only).
Learn the style, draw everything yourself. Do not trace or copy its tiles, figures, logo or monster.

What makes that look:

- The floor is not black. It is **dark blue steel plates** with thin black joints and a few worn dots.
- Walls are **thick blocks seen from above**: a light top edge, a middle tone made by a checkerboard, dark panels.
- Walls throw a **black shadow** on the floor below and to the right.
- The hero is a small **orange** soldier, the only orange thing on the screen.
- Enemies are **green**, small, spiky, insect-like, with a black outline.

## The four colours

The files use the same four RGB values as before, but they mean something else now:

| In the file | On the screen | Use |
| --- | --- | --- |
| teal 10,136,135 | the dark floor colour | floor plates, dark parts of walls and monsters |
| black 0,0,0 | black | joints, shadows, gaps, outlines |
| ivory 255,248,235 | light steel blue | wall edges, eyes, blades, shots |
| amber 255,110,5 | the enemy colour, green in most sectors | monster bodies, tiny warning marks |

No other colours, no anti-aliasing. A checkerboard of teal and ivory gives the middle steel tone: use it.
Pixels are about square, each room is 160x96 of them.

## Jobs

| Files | Size | Notes |
| --- | --- | --- |
| `floors/s1.png` to `s8.png` | 32x32, opaque | One floor for each department. It repeats in both directions, so the edges must match. Teal with black, at least 80% teal. No ivory, no amber |
| `floors/option-a.png`, `option-b.png`, ... | 32x32, opaque | More floor ideas for Marcin to choose from, at least four: large plates, grating, hexagons, worn tiles, a drain, pipes under glass |
| `walls/s1.png` to `s8.png` | 48x12, opaque | Four tiles of 12x12, the first is the most common, the fourth the rarest. Every tile fits beside every other. Amber at most in tile 4 |
| `monsters/mNN.png` | as in ART-BRIEF.md | The same numbers, sizes and frames as `art/monsters`. First m20, m21, m22, m13, m14, m38, m08, then the shooters, then the bosses |
| `title/title.png` | 160x136, opaque | MASZYNKA DO MIĘSA as a big metal logo, below it a meat grinder with alien jaws in space. Here black, teal, amber and ivory look as named, and a pixel is twice as wide as high |
| `panel/panel.png` | 160x26, opaque | The status panel below the room, see below |

Departments: 1 loading ramp, 2 cold store, 3 hook hall, 4 cutting hall, 5 smokehouse, 6 sausage works, 7 packing hall,
8 inside the grinder. Keep them as parts of **one space station**: the same blocks and light, different details.

**Panel** (Marcin asked for one like in *Alien*: metal frame, soldier portrait, bars). Its colours: black; amber = dark brown
metal; ivory = light gold; teal = **green in rows 0 to 11 and orange from row 12**. So a helmet can be green and the face below
it orange. Pixels are twice as wide as high. The portrait takes columns 0 to 19. The game writes into these boxes, keep them
black: rows 3 to 9 and 15 to 21, columns 28-31, 40-79, 84-119, 128-151 (upper) and 28-31, 40-79, 84-115, 124-131, 136-151 (lower).
Small icons stand before them in columns 24-27 (upper: life, lower: bomb) and 36-39 (upper: heart, lower: monster).

The hero is done by CODE with hardware sprites. No hero work.

## Rules

1. The floor must stay calm. Monsters, shots and the hero come first. Judge a whole room, not one tile.
2. A monster made mainly of teal disappears on the floor. Bodies are amber, teal only inside.
3. Light comes from the top left everywhere.
4. The game draws the light rim of the walls and the shadow on the floor. Do not draw them into the tiles.
5. `python3 art/check_station.py` checks everything and writes `art/station/preview.png` with complete rooms. Look at it.
6. Missing files are no problem: the build uses CODE's drafts until yours are there. Existing files in
   `art/station/floors` and `walls` are such drafts. Overwrite them.

Send a note after floors and walls, so that CODE can put them into the game while you draw the monsters.
Change nothing outside `art/station/` and `channel/`, and do not commit.
