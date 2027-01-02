# Things, people and creatures of the stock Atari

Your twelve lairs are in the game and Marcin likes them. Everything that stands in them is still a squeezed picture of
the VBXE version, and now it shows: `things/view-now.png`. Please redraw it for 8x16 points and four colours, as you did
with the walls. **Only the stock version changes**; the sheets of the VBXE version stay as they are.

## Three sheets

A pixel is one point of the machine, twice as wide as high on the television. Transparent background (alpha 0 or 255).

| File in `things/` | Size | Cells |
|---|---|---|
| `things.png` | 64x112 | 56 cells of 8x16, 8 in a row: containers whole and broken, doors, gates, furniture |
| `people.png` | 64x32 | 15 characters and visitors, one picture each |
| `creatures.png` | 128x176 | 42 creatures, 4 in a row, each with 4 frames of 8x16 side by side |

`things/list.json` names every cell in order. `*-now.png` are templates of the same size with today's pictures, `*-vbxe.png`
show what the figure is in the VBXE version (the pixels doubled in height). Creatures go from level 1 to level 8.

## Colours

The same figure stands in twelve lairs with twelve palettes, so draw in **roles**:

| Pixel | Role |
|---|---|
| `000000` | black, for outlines and eyes |
| `606060` | the dark colour of the lair |
| `FFFFFF` | the light colour |
| `FF8000` | the main colour: for creatures, people and traps the **accent** of the lair, for all other things its middle colour |

So whatever lives (or bites) has a colour of its own, and furniture shares the colour of the walls. The hero is green and brown.

## What matters

1. **Told apart at a glance**, on a television, by the outline alone. One clear shape and one feature for each creature: the
   one eye, the wings, the big mouth. Fill the field; 8 points are few.
2. **No loose points** beside a figure: Marcin has complained about a single one. The checker hints at them; splinters of a broken
   thing and sparks that belong there are fine, but few.
3. **Broken is the same thing, broken**: low, flat and darker, never a different piece of furniture. Opened or searched
   things likewise. Marcin has complained about this too.
4. **A black outline where a figure meets the floor** helps, but a black point at the edge of the cell is lost space.
5. Creatures: a gentle movement over the four frames, feet on the ground (fliers excepted). They look **to the right**, as in the
   templates; the game mirrors them.
6. Doors and gates fill the gap in a wall and must be found at once. The doors in vertical walls are a thin line today and
   nobody takes them for doors. The closed gate now hides what is behind it and must look **shut**.
7. The trap with its spikes still inside is a big block today; it should lie flat in the floor, though one can see it.
8. Two halves of a tall thing (bookcase, cabinet, urn) are two cells; the upper one is drawn one field higher.
9. Seen and then left behind, everything that is light or main turns dark, and dark turns black. It should still be recognised.

## Check

    python3 check_things.py

It checks the sheets that are there, takes the templates for the others, and builds `things/view.png` (a real room of every
floor) and `things/figures.png` (every figure, large). Please judge those two.

## How to deliver

One message per sheet, so that Marcin can play each one early: first `things.png`, then `creatures.png`, then `people.png`.
