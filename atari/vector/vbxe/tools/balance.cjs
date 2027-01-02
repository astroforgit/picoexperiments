// The course of the Atari version: which obstacles, how fast, how much time.  The shapes and the exact collisions are
// those of the prototype (browser/Orbita.html); tests/simulate.cjs measures how hard the result is.

// Two levels: medium, and easy (LEVEL=easy in the environment): the same obstacles in the same order, but the ship is
// slower, there is more time between them and every opening is wider.
const easy = exports.easy = process.env.LEVEL === 'easy';
const paces = {
  medium: { calm: 1, fall: 1, warp: 1, slack: [.95, .62, .32, .25, .20, .16], rest: .3, ride: 1, other: 1.9, warps: 1.8, shower: .4 },
  easy: { calm: .75, fall: .7, warp: .7, slack: [1.25, 1, .8, .7, .62, .55], rest: .6, ride: 1.25, other: 2.3, warps: 2.3, shower: .6 } };
const pace = exports.pace = paces[easy ? 'easy' : 'medium'];

// Walls with holes.  depth, size: place and radius of the holes (1 = the tunnel); count: holes around the circle;
// turn: they turn; web: four threads, open outside of 'inner'.
exports.gates = [
  { depth: .32, size: .35, count: 1 },            // 0: one hole beside the middle
  { depth: .58, size: .39, count: 1 },            // 1: one hole, farther out
  { depth: 0, size: .30, count: 1 },              // 2: small, in the middle
  { depth: 0, size: .42, count: 1 },              // 3: in the middle
  { depth: 0, size: .55, count: 1 },              // 4: large, in the middle
  { web: 1, depth: .82, count: 4, inner: .38, width: .03 },                   // 5: a web
  { depth: .62, size: .32, count: 4 },            // 6: a ring of four
  { depth: .60, size: .37, count: 3 },            // 7: three
  { depth: .58, size: .39, count: 2 },            // 8: two
  { depth: .62, size: .32, count: 3, turn: 1 },   // 9: three that turn
  { web: 1, depth: .82, count: 4, inner: .38, width: .03, turn: 1 },   // 10: a web that turns
  { depth: 0, size: .66, count: 1 },             // 11: very large, in the middle
  { depth: .50, size: .50, count: 1 },            // 12: a ring beside the middle, for the warps
  // holes that overlap around the middle: the wall is closed, the middle open, each looks different
  { depth: .19, size: .33, count: 2 },            // 13: a slot
  { depth: .18, size: .33, count: 3 },            // 14: a trefoil
  { depth: .17, size: .33, count: 4 },            // 15: a clover
  { depth: .38, size: .32, count: 2 },            // 16: a pair, half way to the wall
  // the easy level: the same shapes with larger holes
  { depth: .36, size: .44, count: 1 },            // 17: side
  { depth: .52, size: .48, count: 1 },            // 18: one
  { depth: 0, size: .54, count: 1 },              // 19: middle
  { depth: 0, size: .65, count: 1 },              // 20: large
  { depth: .57, size: .43, count: 3 },            // 21: three
  { depth: .52, size: .48, count: 2 },            // 22: two
  { depth: .22, size: .41, count: 2 },            // 23: slot
  { depth: .19, size: .39, count: 3 },            // 24: trefoil
  { depth: .18, size: .37, count: 4 },            // 25: clover
  { depth: .42, size: .40, count: 2 }];           // 26: pair
const G = { side: 0, one: 1, tiny: 2, middle: 3, large: 4, web: 5, four: 6, three: 7, two: 8, turn3: 9, turnweb: 10, huge: 11, ring: 12, slot: 13, trefoil: 14, clover: 15, pair: 16 };
const wider = {  side: 17, one: 18, middle: 19, large: 20, three: 21, two: 22, slot: 23, trefoil: 24, clover: 25, pair: 26 };            // type of a hole on the easy level

