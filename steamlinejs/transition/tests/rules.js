// node tests/rules.js: replays tests/traces.json.  The boards in it were checked, step by step, against the
// official PuzzleScript engine running transition.txt.
const assert = require('assert'), { Game } = require('../rules.js'), LEVELS = require('../levels.js');
const DIR = { U: 'up', L: 'left', D: 'down', R: 'right' };
const traces = require('./traces.json');
for (const t of traces) {
  const g = new Game(LEVELS[t.level - 1].map);
  for (const c of t.path) g.move(DIR[c]);
  const board = Array.from(g.ent, e => e.toString(16)).join('').match(/.{26}/g).join('/');
  const start = Array.from(g.start).map((s, i) => s ? i + ':' + s : '').filter(Boolean).join(' ');
  assert.deepEqual([g.won, board, start], [t.won, t.board, t.start], `level ${t.level} (${t.kind}): ${t.path}`);
}
console.log('rules: ' + traces.length + ' traces good');
