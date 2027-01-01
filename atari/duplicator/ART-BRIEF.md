# Duplicators on the standard Atari: art brief

A PuzzleScript puzzle by competor (`duplicator.txt`), now for the Atari XL/XE without VBXE. Marcin wants the **tile style of
the Atari game Alien**: two screenshots are in `art/reference/` (on this computer only). Learn the style, draw everything
yourself. Do not trace or copy its tiles, figures or logo.

What makes that look: a floor of **dark blue steel plates** with thin black joints and a few worn dots; walls of **thick light
steel blocks seen from above** with a light top edge and a dark front, partly a checkerboard of steel and floor colour; **black
shadows** right and below the walls; a small **orange soldier**, the only orange thing; small **green spiky aliens**.

## The game

The hero walks field by field and pushes things. There are pairs of duplicator pads. Whoever or whatever stands on one pad is
copied onto the other: hero, crate, key, alien. Two equal things on both pads destroy each other. All heroes move together. Plates open
gates while something stands on them. Keys are pushed into doors. An alien that sees a hero runs at him and kills him. One hero
must reach the exit.

| Thing | Must say |
| --- | --- |
| wall | "never moves, ignore me" |
| pad (`hole`) | the star of the game: a green glowing duplicator, clearly a machine in the floor, always two of them |
| crate | "push me": a compact supply crate, clearly separate from the walls |
| key | "key", large, free on the floor |
| door | "closed, needs a key" |
| plate A / B | flat in the floor, "step on me" |
| gate A / B closed, open | a barrier / the same one drawn back, the field is free |
| exit | "out here" |
| alien | danger, spiky, looks alive |

A and B must be told apart at once: **A = steel colour with ONE mark, B = amber with TWO marks**, on plate and gate alike.
Every thing must be named within one second in the levels of `preview.png`. The floor stays calm.

## Files: `art/tiles/NAME.png`

One row of frames, 8x16 pixels each, no gaps. **A pixel is twice as wide as high**, so a field is square on the screen. Exact RGB
values, frame counts and allowed colours are in `art/spec.py`; no anti-aliasing. `python3 art/check_art.py` checks everything
and draws `art/preview.png` with whole levels: judge there.

| File | Frames |
| --- | --- |
| `wall` | 16, opaque. Number = +1 wall above, +2 left, +4 right, +8 below. Free lower side = the dark front. 15 almost plain |
| `wall_cable` | 3, over a wall: vertical, horizontal, crossing. A conduit for current |
| `floor` | 4, opaque, 0 = the most common, nearly plain |
| `cable` | 8, over the floor, thin, quiet: vertical, horizontal, left+down, up+left, up+right, right+down, all four, left+right+down. They meet the edge at columns 3-4 and rows 7-8 |
| `hole`, `hole_off` | 4 = glowing, moves a little; 1 = switched off, while something stands on it |
| `plate_a`, `plate_b` | 0 = up, 1 = pressed |
| `gate_a`, `gate_b` | 0 = closed, 1 = open |
| `door` | 1. Several doors can stand beside or above each other |
| `exit` | 4, points **up**, moves a little. The program turns nothing, so `exit_left` and `exit_right` are extra files if you like |
| `crate`, `key`, `enemy`, `enemy_run`, `vanish` | transparent around the thing. `enemy` breathes, `enemy_run` runs. `vanish` = something dissolves |
| `hero_down`, `hero_up`, `hero_side` | 4 steps of a walk, 0 = stands. `side` looks right, the program mirrors it. `orange` is for him only |
| `hero_idle` | 4: he looks round, waits |

**One technical rule:** inside each block of 4x8 pixels (four in a field) `black` and `green` cannot stand together. All other mixtures are
free, and orange is free everywhere. On green things use steel, amber or floor colour for eyes and details.
The program draws the wall's shadow on the floor and the copying effect (a thing is built up from below, line by line).

## `art/title.png`, 160x120

The title **DUPLICATORS** and the idea of the game: a machine makes a second orange soldier out of the first one, something green
watches in the dark. A poster, not a screenshot: few large shapes, dark ground. Pixels twice as wide as high. Colours are
free, but **no row may have more than 4 different ones**. The menu stands below it on black, so let the last rows get dark.

## `art/panel.png`, 160x24

The status panel below the board, a metal frame as in the reference. At most 4 colours in the whole file: `(0,0,0)`, dark brown
`(104,56,16)`, light gold `(232,184,96)`, green `(96,208,64)`. The game writes into two boxes, keep them black: columns 44-67 and
116-139, rows 8-15. Draw the words LEVEL before the first and MOVES before the second. Columns 0-19: the soldier's portrait.

Order: wall, floor, hole, hero, crate, alien, then the other tiles (send a note), title, panel. Files that exist already are CODE's
drafts, overwrite them. Change nothing outside `art/` and `channel/`, leave `art/spec.py` and `check_art.py` alone, do not commit.
