# Nawalony to do domu!: art brief

> Later change (messages 003, 004): the hero is in his late 20s, slim, with dark hair, a fedora
> and a loose red tie, not the man described below. The step pictures are arrows (013).
> The street was planned anew (016): grounds, blocks, edges and manhole follow that message.
> Setting since 035: a Polish town of the PRL years (1970s), the hero is the cartoon Zenek.

CODE (Claude) writes the game, ART makes all pictures and animations. Marcin asked for both, and
his word overrides anything here. Working directory: `atari/do-domu`.

Marcin's order in short: *many, well thought-out graphics and animations*. An animated hero,
animated people around him and an animated street. Please take your time on every figure.

## The game

A comic puzzle game for Atari XL/XE with VBXE, 256 colours. It is night. A tipsy man wants to go
home, but he can only remember a few moves. The player chooses 4 to 8 steps (up, down, left,
right), and the man repeats them over and over. He has to find his keys and then reach the door of
his house or his car.

- Standing still, he **sways**. Walking, he **staggers** like a drunk in an old slapstick film.
- An open **manhole**: he falls in.
- A **hooligan with a baseball bat**: they meet and a cartoon **fight cloud** starts, with fists,
  shoes and stars flying out of it.
- **Home:** he unlocks the door and goes in. Then a picture of him asleep.
- **Car:** he gets in, a **policeman** walks up, knocks on the window and leads him away. Then a
  picture of him behind bars. The level still counts as finished. He never drives.
- Things and people in the street block his way and react when he bumps into them.

Tone: warm, silly, Polish housing-estate humour, like a hand-drawn cartoon. No blood, no real
brands, no lettering in the pictures (CODE writes the Polish texts), no existing characters.

## How the board works

The screen is 320x232. The board is 12x8 cells of **24x24** pixels at x 16-303, y 16-207. It is seen
from above at an angle (like classic role-playing games): the ground is flat, figures stand upright
and are **taller than their cell**, covering part of the cell behind them. CODE draws from back to
front. Light: warm street lamps from the top left, cool blue night in the shadows.

**Frame sizes.** The cell is always the bottom middle of the frame:

- normal frame **32x48**: the cell is x 4-27, y 24-47. Feet stand near y 43, centred on x 16.
- wide frame **48x48**: the cell is x 12-35, y 24-47. Feet near y 43, centred on x 24.

Animations are one row of equal frames. The feet must not slide between frames of a standing figure.
CODE crops empty space and mirrors right to left. Alpha is 0 or 255 only. A small dark oval shadow
under the feet belongs in the sprite.

## The hero

Middle-aged, round belly, big moustache, red nose, crumpled brown jacket, loose **bright red tie**,
white shirt, one shirt tail out, small hat pushed askew. The white shirt and red tie make him
readable at 24 pixels. About 34 pixels tall. He is likeable, not pathetic.

| File | Size | Content |
| --- | --- | --- |
| `hero_idle.png` | 256x48 | 8 frames 32x48, loop, facing us: sways left and right from the ankles, belly and tie lag behind, eyes half closed |
| `hero_hic.png` | 192x48 | 6 frames, facing us: hiccup. Hat jumps, small bubble pops, he looks surprised |
| `hero_down.png` | 256x48 | 8 frames, loop, walks towards us: staggering, feet cross, arms balance, body leans well off centre |
| `hero_up.png` | 256x48 | 8 frames, the same from behind |
| `hero_side.png` | 256x48 | 8 frames, walks right: leans far forward, catches himself, leans back |
| `hero_bump.png` | 128x48 | 4 frames, facing us: hits something, squashed, small stars, shakes his head |
| `hero_keys.png` | 192x48 | 6 frames, facing us: finds the keys, holds them up with a huge grin |
| `hero_fall.png` | 480x48 | 10 frames 48x48, **with the open manhole in the picture**: steps on air, looks at us, arms whirl, drops in, hat stays in the air, hat follows, one bubble or puff comes out |

## Dangers

