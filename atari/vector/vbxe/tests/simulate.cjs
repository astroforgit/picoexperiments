// Simulated pilots: how hard is the course?   node tests/simulate.cjs [FLIGHTS]
//   A pilot sees an obstacle when the last one is behind the ship and it is near enough, needs time to react, aims
//   for the nearest way through that looks wide enough, and makes mistakes: in the angle, in the radius and about where
//   a moving part will be.  (With the marks on,
//   the argument "marks", 40 % less of the last kind.)  Inside a wave the next wall is seen before the last one is passed.  Time that is left is used to correct them.  Two more never make mistakes but never leave the wall or the middle.
const marks = process.argv.includes('marks');      // the marks of the title menu, off as in the game
const X = require('../tools/reference.cjs');
const flights = +process.argv[2] || 600, N = 100, route = X.route(0, 260);
const A = 72, R = 16, TAU = Math.PI * 2, SPIN = .056, CLIMB = .019;     // grid; radians and radius in a tick
const B = require('../tools/balance.cjs'), bricked = [0, 0];
const memo = new Map();
const free = n => {             // grid of what is open, by angle against the goal, and how far each place is from trouble
  const g = route[n], key = [g.kind, g.lv, g.sign, g.hole && g.gate, n === 0].join();
  if (!memo.has(key)) {
    const open = [], room = [];
    for (let a = 0; a < A; a++) for (let r = 0; r <= R; r++) open.push(!X.hit(n, .92 * r / R, a * TAU / A - g.goal, 0));
    for (let a = 0; a < A; a++) for (let r = 0; r <= R; r++) {
      let best = open[a * (R + 1) + r] ? .3 : 0;
      for (let da = -7; da <= 7 && best; da++) for (let dr = -5; dr <= 5; dr++) {
        const q = r + dr; if (q < 0 || q > R) continue;
        if (!open[(a + da + A) % A * (R + 1) + q]) best = Math.min(best, Math.hypot(da * TAU / A * Math.max(.1, .92 * r / R), .92 * dr / R));
      }
      room.push(best);
    }
    const cells = [];            // open places: angle, radius, price of a narrow one
    open.forEach((o, i) => o && cells.push([Math.floor(i / (R + 1)) * TAU / A, .92 * (i % (R + 1)) / R, Math.max(0, .25 - room[i]) * 120]));
    memo.set(key, cells);
  }
  return memo.get(key);
};
let seed = 1;
const rnd = () => (seed = (seed * 48271) % 2147483647) / 2147483647;
const gauss = () => Math.sqrt(-2 * Math.log(rnd())) * Math.cos(TAU * rnd());
const wrap = a => a - TAU * Math.round(a / TAU);
const moving = new Set(['fan', 'rim', 'wall', 'swing', 'iris', 'teeth', 'split', 'maze', 'pulse']);
const SIGHT = 192;
const pilots = {
  beginner: { react: .55, miss: .30, radial: .10, guess: .30, slip: .02, lo: 0, hi: 1 },
  average: { react: .40, miss: .18, radial: .06, guess: .20, slip: .01, lo: 0, hi: 1 },
  good: { react: .28, miss: .09, radial: .035, guess: .10, slip: .002, lo: 0, hi: 1 },
  'at the wall': { react: 0, miss: 0, radial: 0, guess: 0, lo: .8, hi: 1 },
  'in the middle': { react: 0, miss: 0, radial: 0, guess: 0, lo: 0, hi: .25 } };
