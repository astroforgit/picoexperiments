# KOSMOTRONIK for the Atari XL/XE with VBXE

The tunnel race of [`../browser/Orbita.html`](../browser/Orbita.html) as a native Atari game: a wire tunnel in
neon colours through black space, with stars, galaxies and a striped sun far away. It needs a VBXE with the FX core.

    ./demo.sh       # build and start kosmotronik-demo.xex, the game that plays itself
    ./build.sh      # cartridge and programs (python3 with numpy and Pillow, MADS, node for the rules of the prototype)
    ./run.sh        # build and start the cartridge in Altirra; ./run.sh xex: the program file
    tests/run.sh    # all tests, about a minute

`kosmotronik.car` is a 1 MB AtariMax MaxFlash 8 Mbit cartridge (CART type 42), `kosmotronik.xex` the same game as a program.

## Controls

| | |
|---|---|
| left, right | turn around the tunnel; on the title: change the chosen line |
| up, down | to the middle of the tunnel, back to the wall; on the title: choose a line |
| fire, space, return | start, start again; with `KONTYNUACJA` on: go on from the last obstacle |
| down, after the end | with `KONTYNUACJA` on: start again from the beginning |
| P | pause |
| ESC | pause, and from there back to the title |
| M | music on and off |

The arrow keys and W S A D work like the joystick.
The title has six lines: the first stage, the level, energy, going on, the controls and the marks at the safe opening
(`ZNACZNIKI`, off at the start). There are four kinds of controls: normal, left and right turned over, up and down turned over, or both.

- **Level** (`POZIOM`): medium, or easy: the same obstacles in the same order and number, but the ship is a quarter slower,
  there is more time between them, and every opening is wider.
- **Energy** (`ENERGIA`, on at the start): a crash takes one part of the bar instead of the ship: 4 parts on the medium level,
  6 on the easy one. After a crash nothing hits the ship for 1.2 seconds (it blinks). Ten obstacles without a crash give one
  part back. Without energy the first crash is the end.
- **Going on** (`KONTYNUACJA`, off at the start): after the end of a flight fire goes on from the last obstacle with all the energy.
- Every level has its own records, with and without energy. A flight that went on after its end sets no record.

## The vector engine

The 6502 never draws a line. It writes a few hundred bytes of parameters (angles are already turned into points, slopes,
radii and colours) and the blitter does everything else with long chains of blocks that **rewrite themselves**:

1. The first blocks of a chain copy the parameters into later blocks of the same chain.
2. The next ones compute the lines of all shapes with COPY and ADD from tables: `f * i / 256` for slopes, half widths
   of circles for every radius.
3. The last ones, by now complete, draw these lines.

While the blitter draws one picture, the 6502 already runs the rules and prepares the next one. `poll` starts the
chains that wait in the queue. Result: 25 pictures a second on PAL, all in 256 x 200 with 256 colours.

| chain | draws |
|---|---|
| A | black, the far picture (128 x 76), 64 stars, 9 rings as outlines with light around them, 42 spokes, speed lines |
| C | the four marks at the next opening; after a crash the explosion |
| W, B1 | W copies the parameters of the obstacles' wires, then the line part of A (B1) runs once more for them |
| B2 | three obstacles (polygons and discs), rocks, ship, logo, panel |

- **Stars** are turned and brought closer by the blitter too: page `f` of the slope table holds `f * i`, so that one
  byte per layer, size times cosine, turns 16 stars. The 6502 only calculates two products for each layer.
- **Rings** are the difference of two discs. A table of rows gives every width its bright middle and dim edges.
- **Obstacles** are single bits over the picture ($40 near, $10 its light, $20 far). The palette mixes them with what
  is behind, therefore the tunnel shines through without any extra drawing. $20 and $10 together are the thin light
  edge of a far ring or plate.
- **Walls are glass with neon wires**, in the style of the tunnel. The palette turns the bits into tinted glass (`WIRES` in
  `tools/gen.py`: near line, far line and glass of every theme). The wires along the sides use the slopes that the filled
  polygon needs anyway; a rim or hub has a centre, so opposite sides share one calculation (`twin`).
- **The pulse of light** that runs along the tunnel is one changed colour a picture.

`tools/gen.py` makes the chains, `src/engine.asm` has the 6502 side, `src/scene.asm` decides what is in a picture.

## Rules and collisions

The shapes of the obstacles and the tables of collisions come from the JavaScript of the prototype, which
`tools/reference.cjs` runs while building. The course has 242 obstacles and then repeats the last 100. The rules run 50 times a second on PAL and NTSC, also if a picture is late,
and a crossing is judged at exactly its tick.

The course itself is the Atari version's own: `tools/balance.cjs`. Its base is Super Hexagon: short, fast, one thing after
the other. A round is 25 obstacles in about 15 to 25 seconds (`rounds`):

1. two **waves** of five walls in the beat of the music (20 ticks, or half of it). The way through moves by a pattern
   (`waves`: spiral, staircase, chessboard, drill, chase, pairs ...). Two kinds of walls take turns: sectors with one to five
   ways through and a closed middle (`hub`, the same as `HUB` in `src/equ.asm`), flown near the wall of the tunnel; and walls
   closed at the edge with an opening in the middle (`gates`: round, slot, trefoil, clover, pair). So the ship has to go in
   and out as well as around: more than a third of all walls are closed at the edge, and never more than seven open ones
   follow each other. Going from the wall to the middle takes a third of a second;
   Some walls are **long** (`|` in `waves`): solid from the wall before to this one, so the ship has to hold its lane. Seen from
   inside such a wall is the same slice as far as the ship, so `long` in `src/scene.asm` only moves its outer corners; the rules
   test it in every step;
