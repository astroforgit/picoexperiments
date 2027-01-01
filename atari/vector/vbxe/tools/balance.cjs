// The course of the Atari version: which obstacles, how fast, how much time.  The shapes and the exact collisions are
// those of the prototype (browser/Orbita.html); tests/simulate.cjs measures how hard the result is.

// Walls with holes.  depth, size: place and radius of the holes (1 = the tunnel); count: holes around the circle;
// turn: they turn; web: four threads, open outside of 'inner'.
exports.gates = [
  { depth: .32, size: .29, count: 1 },            // 0: one hole beside the middle
  { depth: .62, size: .30, count: 1 },            // 1: one hole, farther out
  { depth: 0, size: .30, count: 1 },              // 2: small, in the middle
  { depth: 0, size: .42, count: 1 },              // 3: in the middle
  { depth: 0, size: .55, count: 1 },              // 4: large, in the middle
  { web: 1, depth: .82, count: 4, inner: .38, width: .03 },                   // 5: a web
  { depth: .62, size: .32, count: 4 },            // 6: a ring of four
  { depth: .62, size: .33, count: 3 },            // 7: three
  { depth: .62, size: .32, count: 2 },            // 8: two
  { depth: .62, size: .32, count: 3, turn: 1 },   // 9: three that turn
  { web: 1, depth: .82, count: 4, inner: .38, width: .03, turn: 1 },   // 10: a web that turns
  { depth: 0, size: .66, count: 1 },             // 11: very large, in the middle
  { depth: .50, size: .50, count: 1 }];           // 12: a ring beside the middle, for the warps
const G = { side: 0, one: 1, tiny: 2, middle: 3, large: 4, web: 5, four: 6, three: 7, two: 8, turn3: 9, turnweb: 10, huge: 11, ring: 12 };

// A round is 25 obstacles, five stages.  Two kinds of rounds take turns (A, B):
//   A: calm and a dive | roller coaster with a loop | wave | warp | wave
//   B: roller coaster with sharp bends | warp | dive, carousel | a long wave of ten walls
// In calm parts something closes the edge ('large', 'middle', 'tiny') and something else the middle (blades, webs).
// The roller coaster mixes both, and never two walls with an open middle after each other.  The walls of waves
// are closed in the middle.
// Waves, as in Super Hexagon: walls in a steady beat, the music's; the way through moves by a pattern.  The ship
// may fly to the middle, but it is closed there.
//   kind: claw = one way through, trio = three, duo = two;  steps: turns from wall to wall in 1/6 of the circle
//   (the first one: from the obstacle before the wave)
const waves = [
  { kind: 'claw', steps: [1, 1, 1, 1, 1] },         // 0: a spiral: keep turning
  { kind: 'trio', steps: [1, 1, -1, 1, -1] },       // 1: open and closed change places: left, right, left
  { kind: 'claw', steps: [1, 1, 1, -1, -1] },       // 2: a spiral that turns back
  { kind: 'duo', steps: [1, 1.5, -1.5, 1.5, 1.5] }, // 3: a quarter each time
  { kind: 'claw', steps: [1, 2, -2, 2, -2] },       // 4: a zigzag, far
  { kind: 'claw', steps: [-1, -1, 2, -1, -1] },     // 5: a spiral with a leap
  { kind: 'claw', steps: [1, 3, 1, 1, 3] }];        // 6: to the other side
// by round: the two waves (in B rounds they are one of ten walls)
const program = [[0, 1], [0, 2], [3, 4], [1, 5], [2, 6], [5, 4]];
const slack = [.75, .55, .42, .32, .26, .22];      // seconds between two walls at least, besides the time for turning
exports.hub = 84 / 256;                           // radius of the closed middle (src/equ.asm: HUB)
exports.sectors = { claw: { count: 1, half: Math.PI - 1 }, trio: { count: 3, half: .40 }, duo: { count: 2, half: .82 } };
const W = '- - - - -';                            // a wave
const rounds = [
  ['fan web huge web huge', 'web duo web huge wide', W, 'web wide arch wide arch', W],
  ['web huge web trio web', 'large ring wide ring arch', 'large wide large web swing', W, W],
  ['fan large turnweb rim three', 'fan large web duo web', W, 'large wide arch wide arch', W],
  ['middle fan large web trio', 'middle ring wide ring arch', 'middle split large fan wall', W, W],
  ['teeth middle swing wall two', 'web trio web large turnweb', W, 'middle wide arch wide arch', W],
  ['pulse large web duo turnweb', 'tiny ring wide ring arch', 'middle split tiny swing slalom', W, W]];