function fly(p, first, died, seen, inner, count = N) {
  let angle = 0, rad = .83;
  for (let n = first; n < first + count; n++) {
    const g = route[n], f = free(n), sight = Math.min(g.delay, SIGHT / ((g.speed + (n ? route[n - 1].speed : g.speed)) / 2));
    const ticks = Math.max(0, (Math.min(g.delay, sight) - p.react * (.8 + .4 * rnd()) * (g.wave && route[n - 1].wave ? .4 : 1)) * 50);
    let best = 1e9, to = null, used = 0;
    const now = angle + g.goal;
    for (const c of f) {
      if (c[1] < p.lo * .92 || c[1] > p.hi * .92) continue;
      const need = Math.max(Math.abs(wrap(c[0] - now)) / SPIN, Math.abs(c[1] - rad) / CLIMB), cost = need + c[2] + (need > ticks ? 200 : 0);
      if (cost < best) { best = cost; to = c; used = need }
    }
    seen[n]++;
    if (!to) { died[n]++; return n - first }
    const left = Math.max(.5, 1 - Math.max(0, ticks - used) / 150);     // after 1.5 s half of a mistake is left
    const aim = to[0] + gauss() * p.miss * left + (n && moving.has(g.kind) || (g.hole && X.gates[g.gate].turn) ? gauss() * p.guess * (marks ? .6 : 1) * left : 0);
    const turn = wrap(aim - now), climb = to[1] + gauss() * p.radial * left - rad;
    if (rnd() < p.slip) { died[n]++; return n - first }          // not looking
    const before = angle;
    if (g.brick) {              // on the way: where the ship is when the bricks come (a real player would also dodge them)
      const t = Math.max(0, ticks - g.brick.before), at = angle + Math.sign(turn) * Math.min(Math.abs(turn), t * SPIN);
      const r = Math.min(.92, Math.max(0, rad + Math.sign(climb) * Math.min(Math.abs(climb), t * CLIMB)));
      bricked[0]++;
      if (B.brickHit(g.brick, r, at)) { bricked[1]++; died[n]++; return n - first }
    }
    angle = before + Math.sign(turn) * Math.min(Math.abs(turn), ticks * SPIN);
    rad = Math.min(.92, Math.max(0, rad + Math.sign(climb) * Math.min(Math.abs(climb), ticks * CLIMB)));
    if (!g.wave) { inner[0] += rad < .45; inner[1]++ }
    if (X.hit(n, rad, angle, 0)) { died[n]++; return n - first }
  }
  return count;
}
const only = process.argv[3], result = {}, text = {};
if (!only) {                    // every pilot is a process of its own
  const { spawn } = require('child_process');
  Promise.all(Object.keys(pilots).map(name => new Promise(done => {
    let out = ''; const c = spawn(process.execPath, [__filename, String(flights), name]);
    c.stdout.on('data', d => out += d); c.stderr.pipe(process.stderr); c.on('close', () => { const k = out.lastIndexOf('{"'); text[name] = out.slice(0, k); result[name] = JSON.parse(out.slice(k)); done() });
  }))).then(() => { for (const name in pilots) process.stdout.write(text[name]); judge() });
} else {
  const name = only;
  const perfect = pilots[name].miss === 0, died = Array(260).fill(0), seen = Array(260).fill(0), inner = [0, 0], far = [];
  for (let i = 0; i < (perfect ? 1 : flights); i++) far.push(fly(pilots[name], 0, died, seen, inner));
  far.sort((a, b) => a - b);
  const q = k => far[Math.min(far.length - 1, Math.floor(far.length * k))], sec = n => Math.round(route[Math.max(0, n)].t);
  result[name] = { median: q(.5), time: sec(q(.5)), inner: inner[0] / inner[1], far };
  console.log(`${name.padEnd(14)} ends at obstacle ${q(.25)} / ${q(.5)} / ${q(.75)} (quarter, half, three quarters), half after ${sec(q(.5))} s, ` +
    `${Math.round(100 * inner[0] / inner[1])} % near the middle`);
  console.log(`   hit by bricks: ${bricked[1]} of ${bricked[0]} times (${(100 * bricked[1] / Math.max(1, bricked[0])).toFixed(1)} %)`);
  if (!perfect) {               // risk of every obstacle, measured from every start so that late ones count too
    const d = Array(260).fill(0), s = Array(260).fill(0);
    for (let k = 0; k < N; k += 5) for (let i = 0; i < flights / 2; i++) fly(pilots[name], k, d, s, [0, 0], 10);
    const risk = n => 100 * d[n] / Math.max(1, s[n]);
    result[name].stages = [...Array(20).keys()].map(k => [0, 1, 2, 3, 4].reduce((a, j) => a * (1 - risk(k * 5 + j) / 100), 1));
    console.log('   survives a stage (%):', result[name].stages.map(x => Math.round(100 * x)).join(' '));
    result[name].warp = Math.max(...[...Array(N).keys()].filter(n => route[n].warp).map(risk));
    if (name === 'beginner') console.log('   risk in the warps (%):', [...Array(N).keys()].filter(n => route[n].warp).map(n => Math.round(risk(n))).join(' '));
    if (name !== 'good') console.log('   risk in the waves (%):', [...Array(N).keys()].filter(n => route[n].wave).map(n => Math.round(risk(n))).join(' '));
    if (name === 'beginner') console.log('   risk of the first ten (%):', [...Array(10).keys()].map(n => Math.round(risk(n))).join(' '));
    console.log('   hardest:', [...Array(N).keys()].sort((a, b) => risk(b) - risk(a)).slice(0, 12)
      .map(n => `${n} ${route[n].kind}${route[n].hole ? route[n].gate : ''} ${risk(n).toFixed(0)}%`).join(', '));
  }
  delete result[name].far; console.log(JSON.stringify(result[name]));
}
function judge() {
const b = result.beginner, a = result.average, mean = (x, from) => x.slice(from, from + 5).reduce((p, q) => p + q) / 5;
// whoever starts on time and flies straight to an opening meets no brick: a try from everywhere an opening is left
const blocked = [];
route.slice(0, 242).forEach((g, n) => {
  if (!g.brick) return;
  const safe = X.gates && g.hole && !X.gates[g.gate].web ? X.gates[g.gate].depth : .83;
  const k = g.brick.before, late = Math.round(g.delay * 50) - k;
  if (Math.abs(n ? g.goal - route[n - 1].goal : 0) / SPIN + 10 > late || B.brickHit(g.brick, safe, -g.goal) || [-.25, .25].some(d => B.brickHit(g.brick, safe, -g.goal + d))) blocked.push(n) });
console.log(`bricks before ${route.slice(0, 242).filter(g => g.brick).length} of 242 obstacles`);
const checks = {
  'the lane to the next opening is free of bricks': !blocked.length,
  'a flight along the wall ends soon': result['at the wall'].median < 6,
  'a flight in the middle ends soon': result['in the middle'].median < 6,
  'the first stage is easy (beginner >= 78 %)': b.stages[0] >= .78,
  'every obstacle in a warp is easy (beginner: at most 12 % risk)': b.warp <= 12,
  'on the roller coaster the middle is never safe twice running': route.slice(0, 240).every((g, n) => !g.coaster || !route[n + 1].coaster
    || [n, n + 1].some(k => [...Array(12).keys()].every(i => X.hit(k, 0, i * TAU / 12, 0)))) ,
  'every round is harder than the one before': [0, 5, 10].every(k => mean(b.stages, k) > mean(b.stages, k + 5)),
  'the ship is near the middle for a quarter to two thirds of the free flight': a.inner > .25 && a.inner < .67 };
let bad = 0;
for (const k in checks) { console.log(checks[k] ? 'ok    ' : 'FAILED', k); bad |= !checks[k] }
process.exit(bad);
}