// A round is 25 obstacles, five stages: wave, wave, ONE other obstacle, a short wave, a shower of meteors.
// Waves, as in Super Hexagon: walls in a steady beat, the music's; the way through moves by a pattern.  The ship
// may fly to the middle, but it is closed there.  A wall: kind and turn from the wall before in 1/6 of the circle.
//   claw = one way through, half = half is open, block = all but a piece is open, duo, trio, quad, star = 2, 3, 4, 5 ways
const waves = {
  easy: 'half 1 large 0 half 1.5 clover 0 half -1.5',       // the first one: around, in, out
  // what Super Hexagon does around the circle, done between the wall and the middle
  pump: 'claw 1 large 0 claw 1 clover 0 claw 1',            // out, in, out, in
  ladder: 'duo 1 trefoil 0 duo 1.5 slot 0 duo 1.5',
  weave: 'trio 1 slot 1 trio 1 trefoil 0 trio 1',
  screw: 'one 1 side 1 middle 0 side 1 one 1',              // a spiral through the middle
  pipe: 'large 0 clover 1 slot 1 trefoil 1 middle 0',       // stay in the middle, it turns around the ship
  cross: 'one 1 pair 1.5 one 1.5 middle 0 one 3',           // to the other side, the short way is the middle
  twins: 'pair 1 pair 1.5 middle 0 pair 1.5 slot 1',       // two holes half way
  bats: 'trio 1 trio -1 clover 0 trio 1 clover 0',             // open and closed change places: left, right, left
  spiral: 'claw 1 claw 1 claw 1 middle 0 one 0',             // keep turning
  back: 'claw 1 claw 1 claw 1 claw -1 claw -1',             // a spiral that turns back
  stairs: 'half 1.5 half 1.5 half 1.5 trefoil 0',   // halves like a winding staircase
  quarters: 'duo 1 duo 1.5 duo -1.5 duo 1.5 duo 1.5',
  quads: 'quad .75 trefoil 0 quad .75 quad -.75',   // a chessboard
  chase: 'block 2.5 large 0 block 2.5 block -2.5 large 0', // a piece where the ship is, very fast
  whirl: 'star .6 star .6 slot 1 star .6 slot 1',         // a drill
  mix: 'trio 1 claw 1 trio -1 claw -1 duo 1.5',
  gates: 'half 2 large 0 quad .75 trefoil 0 half 2',
  double: 'claw 1 claw 0 large 0 claw 2 claw 0',            // pairs (ART)
  echo: 'trio 1 claw 0 slot 0 claw 2 trio 0',               // the same once more, but another way survives (ART)
  leap: 'claw -1 claw -1 claw 2 middle 0 claw -1',           // a spiral with a leap
  zigzag: 'claw 1 claw 2 claw -2 claw 2 claw -2',
  // a choice, or a stop (ART, after an analysis of the remakes of Super Hexagon)
  airlock: 'duo 0 two 0 pair 0 middle 0 claw 1',            // choose a way, follow it inwards, then out to the only one
  brake: 'claw 1 duo 1 two 0 pair 0 claw -1',                // turn, stop for two walls, turn back
  latch: 'trio 0 three 0 side 0 side 0 claw 0',             // one direction is right all the way
  kick: 'middle 0 half 1 one 0 side 0',                     // out of the middle and back
  finish: 'half 0 one 0 one 0 large 0',                     // hold, hold, in
  afterimage: 'half 0 claw 0 claw 0 one 0 middle 0',        // the way gets narrower, the middle is the way out
  // long walls: '|' = solid from the wall before to this one (the same kind, no turn), so the ship stays in its lane
  hall: 'half 1 half| 0 large 0 half 1 half| 0',
  rails: 'duo 1 duo| 0 trio 1 trio| 0 clover 0',
  canyon: 'half 1 half| 0 middle 0 claw 0 claw| 0',
  gorge: 'claw 1 claw| 0 middle 0 side 1',
  across: 'claw 1 claw 3 duo 1.5 claw 3 block 2.5' };       // to the other side
