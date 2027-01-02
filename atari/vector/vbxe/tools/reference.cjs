// Runs the JavaScript of browser/Orbita.html itself and writes its rules as tables: gen/reference.json.
//   route: the first 260 obstacles; margins: where the ship touches an obstacle (see README, Collisions).
const fs = require('fs'), path = require('path'), vm = require('vm');
const html = fs.readFileSync(path.join(__dirname, '../../browser/Orbita.html'), 'utf8');
const code = html.match(/<script>([\s\S]*)<\/script>/)[1];
const el = { getContext: () => new Proxy({}, { get: () => () => {}, set: () => true }), hidden: false };
const world = vm.createContext({ Math, Map, Set, Number, String, Array, document: { querySelector: () => el },
  localStorage: {}, innerWidth: 960, innerHeight: 540, devicePixelRatio: 1, performance: { now: () => 0 }, requestAnimationFrame() {} });
const X = vm.runInContext(code + `;({
  route(first, n) { build(first); for (let i = first + 5; i < first + n; i++) append(i); return route.slice(first, first + n) },
  // Does the ship at 'rad' hit obstacle n when the shared angle is a and the time since the crossing dt?
  hit(n, rad, a, dt) { radius = rad; angle = a; time = route[n].t + dt; return blocked(n) },
  parts(n, a, dt) { angle = a; time = route[n].t + dt; return shapes(n) },
  one(part, rad, n) {     // one part alone at relative angle part.a
    radius = rad; const keep = shapes; const ship = hull.map(([x, y]) => [x, y + radius]);
    shapes = () => [part]; let hit = false; time = route[n].t;
    obstacle(n, [0, 0, 1], (poly, color, width) => { if (!width && color === '#ff3049' && overlaps(ship, poly)) hit = true });
    shapes = keep; return hit },
  gate(depth, size, rad, da) {    // is the whole ship inside a hole
    const [a, b] = point([0, 0, 1], da, depth);
    return !hull.some(([x, y]) => Math.hypot(x - a, y + rad - b) > size) },
  at: n => route[n], hull })`, world);
const B = require('./balance.cjs'), plain = X.route, one = X.gate, one1 = X.one, hits = X.hit;
X.route = (first, n) => { const r = plain(first, n); B.apply(r, first); return r };
X.gate = (type, rad, da) => {       // a wall: is the whole ship inside one of its holes
  const g = B.gates[type];
  for (let i = 0; i < g.count; i++) if (X.hole1(g, rad, da + i * Math.PI * 2 / g.count)) return true;
  return false };
// the walls of the waves: slices like those of the prototype's 'wall', but closed in the middle (radius B.hub).
// da: middle of the slice as seen from the ship; points along the outline of the ship are tried
const outline = X.hull.flatMap(([x, y], i) => { const [u, v] = X.hull[(i + 1) % X.hull.length];
  return [...Array(24).keys()].map(k => [x + (u - x) * k / 24, y + (v - y) * k / 24]) });
X.solid = (half, rad, da) => outline.some(([x, y]) => {
  const d = Math.atan2(-x, y + rad) - da;
  return Math.hypot(x, y + rad) < B.hub || Math.abs(d - 2 * Math.PI * Math.round(d / (2 * Math.PI))) < half });
X.slices = (w, goal, rad, a) => {
  for (let i = 0; i < w.count; i++) if (X.solid(w.half, rad, a + goal + (i + .5) * Math.PI * 2 / w.count)) return true;
  return false };
