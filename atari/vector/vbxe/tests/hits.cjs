// Random states for tests/test_hits.py, judged by the JavaScript of the prototype.  hits.cjs SEED COUNT
const X = require('../tools/reference.cjs');
let s = +process.argv[2]; const rnd = () => (s = (s * 1103515245 + 12345) % 2147483648) / 2147483648;
X.route(0, 250);
const out = [], T = Math.PI * 2, A = 65536 / T;
for (let i = 0; i < +process.argv[3]; i++) {
  const n = Math.floor(rnd() * 242), k = Math.floor(rnd() * 49), g = X.at(n);
  // half of them near the goal, where the edges are
  const a16 = (rnd() < .5 ? Math.floor(rnd() * 65536) : Math.round(-g.goal * A + (rnd() - .5) * 16000)) & 65535;
  const test = (d, q) => X.hit(n, .92 * Math.max(0, k + q) / 48, a16 / A + d, 0), h = test(0, 0);
  // within a degree or half a radius step of an edge the answer may differ by the rounding of the tables
  out.push([n, k, a16, +h, +[[.02, 0], [-.02, 0], [0, .5], [0, -.5]].some(e => test(...e) !== h)]);
}
console.log(JSON.stringify(out));