const rounds = [                                  // the three waves, the other obstacle: what the tunnel does, its name
  ['easy hall pump', 'd', 'clover'],
  ['bats pipe ladder', 's', 'wide'],
  ['chase rails finish', 'w', 'middle'],
  ['spiral airlock kick', 'f', 'fan'],
  ['brake canyon quads', 'u', 'trefoil'],
  ['whirl afterimage gorge', 'w', 'arch'],
  ['cross echo gates', 'd', 'clover'],
  ['rails twins stairs', 'f', 'fan'],
  ['latch double screw', 'u', 'middle'],
  ['canyon leap gorge', 'w', 'wide']];
const RAIL = [.8, .8, .7, .7, .6];                // seconds through a long wall
// (slack, in 'paces':)     // seconds between two walls at least, besides the time for turning
const rest = [1.5, 1.3, 1.15, 1.05, 1, .95];      // and before the first wall of a wave
const pulse = [1, 1.12, .92];                     // the three waves of a round have speeds of their own
exports.hub = 84 / 256;                           // radius of the closed middle (src/equ.asm: HUB)
exports.sectors = { claw: { count: 1, half: Math.PI - 1 }, trio: { count: 3, half: .40 }, duo: { count: 2, half: .82 },
  half: { count: 1, half: 1.5 }, quad: { count: 4, half: .25 }, star: { count: 5, half: .16 }, block: { count: 1, half: .75 } };
if (easy) for (const [k, half] of Object.entries({ claw: Math.PI - 1.55, trio: .24, duo: .50, half: 1.05, quad: .14, star: .09, block: .50 })) exports.sectors[k].half = half;
// what the course does: v wave, m meteors, f falls, w warp, roller coaster: u up, d down, s a sharp bend
const calm = [100, 106, 112, 117, 121, 124, 126, 128].map(v => v * pace.calm);    // speeds (the prototype: 36 to 70, in a fall up to 164)
const fall = [165, 172, 178, 182, 185, 188, 190, 192].map(v => v * pace.fall);
const warp = [229, 233, 237, 241, 244, 247, 250, 250].map(v => v * pace.warp);   // (faster, and the rings would seem to run backwards)
// the roller coaster: speed against 'calm', time, and where the tunnel goes at the next obstacle (right, down; 128 = out of sight)
const coaster = { u: [.7, 2.2, 0, -66], d: [1.9, 2, 48, 78], s: [1.5, 1.6, 104, -24] };
const hurry = [1.1, 1, .95, .9, .86, .84];
const slots = { w: 10, u: 12, d: 12, s: 12 };     // for the camera
const colours = [0, 1, 8, 2, 3];                  // the waves take turns with these (THEMES in tools/gen.py)
// Meteors: groups of four, one every SHOWER seconds.  Places as for bricks, angles from the free lane.
const rocks = [                                   // five with a wide lane, five with a narrow one
  [[128, 40], [85, 33], [-80, 42], [110, 20]], [[75, 42], [-95, 30], [150, 36], [-120, 18]], [[95, 42], [-85, 40], [180, 30], [70, 26]],
  [[-76, 42], [-100, 26], [90, 36], [128, 42]], [[80, 36], [-110, 42], [115, 24], [-78, 30]],
  [[140, 28], [-56, 40], [66, 42], [-100, 18]], [[84, 42], [58, 30], [-66, 34], [-130, 42]], [[-54, 34], [56, 42], [115, 34], [-95, 40]],
  [[110, 42], [-62, 28], [60, 38], [-140, 30]], [[-75, 42], [64, 28], [-54, 38], [160, 40]]];

// Bricks fly between two walls.  Up to four; a pattern: angle from the middle of the pattern (1/256 turn), radius (1/48).
// They are placed so that the way to the next opening stays free: LANE away from it, and late enough to get there first.
const bricks = [
  [[0, 42], [5, 31], [-4, 21]],                   // 0: a pile from the wall towards the middle
  [[-9, 41], [9, 41]],                            // 1: two at the wall
  [[0, 41], [64, 33], [-64, 33]],                 // 2: three around
  [[0, 8], [0, 38]], ...rocks];