X.hit = (n, rad, a, dt) => X.at(n).meteors ? false : B.sectors[X.at(n).kind] ? X.slices(B.sectors[X.at(n).kind], X.at(n).goal, rad, a) : X.at(n).hole ? !X.gate(X.at(n).gate, rad, a + X.at(n).goal) : hits(n, rad, a, dt);
X.hole1 = (g, rad, da) => {         // one hole with its middle at angle da
  if (!g.web) return one(g.depth, g.size, rad, da);
  const h = Math.PI / g.count;      // the field between two threads, outside of the cross thread
  return X.hull.every(([x, y]) => {
    const u = -Math.sin(da) * x + Math.cos(da) * (y + rad), v = Math.cos(da) * x + Math.sin(da) * (y + rad);
    return u >= g.inner * Math.cos(h) && u * Math.sin(h) - Math.abs(v) * Math.cos(h) >= g.width }) };
X.gates = B.gates;
module.exports = X;
if (require.main === module) {
  const STEPS = 48, rad = k => .92 * k / STEPS, T = Math.PI * 2;
  const route = X.route(0, 260);
  // Largest |angle| (in 1/1024 turns) at which a part still touches the ship, minus its half width; -1: never.
  const edge = (test, sgn = 1, from = 0) => {     // test(0) true -> last true
    if (!test(sgn * from)) return -1;
    let lo = from, hi = Math.PI;
    if (test(sgn * hi)) return 512;
    for (let s = from; s < Math.PI; s += T / 1024) if (!test(sgn * s)) { hi = s; break } else lo = s;
    for (let i = 0; i < 20; i++) { const m = (lo + hi) / 2; if (test(sgn * m)) lo = m; else hi = m }
    return Math.round(lo / T * 1024);
  };
  const ks = [...Array(STEPS + 1).keys()], out = { steps: STEPS, hull: X.hull, pace: B.pace.calm };
  const sector = (style, halves) => halves.map(h => ks.map(k => edge(d => X.one({ a: d, half: h, style }, rad(k), 0))));
  out.bladeHalves = [.155, .185, .245, .39]; out.blade = sector('blade', out.bladeHalves);
  out.wallHalves = [.35, .47, .49, .68, 1.01, 1.05]; out.wall = sector('wall', out.wallHalves);
  out.solidHalf = .47; out.solid = ks.map(k => edge(d => X.solid(.47, rad(k), d)));
  out.toothHalves = [.225, .235, .25, .275, .3, .325, .35, .375, .4, .435]; out.tooth = sector('tooth', out.toothHalves);
  out.maze = ks.map(k => edge(d => X.one({ a: d, half: Math.PI - .62, style: 'wall' }, rad(k), 0)));
  out.gate = Object.fromEntries(X.gates.map((g, s) => [s, ks.map(k => edge(d => X.hole1(g, rad(k), d)))]));
  out.sectors = B.sectors; out.gates = X.gates; out.bricks = B.bricks; out.brickWidth = ks.map(k => B.brickWidth(rad(k)));
  out.route = route.map(({ hole, kind, lv, sign, goal, t, delay, speed, v0, base, slot, fall, ride, core, gate, warp, wave, coaster, bx, by, brick, meteors, theme, rail }) =>
    ({ hole, kind, lv, sign, goal, t, delay, speed, v0, base, slot, fall, ride, core, gate, warp, wave, coaster, bx, by, brick, meteors, theme, rail }));
  fs.writeFileSync(path.join(__dirname, '../gen/' + (B.easy ? 'reference-easy.json' : 'reference.json')), JSON.stringify(out));
  if (process.argv[2]) {
    for (const k of ['blade', 'wall', 'tooth']) out[k].forEach((r, i) => console.log(k, out[k + 'Halves'][i],
      r.map(v => v < 0 ? '.' : v === 512 ? 'A' : v - Math.round(out[k + 'Halves'][i] / T * 1024)).join(' ')));
    console.log('maze', out.maze.join(' '));
    for (const s in out.gate) console.log('gate', s, out.gate[s].join(' '));
    route.slice(0, 30).forEach((g, i) => console.log(i, g.kind, g.slot, g.lv, g.sign, g.delay.toFixed(2), g.speed.toFixed(1), g.v0.toFixed(1), g.goal.toFixed(2)));
  }
}
