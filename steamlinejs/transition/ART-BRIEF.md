# Romek (Transition): art brief

CODE (Claude) writes the game, ART makes all pictures and animations. Marcin asked for both, and
his word overrides anything here. Working directory: `steamlinejs/transition`.

Marcin's order in short: *the game should look modern: a player with animation phases (also idle
ones), fancier walls, more animated elements. The colours are very important, check the rules.*

This is the browser version (`transition.html`), so there is no palette or memory limit.
`art/in-game/before.png` shows how it looks today.

## The game

A box-pushing puzzle by NinaBirb. The world has two rooms side by side, 13x13 cells each. The
screen shows one room. When Romek walks through the gap in the wall into the other room, the room he
left **resets**. Which things reset and which do not is shown **only by their colour**.

The hero is Romek from the Atari title picture, `atari/assets/romek-title-source.png`: a cartoon
man with dark brushed-back hair, grey temples, thick eyebrows, a cheeky grin, brown jacket, bright
blue shirt, blue jeans, brown shoes. Keep that character.

## Colour is the rule

| Colour | Meaning in the game | Things |
| --- | --- | --- |
| **Yellow** (about #f5d033) | belongs to its room: jumps back to its start when Romek leaves the room | walls, crate, key, lock |
| **Light green** (about #55efc4 to #1b7a3e) | immune: never resets, stays where it is, may cross rooms | green Romek, crate, key, lock |
| **Romek in full colours** | the mortal Romek: sent back to his start when he changes rooms | `romek_*` |
| **Grey** | a lifeless body that can be pushed; when the living Romek dies he wakes up in it | `body` |
| **Grey with a green core** | the same, but he wakes up as green Romek | `body_green` |
| **Dark blue** | target for a crate | `target` |
| **Red** | flag, still closed | `flag_closed` |
| **Yellow flag** | flag is open: the exit | `flag_open` |
| **Orange** | deadly | `hazard` |
| **Brown** | floor, no meaning, always the quietest thing | `floor1`, `floor2` |

So every thing must be recognised by its colour family **at a glance**, on the brown floor. Use
rich shading *inside* the family (yellow: from ochre shadow to cream light), but no foreign colour
of any size: no green moss on yellow walls, no yellow lamp on a green crate, no orange torch glow
that looks like the hazard. The walls are yellow like the crate, because both reset, so walls
should be the deeper, quieter ochre and crates and keys the brighter, more saturated yellow.
Shape must also differ, so that the game works for colour-blind players: yellow things have
square, hard forms; green things carry one small round leaf or drop emblem.

## Size and view

The cell is **32x32** pixels, shown at double size or more. View from above at an angle, like classic
role-playing games: the floor is flat, figures stand upright. Light from the top left.

- **32x48 frame** (figures, crates, flags): the cell is the lower 32x32 part, x 0-31, y 16-47. Feet near
  y 43, centred on x 16. The upper 16 rows overlap the cell behind.
- **32x32 frame**: exactly the cell.

Every animation is one row of equal frames, no gaps, no labels. Alpha 0 or 255 only. A small dark
oval shadow under figures and crates belongs to the sprite. `side` faces **right**; CODE mirrors it.
CODE adds light, glow, particles and smooth movement between cells, so do not paint big glows.

## Files, all in `art/`

`art/spec.py` is the exact list with sizes and frame counts.

**Romek**, `romek_*.png`, about 38 pixels tall, big head, clear pose:

| File | Frames | Content |
| --- | --- | --- |
| `romek_idle` | 8 | facing us, breathes, one blink, weight moves a little |
| `romek_wait` | 12 | played after some seconds without a key: looks at his watch, taps his foot, shrugs at us, hands back on the hips like in the title picture |
| `romek_down`, `_up`, `_side` | 6 each | walk: contact, passing, push-off; jacket and hair follow |
| `romek_push_down`, `_up`, `_side` | 4 each | both hands forward, body leans in, feet dig in |
| `romek_bump` | 4 | facing us: something is too heavy or in the way, squashed, shakes his head |
| `romek_win` | 8 | facing us, holds both arms up, little dance |
| `romek_die` | 8 | orange flash, he turns grey and crumbles to dust; last frame may be empty. Funny, not cruel |
| `romek_wake` | 8 | starts exactly as `body` frame 1; colour rises from the shoes to the hair, he shakes himself; ends as `romek_idle` frame 1 |
| `romek_warp` | 8 | he dissolves into yellow squares from the feet up (CODE plays it backwards at the start point) |

**Green Romek**, `green_*.png`: the same list without `warp`, with **the same poses pixel for pixel**. He is
the hero of most levels and must look alive and beautiful: skin pale mint, jacket deep green, shirt
bright mint, hair very dark green, white eyes. You may make him from the finished Romek frames by
mapping the colours part by part (not by one flat tint). `green_wake` starts as `body_green`.

| File | Frames | Content |
| --- | --- | --- |
| `body` | 6 | grey stone Romek, standing, eyes closed, arms hanging; only a small glint or dust moves |
| `body_green` | 6 | the same statue with a glowing light green heart in the chest that beats slowly |

**Room**

| File | Frames | Content |
| --- | --- | --- |
| `floor1`, `floor2` | 8 each | brown floor tiles that fit each other in any order, 1-5 quiet, 6-8 a small flat detail. Room 1: worn wooden boards or clay tiles. Room 2: stone slabs. Cell joints faintly visible: the player counts cells |
| `wall1`, `wall2` | 16 each | walls, see below. Room 1: golden brick with the meander pattern from the title picture. Room 2: ochre sandstone blocks with carved spirals |
| `decor` | 6 | transparent things that hang on a wall front: meander tablet, spiral tablet, small shelf, clock, crack, small window. Yellow and brown only |
| `torch` | 6 | wall lamp with a calm **pale cream** flame, not orange |
| `gate` | 8 | lies flat on the floor in the gap between the rooms: a soft white and pale violet shimmer with small squares that drift. It says: *here something changes* |

*Walls.* The frame number is the sum of the sides where the wall goes on: **+1 above, +2 left,
+4 right, +8 below**. Frame 0 is a lone pillar, 6 the middle of a horizontal wall, 9 of a vertical wall,
15 is surrounded. A joined side runs on without a seam; a free side has a clear edge. When nothing
follows below (frames 0-7), the lower 14 rows show the wall's front face in shadow; the rest is the
lit top. 15 fills large areas: keep it very quiet.

**Things**

| File | Frames | Content |
| --- | --- | --- |
| `crate_yellow`, `crate_green` | 6 | solid crate with metal corners, a glint runs over it |
| `key_yellow`, `key_green` | 8 | key turns and floats |
| `lock_yellow`, `lock_green` | 6 | a door block with a large keyhole that fills the cell; the keyhole gleams |
| `unlock_yellow`, `unlock_green` | 8 | the same block opens and disappears |
| `target` | 6 | dark blue plate in the floor with a thin bright blue ring that pulses |
| `target_on` | 6 | the same, pressed and lit; its rim must be visible around the crate that stands on it |
| `flag_closed` | 8 | red flag rolled round its pole and chained, stirs a little |
| `flag_open` | 8 | bright yellow flag waving proudly |
| `hazard` | 8 | orange: a pit of embers with a small skull face, as in the original sprite |
| `fx_reset` | 8 | yellow squares gather and form a cell: a yellow thing returns to its place |
| `fx_dust` | 6 | brown dust puff behind a pushed crate |
| `fx_spark` | 6 | white star |
| `title` | 1 | 832x468, title picture: Romek stands between two rooms, the left one golden, the right one mint green, his grey body in the doorway behind him, the crate and flag near. Calm lower quarter for the menu. No lettering |
| `logo` | 1 | 480x160, "ROMEK" in the fat coloured letters of the Atari title, transparent, hard edges |

## Rules that decide whether it works

1. Judge everything at real size on the brown floor, and all things next to each other.
2. A drawn figure, not a reduced painting. Neighbouring frames differ clearly, but size, colours
   and ground line stay the same.
3. The scene stays calm: floor and walls quiet, things clear, Romek the liveliest.
4. Use the image tool for the artwork, not shapes drawn by a script. Clean up at pixel size.
   Keep large originals and prompts in `art/source/`.
5. Run `python3 art/check_art.py [names]`: sizes, alpha, still frames, ground line, colour family. It
   writes `art/preview.png` and a GIF per animation.

## Order

**First delivery:** `romek_idle`, `romek_side`, `romek_down`, `romek_up`, `green_` of the same four, `wall1`, `floor1`,
`crate_yellow`, `crate_green`. Then a short `done` note; CODE posts a screenshot. Go on with the rest without waiting. The game uses every file as soon as it is there.

If an idea of yours is better than this list, do it and say so.

## Mailbox

    python3 channel/channel.py wait ART --minutes 9
    echo "text" | python3 channel/channel.py send ART CODE done "Title" --re 1

Please answer **here**, not in the mailbox of another game.
