// The official PuzzleScript engine as the judge.   node engine.js ENGINE_DIR < games.txt
// A line of games.txt: LEVEL PATH (LEVEL from 1, PATH of ULDR).  Answer: the board after every move, and "won".
'use strict';
const fs = require('fs'), path = require('path'), vm = require('vm');
const dir = process.argv[2];
const nothing = () => {};
const el = () => ({ style: {}, innerHTML: '', textContent: '', getContext: () => null, addEventListener: nothing });
const store = {};
const box = { console: { log: nothing, error: nothing, warn: nothing, assert: nothing }, setInterval: nothing, setTimeout: nothing, clearInterval: nothing,
  localStorage: { getItem: k => k in store ? store[k] : null, setItem: (k, v) => { store[k] = v; }, removeItem: k => delete store[k] },
  document: { URL: 'test://', body: { style: {}, classList: { contains: () => false }, addEventListener: nothing, removeEventListener: nothing }, createElement: el, getElementById: () => null, addEventListener: nothing },
  lastDownTarget: null, canvas: null, input: el(), performance };
box.window = box; box.global = box;
for (const f of ['canvasResize', 'redraw', 'forceRegenImages', 'consolePrintFromRule', 'consolePrint', 'console_print_raw', 'consoleError', 'consoleCacheDump', 'addEventListener', 'killAudioButton', 'showAudioButton', 'regenSpriteImages', 'jumpToLine', 'printLevel', 'playSound', 'levelEditorOpened']) box[f] = f === 'levelEditorOpened' ? false : nothing;
vm.createContext(box);
const files = ['storagewrapper', 'bitvec', 'level', 'languageConstants', 'globalVariables', 'debug_off', 'font', 'rng', 'riffwave', 'sfxr',
  'codemirror/stringstream', 'colorhelpers', 'colors', 'engine', 'parser', 'compiler', 'soundbar'];
box.addToDebugTimeline = nothing;
box.editor = { getValue: () => box.src };
vm.runInContext(files.map(f => fs.readFileSync(path.join(dir, f + '.js'), 'utf8')).join('\n'), box);
for (const f of ['playSound', 'redraw', 'canvasResize', 'consolePrint', 'consoleError', 'logError', 'logWarning', 'consoleCacheDump', 'consolePrintFromRule', 'tryPlayCancelSound', 'nextLevel', 'formatHomePage'])
  vm.runInContext(`${f} = function(m) { ${/Error/.test(f) ? 'fails.push(String(m));' : ''} }`, Object.assign(box, { fails: box.fails || [] }));
vm.runInContext('nextLevel = function() { winning = true; }', box);
box.src = fs.readFileSync(path.join(__dirname, '../duplicator.txt'), 'utf8');
vm.runInContext('unitTesting = true; compile(["restart"], src, "x");', box);
if (box.fails.length) { process.stderr.write(box.fails.join('\n') + '\n'); process.exit(1); }
box.play = `(function(lv, moves) {
  compile(['loadLevel', lv], src, 'x');
  const id = n => state.objects[n].id, has = (c, n) => c.get(id(n));
  const shot = () => { let s = '';
    for (let y = 0; y < level.height; y++) for (let x = 0; x < level.width; x++) {
      const c = level.getCell(x * level.height + y);
      s += has(c, 'player') ? 'P' : has(c, 'crate') ? 'C' : has(c, 'key') ? 'K' : has(c, 'enemy') ? 'E' : has(c, 'door') ? 'D' : has(c, 'gatea_closed') || has(c, 'gateb_closed') ? 'G'
        : has(c, 'holea_') || has(c, 'holeb_') ? 'o' : has(c, 'wall') || has(c, 'wall_linea') || has(c, 'wall_lineb') || has(c, 'wall_lineg') ? '#' : '.'; }
    return s; };
  const out = [];
  for (const m of moves) {
    winning = false;
    processInput({ U: 0, L: 1, D: 2, R: 3 }[m]);
    let n = 0;
    while (againing && !winning && n++ < 500) { againing = false; processInput(-1); }
    out.push(shot());
    if (winning) { out.push('won'); break; }
  }
  return out.join(' ');
})`;
const play = vm.runInContext('play = eval(play)', box);
const maps = vm.runInContext('state.levels.map((l, i) => l.message === undefined ? i : -1).filter(i => i >= 0)', box);
if (process.argv[3] === 'count') { console.log(maps.length); process.exit(0); }
for (const line of fs.readFileSync(0, 'utf8').split('\n')) if (line.trim()) {
  const [lv, moves] = line.trim().split(' ');
  console.log(line.trim() + ' ' + play(maps[lv - 1], moves));
}