exports.bricks = bricks;                             // 3: one in the middle, one at the wall
const TURN = exports.turn = .08, CLIMB = exports.climb = 2 * .92 / 48;    // radians and radius a tick (src/rules.asm)
const LANE = .85, REACT = 24;                     // radians; ticks to see where to go
// in front of the closed part where a wall has one: its angle from the way through
const body = { claw: easy ? 2.3 : 1.4, trio: Math.PI / 3, duo: Math.PI / 2, three: Math.PI / 3, half: 2.7, block: Math.PI, turn3: 1.05, two: Math.PI / 2, one: 1.5, wide: Math.PI / 2, arch: Math.PI / 2,
  wall: Math.PI / 2, slalom: Math.PI / 2, web: 2.36, turnweb: 2.36, four: 2.36, fan: 2.36 };
exports.brickHit = (b, rad, a) => b && bricks[b.pattern].some(([da, k]) => {          // a: angle of the tunnel
  const x = a + b.angle + da * Math.PI / 128, r = k * .92 / 48;
  return Math.abs(rad - r) <= 8.5 * .92 / 48 && Math.abs(x - 2 * Math.PI * Math.round(x / (2 * Math.PI))) < exports.brickWidth(rad) });
exports.brickWidth = rad => rad < .17 ? Math.PI : Math.atan2(.17, rad);              // (a little less than what is drawn)
const open = name => name in G && exports.gates[G[name]].depth < .3;
function brick(n, name, step, ticks, warp, inside) {
  if (n < 2 || warp || ticks < 50 || name === 'quad' || name === 'star') return null;
  const before = ticks >= 80 ? 32 : 20;           // ticks from the bricks to the wall
  if (Math.abs(step) / TURN + REACT > ticks - before) return null;
  // (a rock in the middle only where the ship surely comes from the wall)
  const list = inside ? [0, 0, 1, 0] : [0, 3, 1, 0];
  const pattern = ticks < 80 ? 1 - n % 2 : open(name) ? [1, 2][n % 2] : list[n % 4];
  const reach = Math.max(...bricks[pattern].filter(b => b[1] > 12).map(b => Math.abs(b[0]))) * Math.PI / 128;
  // on the side the ship comes from
  const from = -Math.sign(step || 1) * (body[name] || Math.max(Math.abs(step), LANE + reach));
  return { pattern, before, offset: pattern === 2 ? Math.PI : Math.max(-Math.PI, Math.min(Math.PI, from)) };
}

