# KOSMOTRONIK for the Atari XL/XE with VBXE

The tunnel race of [`../browser/Orbita.html`](../browser/Orbita.html) as a native Atari game: a wire tunnel in
neon colours through black space, with stars, galaxies and a striped sun far away. It needs a VBXE with the FX core.

    ./demo.sh       # build and start kosmotronik-demo.xex, the game that plays itself
    ./build.sh      # both programs (python3 with numpy and Pillow, MADS, node for the rules of the prototype)
    ./run.sh        # build and start it in Altirra
    tests/run.sh    # all tests, about a minute

## Controls

| | |
|---|---|
| left, right | turn around the tunnel; on the title: change the chosen line |
| up, down | to the middle of the tunnel, back to the wall; on the title: choose a line |
| fire, space, return | start, go on |
| P | pause |
| ESC | pause, and from there back to the title |
| M | music on and off |

The arrow keys and W S A D work like the joystick.
The title has three lines: the first stage, the controls and the marks at the safe opening (`ZNACZNIKI`, off at the
start). There are four kinds of controls: normal, left and right turned over, up and down turned over, or both.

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
| A | black, the far picture (128 x 76), 64 stars, 9 rings as outlines with light around them, 48 spokes, speed lines |
| C | the four marks at the next opening; after a crash the explosion |
| B2 | three obstacles (polygons and discs), ship, logo, panel |

- **Stars** are turned and brought closer by the blitter too: page `f` of the slope table holds `f * i`, so that one
  byte per layer, size times cosine, turns 16 stars. The 6502 only calculates two products for each layer.
- **Rings** are the difference of two discs. A table of rows gives every width its bright middle and dim edges.
- **Obstacles** are single bits over the picture ($40 near, $10 its light, $20 far). The palette mixes them with what
  is behind, therefore the tunnel shines through without any extra drawing. $20 and $10 together are the thin light
  edge of a far ring or plate.
- **The pulse of light** that runs along the tunnel is one changed colour a picture.

`tools/gen.py` makes the chains, `src/engine.asm` has the 6502 side, `src/scene.asm` decides what is in a picture.

## Rules and collisions

The shapes of the obstacles and the tables of collisions come from the JavaScript of the prototype, which
`tools/reference.cjs` runs while building. The course has 242 obstacles and then repeats the last 100. The rules run 50 times a second on PAL and NTSC, also if a picture is late,
and a crossing is judged at exactly its tick.

The course itself is the Atari version's own: `tools/balance.cjs` says which obstacle comes when (`rounds`), what the
tunnel does there (`state`: calm, narrow, dive, carousel, warp, wave), the speeds, the time and the walls with holes (`gates`).
Something always closes the edge for a while, then something else the middle, so neither place is safe for long.
The calm parts are as fast as the dives of the first version were (318 km/h); a dive is half as fast again and more.
Most of the course is made of **waves** (`waves`, state `v`) as in Super Hexagon: walls in a steady beat whose way through
moves by a pattern (spiral, left and right, zigzag, leap). The ship may fly to the middle everywhere; the walls of the waves
(claw, trio, duo) are closed there by a disc (`hub`, the same as `HUB` in `src/equ.asm`). All walls come on the beat of the music (20 ticks) or half of it,
and the lines flash with each one. The title also offers waves without end (`FALE BEZ KONCA`), with a record of their own.
The **roller coaster** (`coaster`, states `u d s l L e`) climbs slowly, falls fast, throws the tunnel aside and flies loops, in
which the sky turns once around. `bx`, `by` give the track of every obstacle.
Once in 25 obstacles comes a **warp**: 2.5 times the normal speed in a yellow tunnel, with few and easy obstacles that
need only a small move (`warp`, state `w`). It cannot be much faster: above 300 m/s the rings would seem to run backwards.
Between the walls fly **bricks** (`bricks`, `brick`): up to three at a time, touching one ends the flight. They come only
where there is time, never in a warp, and in front of the closed part of the next wall, so the way to its opening stays free.
They fly towards the ship as fast as it flies itself and pass it. They are sprites, drawn in twelve sizes and three turns by `brick_art` in `tools/gen.py`.
If chosen on the title, four marks show the nearest safe opening of the next obstacle: gold, and white when the ship will pass.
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
- `test_bricks.py SEED COUNT`: a brick hits where `tools/balance.cjs` says, and is drawn there.
- `test_demo.py SECONDS`: the demo starts by itself, flies without a crash, and comes back after a player's game.
- `test_screens.py OUT.png`: title, pause, crash, end panel, new starts.
- `simulate.cjs [FLIGHTS] [marks]`: simulated pilots (beginner, average, good, one who stays at the wall, one in the middle)
  fly the course. Shows how likely they survive each stage and which obstacles are hardest, and checks that the
  course starts easy and gets harder, and that the warps are easy. The pilots are a model: good for comparing, not a promise about people.
- `test_controls.py OUT.png`: the menu of the title, marks on and off, the four kinds of controls.
- `tools/look.py`, `tools/profile.py`, `tools/clocks.py`: pictures, 6502 time, blitter time.
- `tools/altirra.py`: the same in the real Altirra, without sound.

## Sources

Rules and idea: the browser prototype Orbita. Title (`art/title-source-art.png`, `art/title-logo-art.png`), ship and the far pictures: ART (`art/`, see
`../channel`). The music (`music/orbita.py`) was written for this game with the repository's `makeatarimusic`;
its instruments come from the RMT module `ingame1.rmt` of the example `gacek`.
`tools/title.py` makes the pixels of the title (`title-logo.png`, `title-pilot.png`). An earlier design with a cosmonaut from
the front is kept as `art/title-front-*.png`.