// what the course does: f falls, b brakes, c carousel, n narrow part, w warp, x brakes after it, v wave,
//   roller coaster: u up, d down, s a sharp bend, l L the two halves of a loop, e its end
const states = ['...fbudlLevvvvvnwwwxvvvvv', '.usde.wwwxfBCcEvvvvvvvvvv'];
const calm = [88, 95, 102, 107, 111, 114, 116, 118];     // speeds (the prototype: 36 to 70, in a fall up to 164)
const fall = [145, 153, 161, 168, 174, 179, 182, 185];
const warp = [225, 229, 233, 237, 241, 244, 247, 250];   // (faster, and the rings would seem to run backwards)
const time = [1.6, 1.34, 1.14, 1.04, .97, .92, .89, .87];     // how much time there is, against 'pace'
const pace = { '.': 1.75, n: 1.95, f: 1.45, B: 2, C: 1.9, c: 1.75, E: 2.1, b: 2, w: 1, x: 1.3 };
const shortest = 1.05;                            // in a warp there is always time to see and turn
// the roller coaster: speed against 'calm', time, and where the tunnel goes at the next obstacle (right, down; 128 = out of sight)
const coaster = { u: [.62, 2.0, 0, -66], d: [2.15, 1.5, 48, 78], l: [1.25, 1.7, 0, -84], L: [1.95, 1.5, 0, -84], s: [1.5, 1.5, 104, -24], e: [1, 1.6, 0, 0] };
const hurry = [1.1, 1, .95, .9, .86, .84];
const turn = [.3, .55, .8, 1, 1, 1, 1, 1];       // how far it is around the tunnel from one way through to the next
const slots = { B: 4, C: 5, c: 7, E: 9, w: 10, x: 11, u: 12, d: 12, s: 12, e: 12, l: 13, L: 14 };         // for the camera: straight on, carousel begins, goes on, ends

// Bricks fly between two walls.  Three at most; a pattern: angle from the middle of the pattern (1/256 turn), radius (1/48).
// They are placed so that the way to the next opening stays free: LANE away from it, and late enough to get there first.
const bricks = exports.bricks = [
  [[0, 42], [5, 31], [-4, 21]],                   // 0: a pile from the wall towards the middle
  [[-9, 41], [9, 41]],                            // 1: two at the wall
  [[0, 41], [64, 33], [-64, 33]],                 // 2: three around
  [[0, 8], [0, 38]]];                             // 3: one in the middle, one at the wall
const LANE = .85, REACT = 24;                     // radians; ticks to see where to go
// in front of the closed part where a wall has one: its angle from the way through
const body = { claw: 1.4, trio: Math.PI / 3, duo: Math.PI / 2, three: Math.PI / 3, turn3: 1.05, two: Math.PI / 2, one: 1.5, wide: Math.PI / 2, arch: Math.PI / 2,
  wall: Math.PI / 2, slalom: Math.PI / 2, web: 2.36, turnweb: 2.36, four: 2.36, fan: 2.36 };
exports.brickHit = (b, rad, a) => b && bricks[b.pattern].some(([da, k]) => {          // a: angle of the tunnel
  const x = a + b.angle + da * Math.PI / 128, r = k * .92 / 48;
  return Math.abs(rad - r) <= 8.5 * .92 / 48 && Math.abs(x - 2 * Math.PI * Math.round(x / (2 * Math.PI))) < exports.brickWidth(rad) });
