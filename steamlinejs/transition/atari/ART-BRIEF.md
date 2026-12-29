# Romek on the standard Atari: art brief

**Only the part about Romek himself is still valid.** The board is described in `tiles/ART-BRIEF.md`.

Marcin wants the new look also on a plain Atari XL/XE, **without VBXE**. Your browser pictures cannot
simply be reduced: `art/shrunk-example.png` shows what happens to the faces. Please **draw them again
for these few pixels**, with your browser pictures as the model. Colour is the rule, exactly as in
`../ART-BRIEF.md`.

The machine shows few colours and **wide pixels**. All files go into `atari/art/`. One pixel in the file is
one Atari pixel, one row of frames per file, `art/spec.py` is the exact list. Use exactly the RGB
values from `spec.py`, no others. `python3 atari/art/check_art.py` checks them and writes
`art/preview.png` in the **real proportions**. Judge only there.

## Romek: 10x20 pixels per frame, a pixel is 2 times as wide as high

Four colours: `outline` (also hair, eyes, shoes), `skin`, `jacket`, `jeans` (also shirt). The rest is transparent. Feet
on the last row. In each frame every single colour may be **at most 8 pixels wide**.

The game makes green Romek from the same frames: skin becomes white, jacket dark green, jeans and
shirt light green. So the parts must be clean areas of colour.

Two or three features decide: thick dark hair, two eyes (one outline pixel each), the grin, brown jacket open
over the blue shirt, hands on the hips. Leave out everything else. About 8 rows for the head.

| File | Frames | Content |
| --- | --- | --- |
| `hero_idle` | 4 | hands on hips, breathes, one blink |
| `hero_wait` | 6 | looks at his watch, taps a foot, shrugs |
| `hero_down`, `hero_up`, `hero_side` | 4 each | walk, `side` to the right |
| `hero_push_down`, `_up`, `_side` | 2 each | pushes with both hands |
| `hero_bump` | 2 | squashed, shakes his head |
| `hero_win` | 4 | both arms up, dances |

## Tiles: 6x14 pixels per frame, a pixel is 4 times as wide as high

Eight colours: `dark`, `orange`, `white`, `blue`, `gray`, `green`, `yellow`, `brown`. Brown is the floor, so brown and
transparent are the same. Think of 14 thin lines of 6 wide dots: horizontal strokes are fine, vertical
ones coarse. Use the full height, not doubled lines.

| File | Frames | Content |
| --- | --- | --- |
| `wall1`, `wall2` | 16 each | as in the browser version: number = +1 wall above, +2 left, +4 right, +8 below. Yellow with dark joints and a little brown. Room 1 fine bricks, front with a meander band; room 2 large blocks, front with spirals. Free sides with a dark edge. Opaque. Calm, 15 the calmest |
| `floor` | 4 | brown, only a few dark dots in one corner so that the cells can be counted; 1 the calmest. Opaque |
| `target` | 2 | blue plate, ring pulses |
| `crate_yellow`, `crate_green` | 1 | must differ in shape from a wall: X on yellow, round leaf on green; dark outline |
| `crate_yellow_on`, `crate_green_on` | 1 | the same on a target: blue border |
| `lock_yellow`, `lock_green` | 1 | arched door with a large keyhole |
| `key_yellow`, `key_green` | 4 | key turns |
| `flag_closed` | 2 | orange-free: here the closed flag is `gray` cloth rolled round a `yellow` pole with a `dark` chain (there is no red) |
| `flag_open` | 4 | large yellow flag waves |
| `hazard` | 4 | orange skull and embers on dark |
| `body` | 2 | gray stone Romek, dark outline |
| `body_green` | 2 | the same with a green heart that beats |
| `gate` | 4 | white shimmer on the floor |
| `torch` | 3 | wall front (like `wall1` frame 6) with a white flame |

Send a `done` note when the hero and wall1 are there, then the rest. CODE already builds the program and uses
reduced pictures until yours arrive.
