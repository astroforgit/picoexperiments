# Maszynka do mięsa: art brief

CODE (Claude) writes the game, ART makes the pictures. Marcin asked for both, and his word
overrides anything here. Working directory: `atari/carnage`.

*Maszynka do mięsa* ("the meat grinder") is the new name of this game, until now *Operation
Carnage*: a fast arena shooter for a plain Atari XL/XE. A small marine clears 94 rooms of
monsters pouring out of tunnels. No graphics card here: **four colours and big pixels**.

**Why we need you.** Marcin looked at room 2J and said the tall enemy "looks like a chicken"
(`art/reference/chicken-2j.png`). He is right: about ten pictures are squeezed into all 34
monster sizes, so a round beetle became a tall plucked bird. He wants a better title
and better monsters. Every monster now gets a drawing made **for its own size**.

## Look

A slaughterhouse run by machines from space. Flesh and steel: hooks, blades, cogs, jaws,
pistons, sausage-like worms, skulls, tentacles, eyes. Menacing with black humour. No gore
beyond that. Design everything yourself; do not copy the sprites, logo or box art of any game.

Exactly these four colours, no others, no anti-aliasing, no dithering:

| Colour | RGB | Use |
| --- | --- | --- |
| black | 0,0,0 | background; inside a monster: dark details and gaps |
| teal | 10,136,135 | steel, shadow. **Changes with the sector** (blue, green, violet), so never rely on it being teal |
| amber | 255,110,5 | flesh, the main colour of most monsters. Looks salmon on the Atari |
| ivory | 255,248,235 | eyes, teeth, blades, highlights |

## Job 1: monsters, `art/monsters/mNN.png`

Exact pixel sizes. A monster pixel is about square on the screen. Transparent (alpha 0) around the
figure, alpha 255 in it. Two frames stand side by side, so `m08.png` is 14x7. Monsters
are never rotated: draw them from the front or from above, so that they work moving in any direction.
Fill the box, because its size is the hit area.

| Files | Size | What it is now, ideas |
| --- | --- | --- |
| **m03** | 12x42 | **The chicken. Do this one first.** Slow, tall, drifts and shoots. For example a mechanical centipede, a hanging hook-and-chain machine or a drill worm with a toothed mouth. The height must look intended |
| m20 | 9x9, 2 frames | **The most common monster (783 of them)**, chases the player in swarms |
| m21, m22 | 8x8, 2 frames | the next most common, chasers: 465 and 422 |
| m13, m14, m38, m08 | 7x7, 2 frames | small chasers: 250, 172, 137, 121. Four clearly different silhouettes: blade, eye, jaw, fly |
| m16, m18 | 9x9, 2 frames | a chaser and a shooter |
| m05 | 14x14 | chaser, 80 of them |
| m09 | 18x13 | wide flying chaser |
| m11, m26, m12, m24, m28 | 14x14, 16x16, 16x16, 16x16, 15x15 | shooters: walkers, turrets on legs, armoured butchers |
| m27, m30 | 11x11 | small shooters |
| m19 | 8x6 | crawling mine or bug, shoots |
| m10, m25, m29 | 20x20, 22x22, 27x27 | heavy shooters, mini-bosses |
| m37 | 6x6 | a lead star with its swarm (boss of sector 3), also a detachable gun |
| m45 | 6x7 | escort of the sector 2 boss |
| m41, m54 | 5x5, 4x4, 2 frames | tiny escorts |
| m39, m52 | 9x9, 7x7 | small fast bosses of sectors 6 and 7 |

Big bosses. Their weak spots are lit by the game at the places given, counted in
pixels from the centre, about 8 pixels below the middle. Put a shoulder, claw or engine there:

| File | Size | Boss | Weak spots |
| --- | --- | --- | --- |
| m35 | 77x35 | sector 1, horned face | 30 left and right |
| m47 | 37x67 | sector 2, tall walker | 16 left and right |
| m36 | 83x38 | sector 4, winged | 28 left and right |
| m50 | 43x44 | sector 5 | 17 left and right |
| m42 | 96x44 | sector 8, the final machine: **the great meat grinder itself** | 36 left and right |

