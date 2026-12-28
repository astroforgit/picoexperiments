// node tests/solve.js LEVEL [seconds]: breadth-first search.  Prints one JSON line with the shortest
// solution and with paths that reach rare events (death, waking up, sent back, lost).
const { Game } = require('../rules.js'), LEVELS = require('../levels.js');
const level = +process.argv[2] - 1, limit = Date.now() + 1000 * (process.argv[3] || 40);
const g = new Game(LEVELS[level].map);
const key = () => Buffer.concat([g.ent, g.start]).toString('latin1');
const DIR = { U: 'up', L: 'left', D: 'down', R: 'right' };
const states = [g.save()], from = [-1], how = [''], seen = new Set([key()]), rare = {};
let solution = null, done = true;
const pathTo = n => { let p = ''; for (; n > 0; n = from[n]) p = how[n] + p; return p; };
search: for (let n = 0; n < states.length; n++) {
  if (Date.now() > limit) { done = false; break; }
  for (const d of 'ULDR') {
    g.load(states[n]);
    const events = g.move(DIR[d]);
    if (!events) continue;
    const kinds = events.map(e => e.type).filter(t => /die|wake|leave|warp|unlock|flag/.test(t)).sort().join('+')
      + (events.some(e => e.type === 'reset') ? '+reset' : '') + (g.player() < 0 ? '+lost' : '');
    if (kinds && (rare[kinds] = rare[kinds] || []).length < 12 && (rare[kinds].length < 4 || Math.random() < .05)) rare[kinds].push(pathTo(n) + d);
    if (g.won) { solution = pathTo(n) + d; break search; }
    const k = key();
    if (seen.has(k) || g.player() < 0) continue;
    seen.add(k);
    states[states.length] = g.save(); from.push(n); how.push(d);
  }
  states[n] = null;
}
console.log(JSON.stringify({ level: level + 1, title: LEVELS[level].title, states: states.length, done, solution, rare }));
