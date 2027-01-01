# Kwantowe Atari: all animations

Marcin asks for complete animated sprites for the aliens and the spy, and for life in everything else: keys, portals (the quantum
computers), the links between plates and doors, doors that open. New sheets, `art/tiles/NAME.png`, one row of frames of 8x16 pixels. Colours, the
4x8 rule and all other rules are as before; `art/spec.py` lists every sheet, `python3 art/check_art.py` checks them.

The program holds about 100 pictures in 64 KB, so the numbers of frames are fixed. All sheets are **transparent** and lie over the floor.
Every movement also slides pixel by pixel, therefore draw the body in place, never the way it goes. Frames of one thing keep the same feet line,
size and outline, or it will jump. Frame 0 of an animation must fit the existing still picture.

## The spy (black latex suit, red hair, as in your sheets)

| Sheet | Frames | What happens |
| --- | --- | --- |
| `hero_down`, `hero_up`, `hero_side` | 4 | exist. Please check the walk once more: contact, passing, contact, passing; the hair swings half a step late |
| `hero_push_down`, `_up`, `_side` | 2 | leans forward, both hands on the thing, two steps |
| `hero_wait` | 8 | replaces `hero_idle`, plays slowly after some seconds: weight on the other leg, looks round, flicks her hair, checks her watch, back to 0 |
| `hero_caught` | 4 | the alien gets her: startled, stagger, falls, only a wisp of hair colour. No blood |
| `hero_win` | 4 | at the exit: turns, small salute or a wink, confident |

## The aliens (green, spiky, no black)

| Sheet | Frames | What happens |
| --- | --- | --- |
| `enemy_idle` | 6 | breathes, claws twitch, blinks once. Several stand in one level, so stay calm |
| `enemy_run_down`, `_up`, `_side` | 4 | a fast scuttle, low, legs clearly different in each frame. `side` runs right, the program mirrors it |
| `enemy_bite` | 4 | jumps up, jaws wide open, snap, content. Plays when it reaches her |

## The things

| Sheet | Frames | What happens |
| --- | --- | --- |
| `key_shine` | 6 | always the same readable key; a glint runs over it, 0 and 5 without glint |
| `crate_shine` | 4 | hardly anything: a small lamp or a glint. It must stay a solid box |
| `door_open` | 4 | the door after `door`: lock turns, then it slides apart, last frame only the edges |
| `gate_a_move`, `gate_b_move` | 2 | between closed and open: one third, two thirds. Played backwards for closing |
| `beam` | 4 | the portal copies something: green quantum particles rise over the whole field; the new thing is seen through it, so half of the pixels stay empty |
| `cable_on` | 16 | your 8 `cable` shapes with current, 2 frames each (shape 0 frame 0, shape 0 frame 1, shape 1 ...). Pulses in `amber` run along the wire. Shown while a plate is pressed or a portal copies |
| `wall_cable_on` | 6 | the same for the 3 `wall_cable` shapes |
| `hole` | 4 | exists. The portal should live more: keys flicker, the particle orbits, a loop without a jump |

Keep in mind: many things are on the screen at once. Only spy, aliens while running, and the portals may draw attention.

Order: aliens, spy, door and cables, the rest. Send a note after each group, I put them into the game one by one. Missing sheets do no harm.
