// Page, keys, sound, undo and saved progress.
(function () {
'use strict';
const $ = id => document.getElementById(id);
const store = {
  get(key, or) { try { const v = JSON.parse(localStorage.getItem('romek.' + key)); return v === null ? or : v; } catch (e) { return or; } },
  set(key, v) { try { localStorage.setItem('romek.' + key, JSON.stringify(v)); } catch (e) { /* private window */ } }
};

/* ---- sound ---- */
let audio = null, muted = store.get('muted', false);
function tone(freq, dur, type, to, delay = 0, loud = .1) {
  if (muted) return;
  const Audio = window.AudioContext || window.webkitAudioContext;
  if (!audio && Audio) audio = new Audio();
  if (!audio) return;
  if (audio.state === 'suspended') audio.resume();
  const t = audio.currentTime + delay, osc = audio.createOscillator(), gain = audio.createGain();
  osc.type = type;
  osc.frequency.setValueAtTime(freq, t);
  if (to) osc.frequency.exponentialRampToValueAtTime(to, t + dur);
  gain.gain.setValueAtTime(loud, t);
  gain.gain.exponentialRampToValueAtTime(.001, t + dur);
  osc.connect(gain).connect(audio.destination);
  osc.start(t);
  osc.stop(t + dur);
}
const SOUND = {
  step: () => tone(150, .05, 'triangle', 90), push: () => tone(110, .1, 'square', 65, 0, .06),
  bump: () => tone(75, .09, 'triangle', 50, 0, .16),
  unlock: () => { tone(392, .09, 'sine', 0, .06); tone(587, .14, 'sine', 0, .14); },
  die: () => tone(180, .35, 'sawtooth', 40, .12, .07), wake: () => { tone(220, .3, 'triangle', 660, .5); },
  warp: () => tone(700, .3, 'sine', 180, .1), reset: () => tone(320, .16, 'triangle', 520, .05, .05),
  flag: () => { tone(660, .1, 'triangle', 0, .1); tone(880, .16, 'triangle', 0, .2); },
  win: () => [523, 659, 784, 1047].forEach((f, i) => tone(f, .2, 'triangle', 0, .15 + i * .09))
};

/* ---- game ---- */
const { Game } = window.Rules, LEVELS = window.LEVELS;
const view = new View($('canvas'));
let level = 0, game = null, history = [], moves = 0, playing = false, bannerTimer = 0, winTimer = 0;
const solved = new Set(store.get('solved', []));

function banner(text, small, ms) {
  clearTimeout(bannerTimer);
  $('banner').textContent = text || '';
  if (small) { const s = document.createElement('small'); s.textContent = small; $('banner').append(s); }
  $('banner').classList.toggle('on', !!text);
  if (ms) bannerTimer = setTimeout(() => $('banner').classList.remove('on'), ms);
}

function status() {
  $('moves').textContent = moves + (moves === 1 ? ' move' : ' moves');
  $('btn-undo').disabled = !history.length;
}

function start(index) {
  clearTimeout(winTimer);                    // else a finished level could still jump on later
  level = Math.max(0, Math.min(LEVELS.length - 1, index));
  store.set('level', level);
  game = new Game(LEVELS[level].map);
  history = [];
  moves = 0;
  view.setGame(game, performance.now());
  const t = $('level-title'), n = document.createElement('small');
  n.textContent = (level + 1) + ' / ' + LEVELS.length;
  t.replaceChildren(n, LEVELS[level].title);
  $('level-select').value = level;
  if (playing) banner(LEVELS[level].title, '', 1300);
  status();
}

function step(dir) {
  const now = performance.now();
  if (!playing || game.won || game.player() < 0) return false;
  const before = game.save(), events = game.move(dir);
  if (!events) { view.bump(dir, now); SOUND.bump(); return false; }
  history.push({ state: before, moves });
  moves++;
  view.play(before.ent, events, dir, now);
  const has = type => events.some(e => e.type === type);
  SOUND.step();
  if (events.filter(e => e.type === 'move').length > 1) SOUND.push();
  for (const s of ['unlock', 'die', 'wake', 'warp']) if (has(s)) SOUND[s]();
  if (events.some(e => e.type === 'reset' && e.e)) SOUND.reset();
  if (events.some(e => e.type === 'flag' && e.open)) SOUND.flag();
  if (game.won) win();
  else if (game.player() < 0) banner('Romek is gone', 'Z: undo, R: restart');
  else banner('');
  status();
  return true;
}

function win() {
  SOUND.win();
  solved.add(level);
  store.set('solved', [...solved]);
  listLevels();
  const last = level === LEVELS.length - 1;
  winTimer = setTimeout(() => {
    banner(last ? 'Thanks for playing!' : 'Level complete', last ? 'You have finished the last level.' : '');
    if (!last) winTimer = setTimeout(() => start(level + 1), 1500);
  }, 450);
}

function undo() {
  const h = history.pop();
  if (!h || !playing) return;
  clearTimeout(winTimer);
  banner('');
  game.load(h.state);
  moves = h.moves;
  view.setGame(game, performance.now(), true);
  status();
}

// Restart can be undone too, as in PuzzleScript.
function restart() {
  if (!playing) return;
  const old = history, state = game.save(), count = moves;
  start(level);
  if (count) history = [...old, { state, moves: count }];
  status();
}

function listLevels() {
  $('level-select').replaceChildren(...LEVELS.map((l, i) => new Option((solved.has(i) ? '✓ ' : '') + (i + 1) + '. ' + l.title, i)));
  $('level-select').value = level;
}

/* ---- input: a held key walks on, a quick tap during a step is remembered ---- */
const KEYS = { ArrowUp: 'up', ArrowDown: 'down', ArrowLeft: 'left', ArrowRight: 'right', KeyW: 'up', KeyS: 'down', KeyA: 'left', KeyD: 'right' };
const held = [];
let tapped = null, blockedDir = null;

function press(dir) {
  if (!playing || !$('guide').hidden) return;
  if (!held.includes(dir)) held.push(dir);
  blockedDir = null;
  if (view.ready(performance.now())) { if (!step(dir)) blockedDir = dir; } else tapped = dir;
}
function release(dir) {
  const i = held.indexOf(dir);
  if (i >= 0) held.splice(i, 1);
  if (blockedDir === dir) blockedDir = null;
}
function walk(now) {
  if (!playing || !view.turn || !view.ready(now)) return;
  const dir = tapped || held[held.length - 1];
  tapped = null;
  if (dir && dir !== blockedDir && !step(dir)) blockedDir = dir;      // bump once, not all the time
}

function play() {
  playing = true;
  $('title').hidden = true;
  start(level);
}
function guide(show) { $('guide').hidden = !show; held.length = 0; }

window.addEventListener('keydown', e => {
  if (e.ctrlKey || e.metaKey || e.altKey) return;
  const dir = KEYS[e.code];
  if (dir) {
    if (e.target === $('level-select') && !playing) return;
    e.preventDefault();
    if (!e.repeat) press(dir);
    return;
  }
  if (e.code === 'Escape') { guide(false); return; }
  if (!playing) { if ((e.code === 'Space' || e.code === 'Enter') && e.target.tagName !== 'BUTTON' && e.target.tagName !== 'SELECT') play(); return; }
  if (e.code === 'KeyH' && !e.repeat) guide($('guide').hidden);
  if (!$('guide').hidden) return;
  if (e.code === 'KeyZ' || e.code === 'KeyU') undo();
  else if (e.repeat) return;
  else if (e.code === 'KeyR') restart();
  else if (e.code === 'Digit1') start(level - 1);
  else if (e.code === 'Digit2') start(level + 1);
});
window.addEventListener('keyup', e => { if (KEYS[e.code]) release(KEYS[e.code]); });
window.addEventListener('blur', () => { held.length = 0; });

for (const b of document.querySelectorAll('#touch button')) {
  const dir = b.dataset.dir;
  b.addEventListener('pointerdown', e => { e.preventDefault(); b.setPointerCapture(e.pointerId); press(dir); });
  for (const type of ['pointerup', 'pointercancel']) b.addEventListener(type, () => release(dir));
}

const on = (id, f) => $(id).addEventListener('click', e => { f(); e.currentTarget.blur(); });
on('btn-play', play);
on('btn-undo', undo);
on('btn-restart', restart);
on('btn-guide', () => guide($('guide').hidden));
on('btn-guide-close', () => guide(false));
const showMute = () => { $('btn-mute').textContent = muted ? 'Sound off' : 'Sound on'; };
on('btn-mute', () => { muted = !muted; store.set('muted', muted); showMute(); });
$('level-select').addEventListener('change', e => {
  const n = +e.target.value;
  e.target.blur();                           // the arrow keys belong to Romek
  playing = true;
  $('title').hidden = true;
  start(n);
});
window.addEventListener('resize', () => view.resize());

/* ---- go ---- */
for (const [file, use] of [['title', im => { $('title').style.backgroundImage = 'url(' + im.src + ')'; }],
  ['logo', im => { im.alt = 'Romek'; $('logo').replaceChildren(im); }]]) {
  const im = new Image();
  im.onload = () => use(im);
  im.src = 'art/' + file + '.png';
}
level = Math.max(0, Math.min(LEVELS.length - 1, store.get('level', 0)));
$('btn-play').textContent = level ? 'Continue with level ' + (level + 1) : 'Play';
showMute();
listLevels();
start(level);
window.romek = { view, start: n => { playing = true; $('title').hidden = true; start(n); }, step, undo, restart, get game() { return game; } };
loadArt().then(() => requestAnimationFrame(function loop(now) {
  walk(now);
  view.draw(now);
  requestAnimationFrame(loop);
}));
})();
