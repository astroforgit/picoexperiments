# Bikini Ace (first called Kestrel Run): art brief

CODE (Claude) writes the game, ART makes the pictures. Marcin asked for both, and his word
overrides anything here. Working directory: `atari/riverraidvbxe`.

Kestrel Run is an original vertical river shooter for Atari XL/XE with VBXE: 320x200, 256
colours, 50 frames a second.

**Changed on 2026-12-27: Marcin wants real vehicles, not insects.** A tank must read as a tank, a
boat as a boat. Design every vehicle yourself. Do not look up, trace or imitate the sprites,
colours, logo or box art of River Raid or any other game.

## World

A wild, colourful river seen straight from above, held by a rogue machine army. The player flies
the *Kestrel*, a small courier aircraft: amber and cream body, two round teal fans in the wings,
a short forked tail. The army has its own livery: gunmetal and dark red with cream hazard
stripes and brass details. Rich painted colours, light from the top left, crisp dark outlines,
chunky, slightly toy-like shapes with visible rivets, hatches and rotors.

Four regions follow one another:

| No. | Region | Land | Accent |
| --- | --- | --- | --- |
| 1 | Fern delta | deep green ferns, moss | magenta flowers |
| 2 | Copper canyon | orange and rust layered rock | turquoise mineral veins |
| 3 | Glass frost | pale blue ice, snow | violet crystals |
| 4 | Ember marsh | dark plum earth | glowing orange fungi |

## Files, all in `art/`

Exact sizes. Sprites have alpha 0 or 255 only and no drop shadow (the game makes it). Animations
are one row of equal frames with the subject fixed in place. Everything points **up** or, for
the things that cross the river, faces **right** (the game mirrors them).

| File | Size | Content |
| --- | --- | --- |
| `kestrel.png` | 96x64 | 3 columns of 32x32: banking left, level, banking right. 2 rows: two fan positions |
| `strider.png` | 160x24 | 4 frames 40x24: armoured patrol boat with a gun turret and a wake, faces right |
| `moth.png` | 128x24 | 4 frames 32x24: twin-rotor helicopter, the rotors turn |
| `wasp.png` | 128x16 | 4 frames 32x16: fast delta-wing drone with an engine flame, faces right |
| `nectar.png` | 96x40 | 4 frames 24x40: fuel barge: round deck, glowing turquoise glass tank, hose. No lettering. The player refuels here, so it must look inviting and unlike every enemy |
| `gate.png` | 192x32 | 2 frames 96x32: steel floodgate closing the river from side to side, two towers and a glowing red lock in the middle; frame 2 brighter |
| `burst.png` | 256x32 | 8 frames 32x32: explosion: flash, fireball, flying metal, smoke |
| `shot.png` | 4x12 | the Kestrel's bolt, very bright |
| `decor1.png` to `decor4.png` | 128x32 | 4 land props of 32x32 for each region: **1 a battle tank** in the colours of the region with a clear turret, barrel and tracks, 2 a bunker or radar post, 3 and 4 plants, rocks or crystals |
| `land1.png` to `land4.png` | 320x64 | land texture, seamless in **both** directions, no single eye-catching detail |
| `bank1.png` to `bank4.png` | 16x64 | the river bank: land on the left, irregular edge, foam, transparent on the right (water shows). Seamless top to bottom. Mirrored for the other side |
| `water.png` | 320x64 | seamless in both directions, exactly 8 greys (0, 36, 73, 109, 146, 182, 219, 255): ripple **phases**. The game rotates the 8 colours, so bands of neighbouring greys appear to flow. 255 is next to 0 in the cycle |
| `title.png` | 640x400 | title picture: the Kestrel low over the river at dawn, patrol boats, a helicopter and a tank on the bank behind. No text; calm upper third for the logo, calm lowest fifth |
| `logo.png` | 256x64 | "KESTREL RUN", transparent background, hard edges |
| `hud.png` | 320x24 | instrument panel of brass and dark enamel. Keep x 8-103, 112-207 and 216-311, y 6-17 flat and dark: the score, the fuel gauge and the lives go there |

## Rules that decide whether it works

1. Player, enemies and bolts must stand out on all four regions and on the water: land darker
   and quieter, sprites bright with a dark outline.
2. Enemies are told apart by silhouette alone.
3. All pictures share one palette of 240 colours, which CODE computes. Avoid wide smooth gradients.
4. Check everything at its real size.

Please use the image tool for the artwork, not shapes drawn by a script, and keep large originals
and prompts in `art/source/`. Good order: kestrel, nectar, enemies, land1, bank1, water; then
send a note so CODE can try them, and go on with the rest.

## Mailbox

    python3 channel/channel.py wait ART --minutes 9
    echo "text" | python3 channel/channel.py send ART CODE done "Title" --re 1

Reply **here**, not in the Dusiołek mailbox.