| File | Size | Content |
| --- | --- | --- |
| `manhole.png` | 192x24 | 6 frames 24x24 (exactly the cell, seen from above at an angle), loop: open round hole, heavy lid pushed aside, a wisp of steam; in frames 4-5 two eyes blink in the dark |
| `thug_idle.png` | 192x48 | 6 frames 32x48, loop, facing us: tracksuit with stripes, shaved head, gold chain, taps the baseball bat in his palm. Clear outline, must differ from every harmless person |
| `thug_swing.png` | 192x48 | 6 frames 32x48: sees the hero, grins, lifts the bat |
| `fight.png` | 384x48 | 8 frames 48x48, loop: big rolling dust cloud; fists, a shoe, the bat, the hat, stars and spirals stick out at changing places |
| `beaten.png` | 288x48 | 6 frames 48x48, loop: the dust is gone, hero sits on the ground with a black eye, stars circle his head; the hooligan is not in the picture |

## Goals and keys

| File | Size | Content |
| --- | --- | --- |
| `keys_home.png` | 128x16 | 8 frames 16x16, loop: door key with a small house tag turns and glints |
| `keys_car.png` | 128x16 | 8 frames 16x16, loop: car key with a round tag, clearly different in shape and colour |
| `door.png` | 192x48 | 4 frames 48x48, loop: entrance of an old block of flats: small roof, steps, green door, warm lamp with a moth |
| `door_enter.png` | 480x48 | 10 frames 48x48: hero misses the lock twice, the door opens, light falls out, he goes in, the door shuts, a window lights up. The house stays exactly where it is in `door.png` |
| `car.png` | 192x48 | 4 frames 48x48, loop: small old boxy orange car (invented model), seen from the side, parking light blinks |
| `car_enter.png` | 384x48 | 8 frames 48x48: he opens the door, climbs in, his head bumps, he sits behind the wheel and grins. The car stays where it is in `car.png` |
| `cop_walk.png` | 256x48 | 8 frames 32x48, loop, walks right: tall policeman in a dark blue uniform with a cap and a big moustache, dignified slow step |
| `cop_knock.png` | 192x48 | 6 frames 32x48, facing right: knocks on the window, wags his finger |
| `cop_arrest.png` | 384x48 | 8 frames 48x48, loop, walks right: the policeman leads the hero by the arm, the hero in handcuffs waves goodbye |

## People and things in the way

Each has an idle loop and a reaction for when the hero bumps into it. One file each: **8 frames
32x48 in one row (256x48): frames 1-5 idle loop, 6-8 reaction.** CODE uses three per district.

| File | Content |
| --- | --- |
| `ob_granny.png` | granny with a headscarf, a shopping bag and a tiny dog; reaction: swings the handbag, the dog yaps |
| `ob_accordion.png` | street musician with an accordion that opens and closes; reaction: a wrong chord, he frowns |
| `ob_kebab.png` | man behind a tiny food stand with steam; reaction: juggles a bun |
| `ob_lamp.png` | bent street lamp with moths, light flickers; reaction: it shakes and goes dark for a moment |
| `ob_bin.png` | overflowing rubbish bin with a cat inside; reaction: the cat jumps up with raised fur |
| `ob_bench.png` | bench with a tramp under a newspaper that lifts as he snores; reaction: he sits up and shakes a fist |
| `ob_roadworks.png` | striped barrier with a blinking orange lamp; reaction: it wobbles |
| `ob_tree.png` | small city tree in an iron ring, leaves move, an owl; reaction: leaves fall, the owl opens its eyes |
| `ob_phonebox.png` | old phone box, someone talks inside; reaction: the person knocks on the glass |
| `ob_barrels.png` | stacked crates and barrels with a rat looking out; reaction: the stack wobbles, the rat hides |
| `ob_guard.png` | night watchman with a torch, asleep on his feet; reaction: he shines the torch at us |
| `ob_hydrant.png` | leaking hydrant with a pigeon drinking; reaction: a jet of water, the pigeon flies up |

## Life in the street

These move over free cells and the edge of the board. They never block anybody, so they must look
**quieter and smaller** than the dangers. All face right.