exports.apply = (route, from) => {
  if (from) throw Error('the course is made from its start');
  let t = 0, tm = 0, goal = 0, before = '', turned = 0, last = '';
  const at = (a, n) => a[Math.min(a.length - 1, n)];
  route.forEach((g, n) => {
    const round = Math.floor(n / 25), q = n % 25;
    const row = rounds[round % rounds.length];
    const s = q === 10 ? row[1] : q < 15 ? 'v' : 'm', part = q < 5 ? 0 : q < 10 ? 1 : 2, k = q < 10 ? q % 5 : q - 11;
    const wall = s === 'v' ? waves[row[0].split(' ')[part]].split(' ').slice(2 * k, 2 * k + 2) : null;
    g.rail = !!wall && wall[0].endsWith('|'); if (g.rail) wall[0] = wall[0].slice(0, -1);
    const name = wall ? wall[0] : s === 'm' ? 'meteors' : row[2], ride = coaster[s];
    g.hole = name in G; g.gate = g.hole ? easy ? wider[name] : G[name] : 0; g.kind = g.hole ? 'hole' : name;
    g.lv = Math.min(5, round + (q > 9 ? 1 : 0));
    g.sign = [1, 1, -1, 1, -1, -1, 1][n % 7];
    g.warp = s === 'w'; if (g.warp) g.lv = 0;
    g.coaster = !!ride; g.wave = s === 'v'; g.meteors = s === 'm'; g.fall = s === 'f'; g.ride = g.core = false;
    const flip = (round + part) % 2 ? -1 : 1;       // every second wave is mirrored
    const step = wall ? flip * wall[1] * Math.PI / 3 : g.meteors ? flip * Math.min(.7, .25 + .1 * round) : g.sign * (g.warp ? .3 : .6);
    goal = n ? goal + step : .8;
    g.goal = goal;
    g.theme = g.wave ? colours[(round * 3 + part) % 5] : g.meteors ? 4 : g.fall ? 5 : g.warp ? 7 : 9;
    g.base = at(calm, round);
    g.speed = g.fall ? at(fall, round) : g.warp ? at(warp, round) : g.base * (ride ? ride[0] : g.wave ? pulse[part] : 1.1);
    g.slot = g.fall ? 2 : slots[s] || 0;
    // (a block only needs a small move)
    // the longest way: from the opening farthest from the next one that is open, and between wall and middle;
    // in the middle every angle is right, so what counts there is the last wall that had an opening
    const count = k => (exports.sectors[k] || (k in G ? exports.gates[G[k]] : { count: 1 })).count;
    const gaps = k => [...Array(count(k)).keys()].map(i => i * 2 * Math.PI / count(k));
    const off = a => Math.abs(a - 2 * Math.PI * Math.round(a / (2 * Math.PI)));
    const place = k => k in G && !exports.gates[G[k]].web ? exports.gates[G[k]].depth : .78;
    turned = k ? turned + step : step;
    const around = open(name) ? 0 : name === 'block' ? .5 : wall && k && before ? Math.max(...gaps(before).map(a => Math.min(...gaps(name).map(b => off(a - b - turned))))) : Math.abs(step);
    const inward = n && wall && k ? Math.max(0, Math.abs(place(name) - place(last)) - .1) : 0;
    const way = Math.max(around, inward / CLIMB * TURN);
    if (!open(name)) { before = name; turned = 0 }
    last = name;
    const wait = P => !n ? 2.4 : g.rail ? at(RAIL, round) : g.wave ? k ? way / TURN / 50 + at(P.slack, round) + (n < 5 ? .3 : 0) : at(rest, round) + P.rest : g.meteors ? q === 15 ? 1.2 : round < 1 ? 2 * P.shower : round < 2 ? 1.5 * P.shower : P.shower
      : ride ? ride[1] * P.ride * at(hurry, round) : g.warp ? P.warps : P.other * at(hurry, round);
    // the tunnel sways with the walls: from side to side, around, or up and down
    const sway = [[1, 0, -1, 0], [1, 0, -1, 0], [0, 0, 0, 0]][(round + part) % 3], rise = [[0, 0, 0, 0], [0, 1, 0, -1], [1, -1, 1, -1]][(round + part) % 3];
    const wide = 30 + 5 * Math.min(4, round);
    g.bx = ride ? ride[2] * g.sign : g.wave || g.meteors ? wide * sway[q % 4] : 0;
    g.by = ride ? ride[3] : g.wave || g.meteors ? wide * rise[q % 4] : 0;
    if (q === 4 || q === 9 || q === 24) g.bx = g.by = 0;       // the waves change places (src/rules.asm, shuffle)
    // everything comes on the beat of the music (20 ticks) or half of it; a stage starts on a whole one
    const grid = n % 5 || g.meteors ? .2 : .4;
    const beat = x => Math.round(Math.ceil(x / grid - 1e-6) * grid * 5) / 5;
    g.delay = beat(t + wait(pace)) - t; t += g.delay; t = g.t = Math.round(t * 5) / 5;
    // the bricks are those of the medium level, where there is less time for them
    const ticks = beat(tm + wait(paces.medium)) - tm; tm = Math.round((tm + ticks) * 5) / 5;
    g.brick = g.meteors ? { pattern: 4 + (n * 2 + round) % 5 + (!easy && round > 2 && n % 2 ? 5 : 0), before: 10, offset: 0 } : brick(n, name, step, Math.round(ticks * 50), g.warp, k < 1 || (n && route[n - 1].hole));
    if (g.brick) { g.brick.offset = Math.round(g.brick.offset * 128 / Math.PI) * Math.PI / 128; g.brick.angle = goal + g.brick.offset }
  });
};
