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

// A round is 20 obstacles, four stages:  calm, a dive | warp | a dive, carousel | warp.
// In each stage something closes the edge ('large', 'middle', 'tiny') and something else the middle (blades, webs).
// Only in the warps nothing does: everything there is easy and close to the way the ship already flies.
const rounds = [
  ['fan web huge web huge', 'web wide arch wide arch', 'huge web huge web arch', 'huge ring wide ring arch'],
  ['fan large web rim four', 'large wide arch wide arch', 'large wide huge web swing', 'large ring wide ring arch'],
  ['swing large turnweb rim three', 'large wide arch wide arch', 'middle split large fan wall', 'middle ring wide ring arch'],
  ['split middle teeth fan turn3', 'middle wide arch wide arch', 'middle split middle swing iris', 'middle ring wide ring arch'],
  ['teeth middle swing wall two', 'middle wide arch wide arch', 'tiny split middle maze turn3', 'tiny ring wide ring arch'],
  ['pulse middle split iris side', 'tiny wide arch wide arch', 'middle split tiny swing slalom', 'tiny ring wide ring arch']];
//         0        5        10       15        what the course does: f falls, b brakes, c carousel, n narrow part,
//                                            w warp, x brakes after it
const state = '...fbnwwwxfBCcE.wwwx';
const calm = [88, 95, 102, 107, 111, 114, 116, 118];     // speeds (the prototype: 36 to 70, in a fall up to 164)
const fall = [145, 153, 161, 168, 174, 179, 182, 185];
const warp = [225, 229, 233, 237, 241, 244, 247, 250];   // (faster, and the rings would seem to run backwards)
const time = [1.6, 1.34, 1.14, 1.04, .97, .92, .89, .87];     // how much time there is, against 'pace'
const pace = { '.': 1.75, n: 1.95, f: 1.45, B: 2, C: 1.9, c: 1.75, E: 2.1, b: 2, w: 1, x: 1.3 };
const shortest = 1.05;                            // in a warp there is always time to see and turn
const turn = [.3, .55, .8, 1, 1, 1, 1, 1];       // how far it is around the tunnel from one way through to the next
const slots = { B: 4, C: 5, c: 7, E: 9, w: 10, x: 11 };         // for the camera: straight on, carousel begins, goes on, ends

exports.apply = (route, from) => {
  if (from) throw Error('the course is made from its start');
  let t = 0, goal = 0;
  const at = (a, n) => a[Math.min(a.length - 1, n)];
  route.forEach((g, n) => {
    const round = Math.floor(n / 20), q = n % 20, s = state[q];
    // after the six rounds the hard ones take turns
    const name = rounds[round < 6 ? round : 3 + (round + 1) % 3][Math.floor(q / 5)].split(' ')[q % 5];
    g.hole = name in G; g.gate = g.hole ? G[name] : 0; g.kind = g.hole ? 'hole' : name;
    g.lv = Math.min(5, round + (q > 9 ? 1 : 0));
    g.sign = [1, 1, -1, 1, -1, -1, 1][n % 7];
    g.warp = s === 'w' || s === 'x';
    if (g.warp) g.lv = 0;
    const far = (g.warp ? .3 : 1) * (.76 + n * 17 % 9 * .113) * at(turn, round);
    goal = n ? goal + g.sign * far : .8;
    g.goal = goal;
    g.fall = s === 'f' || s === 'b' || s === 'B'; g.ride = 'CcE'.includes(s); g.core = s === 'n';
    g.base = at(calm, round); g.speed = s === 'f' ? at(fall, round) : s === 'w' ? at(warp, round) : g.base;
    g.slot = slots[s] || (s === 'f' ? (state[q - 1] === 'f' ? 3 : 2) : 0);
    g.delay = n ? pace[s] * at(time, round) : 2.45;
    if (g.warp) g.delay = Math.max(shortest, g.delay);
    t += g.delay; g.t = t;
  });
};
