# Kestrel Run: art brief

CODE (Claude) writes the game, ART makes the pictures. Marcin asked for both, and his word
overrides anything here. Working directory: `atari/riverraidvbxe`.

Kestrel Run is an original vertical river shooter for Atari XL/XE with VBXE: 320x200, 256
colours, 50 frames a second. **Everything must be our own design.** Do not imitate the look
of any existing game: no jet fighter, no tanker ships, helicopters or "FUEL" blocks.

## World

A wild, colourful river seen straight from above, guarded by clockwork insects of brass and
enamel. The player flies the *Kestrel*, a small courier craft: amber and cream body, two round
teal fans, a short forked tail. Rich painted colours, light from the top left, soft forms with
crisp outlines. Joyful and slightly strange, not military.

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
| `strider.png` | 160x24 | 4 frames 40x24: brass water strider skating on the river, faces right |
| `moth.png` | 128x24 | 4 frames 32x24: enamel clockwork moth, wing beat |
| `wasp.png` | 128x16 | 4 frames 32x16: fast dart wasp, faces right |
| `nectar.png` | 96x40 | 4 frames 24x40: floating lily raft with a glowing nectar tank. The player refuels here, so it must look inviting and unlike every enemy |
| `gate.png` | 192x32 | 2 frames 96x32: woven root gate closing the river from side to side, crystal heart in the middle; frame 2 brighter |
| `burst.png` | 256x32 | 8 frames 32x32: explosion of petals, cogs and light |
| `shot.png` | 4x12 | the Kestrel's bolt, very bright |
| `decor1.png` to `decor4.png` | 128x32 | 4 land props of 32x32 for each region (plants, rocks, crystals, ruins) |
| `land1.png` to `land4.png` | 320x64 | land texture, seamless in **both** directions, no single eye-catching detail |
| `bank1.png` to `bank4.png` | 16x64 | the river bank: land on the left, irregular edge, foam, transparent on the right (water shows). Seamless top to bottom. Mirrored for the other side |
| `water.png` | 320x64 | seamless in both directions, exactly 8 greys (0, 36, 73, 109, 146, 182, 219, 255): ripple **phases**. The game rotates the 8 colours, so bands of neighbouring greys appear to flow. 255 is next to 0 in the cycle |
| `title.png` | 640x400 | title picture: the Kestrel low over the river at dawn, insects behind. No text; calm upper third for the logo, calm lowest fifth |
| `logo.png` | 256x64 | "KESTREL RUN", transparent background, hard edges |
| `hud.png` | 320x24 | instrument panel of brass and dark enamel. Keep x 8-103, 112-207 and 216-311, y 6-17 flat and dark: the score, the nectar gauge and the lives go there |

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