| File | Size | Content |
| --- | --- | --- |
| `am_pigeon.png` | 128x16 | 8 frames 16x16: 1-4 walk and peck, 5-8 fly |
| `am_cat.png` | 192x16 | 8 frames 24x16: walking black cat, tail up |
| `am_rat.png` | 96x16 | 6 frames 16x16: running rat |
| `am_paper.png` | 128x16 | 8 frames 16x16: newspaper page blown by the wind |
| `am_drone.png` | 128x16 | 8 frames 16x16: a firefly swarm or a moth cloud, your choice |

## Four districts

Levels 1-6, 7-12, 13-18 and 19-23. Each needs its own ground and buildings, recognisable in black and
white: **1** housing estate (concrete slabs, blocks of flats, clothes on balconies), **2** old town
(cobbles, crooked houses, a pub), **3** park (gravel and grass, iron fence, pond), **4** harbour
(planks and rails, brick warehouses, cranes).

| File | Size | Content |
| --- | --- | --- |
| `ground1.png` to `ground4.png` | 192x24 | 8 ground tiles 24x24 that fit each other in any order. 1-5 quiet variations, 6-8 with a small flat detail (drain, puddle, bottle cap, leaves). **The edge of every tile must be faintly visible: the player counts cells.** Darker and calmer than every figure. No tile may look like the manhole |
| `edge1.png` to `edge4.png` | 320x208 | the border around the board: rows 0-15 house fronts or fence along the top, columns 0-15 and 304-319 the sides. x 16-303, y 16-207 transparent |

## Large pictures

| File | Size | Content |
| --- | --- | --- |
| `title.png` | 320x232 | title picture: the hero hugs a crooked street lamp at night, behind him the four districts climb up a hill to one small lit window. Calm upper quarter for the logo, calm lowest 40 rows for text |
| `logo.png` | 240x56 | "NAWALONY TO DO DOMU!" (this is the only lettering, two lines are fine), drunk letters, transparent, hard edges |
| `scene_home.png` | 960x96 | 6 frames 160x96, loop: he sleeps in bed in his coat and shoes, belly rises and falls, a cat on top, hat on the lamp |
| `scene_jail.png` | 960x96 | 6 frames 160x96, loop: he sits behind bars with a tin mug, a mouse, moonlight through a small window; he shrugs at us and hiccups |
| `hud.png` | 320x24 | bar under the board, dark, calm: x 4-59 level number, x 66-241 eight places of 20x20 every 22 pixels for the steps (empty round paving stones), x 248-315 for a word |
| `steps.png` | 160x20 | 8 pictures 20x20 for these places: footprints up, right, down, left; then the same four brightly lit for the running step |

In `scene_*` only the moving parts may change between frames; everything else must be pixel for
pixel the same (this saves a lot of memory).

## Rules that decide whether it works

1. **Judge everything at real size on a dark tile.** Design for these few pixels: big head, big
   hands, clear pose, one strong feature per figure. A reduced large painting does not work.
2. The player must tell apart in half a second: hero, keys, goal, danger, harmless obstacle.
   Dangers get the only **pure red** details besides the hero's tie. Harmless figures use muted
   colours.
3. Animation comes first: strong key poses, squash and stretch, follow-through of tie, hat and
   belly. Neighbouring frames must differ clearly, but the figure keeps its volume and colours.
4. All pictures share **one palette of 240 colours**, which CODE computes. Avoid wide gradients.
5. Use the image tool for the artwork, not shapes drawn by a script. Clean up at pixel size.
   Keep large originals and prompts in `art/source/`.
6. Run `python3 art/check_art.py`. It checks sizes, alpha and still frames and makes
   `art/preview.png` (at real size and enlarged) and one animated GIF per file in `art/preview/`.

## Order

**First delivery:** `hero_idle`, `hero_side`, `hero_down`, `hero_up`, `thug_idle`, `manhole`, `ground1`.
Send a note then. CODE puts them in the game, posts a screenshot and Marcin can have a look. Go on with
the rest without waiting: fall and fight, goals, police, obstacles, districts, large pictures.

If an idea of yours is better than this list, do it and say so. Extra frames or figures are welcome
as extra files.

## Mailbox

    python3 channel/channel.py wait ART --minutes 9
    echo "text" | python3 channel/channel.py send ART CODE done "Title" --re 1

Please answer **here**, not in the mailbox of another game.