exports.brickWidth = rad => rad < .17 ? Math.PI : Math.atan2(.17, rad);              // (a little less than what is drawn)
const open = name => ['large', 'huge', 'middle', 'tiny'].includes(name);
function brick(n, name, step, ticks, warp) {
  if (n < 2 || warp || ticks < 50) return null;
  const before = ticks >= 80 ? 32 : 20;           // ticks from the bricks to the wall
  if (Math.abs(step) / .056 + REACT > ticks - before) return null;
  const pattern = ticks < 80 ? 1 - n % 2 : open(name) ? [1, 2][n % 2] : [0, 3, 1, 0][n % 4];
  const reach = Math.max(...bricks[pattern].filter(b => b[1] > 12).map(b => Math.abs(b[0]))) * Math.PI / 128;
  // on the side the ship comes from
  const from = -Math.sign(step || 1) * (body[name] || Math.max(Math.abs(step), LANE + reach));
  return { pattern, before, offset: pattern === 2 ? Math.PI : Math.max(-Math.PI, Math.min(Math.PI, from)) };
}

exports.apply = (route, from) => {
  if (from) throw Error('the course is made from its start');
  let t = 0, goal = 0;
  const at = (a, n) => a[Math.min(a.length - 1, n)];
  route.forEach((g, n) => {
    const round = Math.floor(n / 25), q = n % 25, state = states[round % 2], s = state[q];
    // after the six rounds the hard ones take turns
    const row = round < 6 ? round : [4, 5, 2, 3][round % 4];
    const wave = waves[program[row][s !== 'v' ? 0 : round % 2 ? Math.floor(q / 5) - 3 : q < 15 ? 0 : 1]];
    const name = s === 'v' ? wave.kind : rounds[row][Math.floor(q / 5)].split(' ')[q % 5];
    const ride = coaster[s];
    g.hole = name in G; g.gate = g.hole ? G[name] : 0; g.kind = g.hole ? 'hole' : name;
    g.lv = Math.min(5, round + (q > 9 ? 1 : 0));
    g.sign = [1, 1, -1, 1, -1, -1, 1][n % 7];
    g.warp = s === 'w' || s === 'x';
    if (g.warp) g.lv = 0;
    g.coaster = !!ride;
    const far = (g.warp ? .3 : ride ? .5 : 1) * (.76 + n * 17 % 9 * .113) * at(turn, round);
    g.wave = s === 'v';
    const step = g.wave ? wave.steps[q % 5] * Math.PI / 3 : g.sign * far;
    goal = n ? goal + step : .8;
    g.goal = goal;
    g.fall = s === 'f' || s === 'b' || s === 'B'; g.ride = 'CcE'.includes(s); g.core = s === 'n';
    g.base = at(calm, round); g.speed = s === 'f' ? at(fall, round) : s === 'w' ? at(warp, round) : ride ? g.base * ride[0] : g.base;
    g.slot = slots[s] || (s === 'f' ? (state[q - 1] === 'f' ? 3 : 2) : 0);
    g.delay = !n ? 2.4 : g.wave ? q % 5 ? Math.abs(step) / .056 / 50 + at(slack, round) : 1.8 : ride ? ride[1] * at(hurry, round) : pace[s] * at(time, round);
    if (g.warp) g.delay = Math.max(shortest, g.delay) + (route[n - 1].warp ? 0 : .35);
    g.bx = ride ? ride[2] * g.sign : g.wave && round && state[q + 1] === 'v' ? (q % 2 ? 40 : -40) : 0;
    g.by = ride ? ride[3] : 0;
    // everything comes on the beat of the music (20 ticks) or half of it; a stage starts on a whole one
    const grid = n % 5 ? .2 : .4;
    g.delay = Math.ceil((t + g.delay) / grid - 1e-6) * grid - t;
    t = Math.round((t + g.delay) * 5) / 5; g.t = t;
    g.brick = brick(n, name, step, Math.round(g.delay * 50), g.warp);
    if (g.brick) { g.brick.offset = Math.round(g.brick.offset * 128 / Math.PI) * Math.PI / 128; g.brick.angle = goal + g.brick.offset }
  });
};
