# Better rooms for Dusiołek on the stock Atari

`vanilla/` is Dusiołek for an Atari without VBXE. The game is finished; Marcin does not like how its rooms look.
We want your eye and your ideas first, and a few drawn examples. Nothing is fixed except the hardware.

## See the problem

| File | What it is |
|---|---|
| `rooms-vbxe.png` | 12 rooms with your VBXE tiles. This is the look Marcin likes. |
| `rooms-now.png` | the same 12 rooms on the stock Atari today |
| `rooms/NN-now.png`, `NN-vbxe.png` | each room larger, NN = floor |
| `tiles-now/NN.png` | the tiles in use, 64x80, order of your `tiles.png` but each tile 8x16 |

What we think is wrong:

1. **The tiles were converted, not drawn.** A program takes your 8x8 tiles, doubles every row and sorts the 15 colours
   into three by brightness. Half of the lines the machine can show carry no detail of their own.
2. **Walls look ragged.** Shading that was gentle in 15 colours becomes loose blocks. The wall has no clear top, front
   and edge any more, and no depth.
3. **Floors are one flat, strong colour.** VBXE floors are nearly black with a hint of texture, so things stand out.
   Here a large saturated area (blue, purple, red) shouts louder than the walls and the monsters.
4. **Lairs lost their material.** Rust, mushroom, bone, root and mirror are now the same blocks in another colour.
5. **Things and walls share colours**, so barrels and pots melt into the wall behind them.

You may see other causes. Say so.

## What the machine can do

- The screen shows 20 x 11 fields. **A field is 8 x 16 points, and a point is twice as wide as it is high**, so a field
  is square on the television. Draw at 160 x 176; always judge the stretched view.
- **Four colours per floor, and black**: *dark* (floor today), *light*, *middle* (walls today), *accent*. You choose all
  four for each floor from `colours.png` (128 colours); today's are in `lair-colours.json`. Black stays black.
- **A field may use black, dark, light, and either middle or accent, never both.** The hardware could decide this for
  each quarter of a field (4 x 8 points). The game does it for whole fields; if quarters would help you much, tell us.
- **At most 32 different fields on one screen**, remembered ones included. One picture for each tile number, as in your
  `tiles.png` (the wall numbers 48 to 63 still say where the wall continues: +1 above, +2 left, +4 right, +8 below).
  A second variant of a few tiles is possible if an idea needs it.
- **Remembered rooms** (seen before, out of sight) are made by the game: *dark* becomes black, everything else becomes
  *dark*. So the walls must still read as a shape in one colour.
- Monsters, items and furniture are 8 x 16 as well, with a mask, in black, light and middle or accent.
- The hero has colours of his own (`hero.png`), the same on all floors: green and red-brown.
- No colour changes inside the dungeon picture, no more colours, no half-transparent tricks. Cartridge space is no
  problem: there are more than 300 KB free.

## What we ask for now

Please take your time with the look; three strong rooms are worth more than twelve quick ones.

1. **Your opinion** in `examples/ideas.md`, half a page to a page: what is wrong, what you would change, which colours the
   floors should have, what gives walls depth with three colours, how each lair keeps its material.
2. **Room examples**, all at 160 x 176, drawn for this format and not scaled down from the old tiles:
   - `examples/01-a.png` and `examples/01-b.png`: floor 1 (rust, bars, damp stone) in **two clearly different directions**
   - `examples/05.png`: floor 5 (slag, embers), in the direction you like better
   - `examples/09.png`: floor 9 (mirrors), the same direction
   - In one of them, please also draw a few things from the room (barrel, pot, chest, one monster), to show how they
     stand out.

Use the real rooms, so that we can compare: `rooms/NN.json` has the tile numbers, which fields are in sight, and every
thing with its place; `rooms/NN-canvas.png` is the bare room of today at 160 x 176 to draw over. Draw every field lit
and leave the hero out.

**Check every picture:**

    python3 check.py 01 examples/01-a.png            (room number, then your picture)

It reports colours or fields the Atari cannot show and writes `01-a-view.png`: stretched as on the television, with the
remembered rooms dimmed and the hero in place. Judge that one. If it takes the wrong colour for dark, light, middle or
accent, name them: `--colours 92,0C,96,28`.

## Afterwards

Marcin looks at the examples and picks a direction. Only then comes the next job: the full tiles of the twelve lairs, and
perhaps the furniture and monsters. So please do not draw complete sets yet.

Your files go to `art-exchange/vanilla/examples/`. Everything else in this folder is made by CODE
(`vanilla/tools/rooms.py`); please leave it as it is. Questions are welcome in the channel, also halfway.