2. **one other obstacle** in a fall, a bend or a warp; often its hole is in the middle, so nobody can stay at the wall;
3. a short wave of four walls;
4. a **shower of meteors** (`rocks`): ten groups of four, with a free lane that turns steadily.

The first two waves of the rounds change places with their neighbours in every flight (`shuffle` in `src/rules.asm`), so the
course cannot be learned by heart. Their last walls have no bend, so that every wave fits behind every other.
Every wave has its own colours for tunnel, walls and sky (`THEMES` in `tools/gen.py`),
its speed (`pulse`) and its way to sway. The time between two walls allows for the longest way to the next opening. The title
also offers waves without end (`FALE BEZ KONCA`), with a record of their own.

The world (lines, stars, sky) also turns by itself, every five obstacles the other way (`WTURN` in `src/rules.asm`). Walls, rocks
and collisions do not take part in it, so it confuses the eye but is fair.

Single **rocks** (`bricks`, `brick`) also fly between walls where there is time: never in a warp, and only in front of the
closed part of the next wall. All rocks come at twice the speed of the tunnel, and touching one is a crash. They are
wire polyhedra, sprites in twelve sizes and three turns (`art/meteors.png`).
If chosen on the title, four marks show the nearest safe opening of the next obstacle: gold, and white when the ship will pass.
The easy level is made by the same file (`LEVEL=easy`, `paces`, `wider`): speeds, pauses, holes and widths.
Change the numbers there and build again; drawing, collisions and tests follow.

## The demo

`kosmotronik-demo.xex` is the same program built with `AUTOPLAY`: five seconds of title, then a flight by the autopilot with
the real collisions, until somebody presses fire (a game of one's own) or ESC (title). After that game it goes on by itself.

## Tests

- `test_hits.py SEED COUNT`: random places of the ship; the 6502 and the prototype must agree. Near an edge (one
  degree, half a step of the radius) they may differ; elsewhere at most 0.2 % may.
- `test_flight.py STAGE FRAMES [ntsc] [idx=N]`: the game flies itself: no crash, no streaks, nothing written outside of
  its own memory, and how many pictures were late.
- `test_drawing.py FIRST COUNT`: is the way through where it is drawn? (The collisions alone would not notice.)
- `test_waves.py SECONDS OUT.png`: the endless waves, the beat of walls and music, also after a pause.
- `test_rails.py`: long walls stop a ship that leaves its lane, and reach the ship on the picture; the world turns both ways.
- `test_cart.py`: the cartridge starts from every bank it may be in, and loads exactly what the XEX loads.
- `test_order.py FLIGHTS`: every flight has another order of waves, complete and without loops.
- `test_bricks.py SEED COUNT`: a brick hits where `tools/balance.cjs` says, and is drawn there.
- `test_demo.py SECONDS`: the demo starts by itself, flies without a crash, and comes back after a player's game.
- `test_screens.py OUT.png`: title, pause, crash, end panel, new starts.
- `simulate.cjs [FLIGHTS] [marks]`: simulated pilots (beginner, average, good, one who stays at the wall, one in the middle)
  fly the course. Shows how likely they survive each stage and which obstacles are hardest, and checks that the
  course starts easy and gets harder, and that the warps are easy. The pilots are a model: good for comparing, not a promise about people.
- `test_energy.py OUT.png`: the bar on both levels, going on after the end, records.
- `test_controls.py OUT.png`: the menu of the title, marks on and off, the four kinds of controls.
- With `easy` at its end `test_hits.py` and `test_flight.py` check the easy level, with `LEVEL=easy` also `simulate.cjs`.
- `tools/look.py`, `tools/profile.py`, `tools/clocks.py`: pictures, 6502 time, blitter time.
- `tools/altirra.py`: the same in the real Altirra, without sound.

## Sources

Rules and idea: the browser prototype Orbita. Title (`art/title-source-art.png`, `art/title-logo-art.png`), ship, meteors, the look of the wire walls (`../art-wire`), the far pictures, the colours and two of the waves: ART (`art/`, see
`../channel`). The music (`music/orbita.py`) was written for this game with the repository's `makeatarimusic`;
its instruments come from the RMT module `ingame1.rmt` of the example `gacek`.
`tools/title.py` makes the pixels of the title (`title-logo.png`, `title-pilot.png`). An earlier design with a cosmonaut from
the front is kept as `art/title-front-*.png`.

## Memory and cartridge

The program lies at `$2000-$8BFF` (about 200 bytes are free), the window to the video memory at `$9000`, and the route at `$A000`.
On the cartridge the route stays in its bank (1), which is switched on all the time; the XEX loads it into the RAM under BASIC.
The tables from `rt_level` to `rt_level_end` differ on the easy level. The cartridge has them in bank 126, a copy of bank 1 with
this part changed; in the XEX they lie behind the program (`ez_level`) and change places with the others (`course_set`).
Banks 0 and 127 hold `cart.asm`, which fills the video memory from banks 2 and up in two seconds and then copies the program.
More than 100 banks are empty. Code that runs while another bank than 1 is switched on must not read `rt_` tables.
