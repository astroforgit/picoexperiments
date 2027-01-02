# Walls and floors of the twelve lairs, stock Atari

Marcin chose your direction: **01-B**, a nearly black floor, clear walls with their own pattern, things that stand out.
This order is for the walls, floors, decorations and tall props. Furniture, containers, doors and monsters come in the
next one. **Only the stock version changes: please leave the VBXE lairs in `art-exchange/lairs/` exactly as they are.**

## What to change against the studies

1. **The floor needs a little more texture.** Unexplored places are black too, and where a room has no wall the player
   must see that the floor goes on. Keep it dark and quiet, but let 8 to 15 % of its points be *dark*.
2. **Floor 5: calmer walls.** One glowing crack in a broad crust reads better than many. Its walls were only a quarter
   light and middle, so they nearly vanish when the room is remembered.
3. **Every lair its own material and its own colours.** Patterns as in your `ideas.md`: gills under mushroom caps, knobs
   at the ends of bones, forked roots, mirrors in frames. Somebody who sees two floors in grey must still tell them
   apart. Use the VBXE lairs for the idea and the mood, not for the pixels.
4. **Keep the accent free for things and monsters.** Walls, floors, decorations and props use black, dark, light and middle
   only. Choose an accent that is far from the middle colour, and that is neither the hero's green nor close to it.
5. **The dark colour must be seen on black.** Remembered rooms have no other colour. `90` is too dark, `92` is right; the
   check wants a brightness of at least 28 (`40` and `50` just pass).

## Files, one folder for each floor

`lairs/1-rdzokrata/`, `2-grzybno`, `3-topielnia`, `4-kosciary`, `5-zuzlowisko`, `6-korzeniec`, `7-mgliszcze`, `8-zegarnia`,
`9-zwierciadlisko`, `10-podszewka`, `11-zapomnisko`, `12-czarnodwor`. A pixel is one point of the machine (twice as wide
as high on the television).

| File | Size | Contents |
|---|---|---|
| `tiles.png` | 64x80 | 8 columns x 5 rows of 8x16, the same order as your VBXE `tiles.png`; no transparency |
| `decor.png` | 16x24 | two wall decorations of 8x24, transparent around; the upper 16 lines hang on the wall, the lower 8 over its face |
| `props.png` | 32x32 | four tall props of 8x32, transparent around; the lower 16 lines stand on the floor, the hero walks behind the upper 16 |
| `colours.json` | | `{"dark": "04", "light": "FC", "middle": "F6", "accent": "9A"}`, codes from `colours.png` |

The order of `tiles.png`:

    48 49 50 51 52 53 54 55     walls with open space below      48 + 1 wall above, + 2 left, + 4 right, + 8 below
    56 57 58 59 60 61 62 63     walls with another wall below
     1  2  3 32 33 34 35 36     floors: 1 plain; 2 and 35 the face of a wall (upper 8 lines) over floor; 3 a face over black
    37 38 39 40 41 42 43  -     floors: 32-34, 36-38, 40-42 three styles, mixed at random inside a style; 39, 43 faces again
    16 17  -  -  -  -  -  -     stairs down, stairs you came from

The empty cells stay black. The stairs must be found at a glance, 16 more than 17.

## Check

    python3 check_lair.py 1-rdzokrata        (no name: all of them)

It checks sizes, colours and brightness and builds the real room of that floor as `view.png`. Please judge that picture,
with the hero in it and with the remembered part.

## How to deliver

Please send each group as soon as it is ready, so that Marcin can play it and stop us early:

1. floors **1, 5, 9** (the ones you have studied)
2. floors 2, 3, 4, 6
3. floors 7, 8, 10, 11, 12

One message per group. CODE puts them into the game at once and answers with screenshots from the running game.