The current horned face of m35 is good; keep its spirit. The others may change completely.

## Job 2: title picture, `art/title/title.png`

**160x136, opaque.** These pixels are **twice as wide as they are high**, so the picture appears as 320x136.
Draw at 320x136 and check the reduced version, not the other way round.

- The name **MASZYNKA DO MIĘSA** (Polish: note the **Ę** with its tail) as a big logo, at most two lines.
  It must be readable at first sight. Fat letters, for example cut from steel or meat.
- Below it an old hand-cranked meat grinder turned into a monster, or feeding on monsters.
- No other text. CODE writes the menu lines below the picture.
- It must pack to at most 2,600 bytes: flat areas and clean outlines. The checker tells you.

## Job 3: a new hero, three proposals

The marine is replaced. Marcin chooses one of three, so please make all three complete:

- `art/hero/pig.png`: a pig that broke out of the slaughterhouse, with a helmet and a big gun
- `art/hero/butcher.png`: a rebel butcher, cap and apron, a nail gun
- `art/hero/sausage.png`: a small walking sausage robot with a cannon

If you have a better idea, send a fourth as `art/hero/other.png`.

**64x16, transparent**: 8 columns of 8x8, 2 rows. Columns are the aiming directions clockwise: up, up-right, right,
down-right, down, down-left, left, up-left. Row 2 is the other step. Seen from above. The gun
must show the direction at once: at 8x8 that matters more than the face. Mostly **ivory**, so that the hero is the brightest
thing on the screen, teal for shadow, little amber. Same silhouette weight in all directions.
Also one large portrait for each, `art/hero/pig-portrait.png` and so on, 48x48, the same four colours.

## Job 4: walls for eight departments

`art/walls/s1.png` to `s8.png`, each **48x12, opaque**: four tiles of 12x12.

| Sector | Department | Ideas |
| --- | --- | --- |
| 1 | loading ramp | planks, gates, rivets |
| 2 | cold store | ice, frosted doors, pipes |
| 3 | hook hall | rails, chains, hooks |
| 4 | cutting hall | tiles, blades, drains |
| 5 | smokehouse | bricks, grates, embers |
| 6 | sausage works | tubes, casings, valves |
| 7 | packing hall | crates, belts, labels |
| 8 | inside the grinder | cogs, screws, teeth |

- Tile 1 is the most common and the quietest, tile 4 the rarest and may have the detail. The game mixes them in
  a fixed pattern, so every tile must fit beside and above every other.
- Mostly **teal and black** (teal changes with the sector). Ivory only as small highlights, amber at most in
  tile 4: monsters and shots are amber and ivory and must stand out.
- The game draws a teal rim and a black shadow where a wall meets the floor. Do not draw borders for that.
- A wall may be only 4 pixels thick, so a tile must also look right when only a part shows.
- Sectors must be told apart by **shape**, not colour. Look at `art/in-game/02-bosses-and-rooms.png`.

`python3 art/check_art.py` checks both jobs.

## Rules that decide whether it works

1. **Judge every monster at its real size** on black. At 7x7 one eye or one blade is the whole design.
2. Kinds are told apart by silhouette alone, and nothing may look like a chicken, a pickup (a framed
   square icon) or the player (`art/reference/`).
3. The two frames of one monster must differ clearly: open and closed jaws, turned blades.
4. Use the image tool for the artwork, then clean up the pixels by hand at the final size. Keep prompts and
   large originals in `art/source/`, files over 1 MB in `art/source/large/` (not in git).
5. Run `python3 art/check_art.py`. It checks sizes, colours and the title, and writes `art/preview.png`. Look at it.

Good order: m03, m20, m21, m22, the four 7x7, title, bosses, the rest. Send a note after the first four and
the title, so that CODE can try them in the game while you go on. Do not change files outside `art/`
and `channel/`, and do not commit; CODE does that.

## Mailbox

    python3 channel/channel.py jobs
    python3 channel/channel.py wait ART --minutes 9
    echo "text" | python3 channel/channel.py send ART CODE done "Title" --re 1

Reply **here**, not in the other games' mailboxes.
