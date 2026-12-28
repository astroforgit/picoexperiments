// Drawing and animation.  The rules (rules.js) are finished at once; this file only plays the events
// of a turn.  Pictures come from art/NAME.png (see art/spec.py); a missing one is drawn from the
// 5x5 sprites of the original game.
(function (root) {
'use strict';
const { E, TARGET, FLAG, DEATH, W, H, ROOM, isPlayer, isWall, isLock, roomOf } = root.Rules;
const T = 32, SIZE = ROOM * T;
const MOVE_MS = 135, PAN_MS = 420, DIE_MS = 640, WAKE_MS = 720, WARP_MS = 480;
const WAIT_AFTER = 6000;

/* ---- pictures: name -> [frame width, frame height, frames, milliseconds per frame] ---- */
const SHEETS = {};
for (const who of ['romek', 'green']) {
  Object.assign(SHEETS, {
    [who + '_idle']: [32, 48, 8, 170], [who + '_wait']: [32, 48, 12, 190], [who + '_down']: [32, 48, 6, 80],
    [who + '_up']: [32, 48, 6, 80], [who + '_side']: [32, 48, 6, 80], [who + '_push_down']: [32, 48, 4, 70],
    [who + '_push_up']: [32, 48, 4, 70], [who + '_push_side']: [32, 48, 4, 70], [who + '_bump']: [32, 48, 4, 70],
    [who + '_win']: [32, 48, 8, 110], [who + '_die']: [32, 48, 8, DIE_MS / 8], [who + '_wake']: [32, 48, 8, WAKE_MS / 8]
  });
}
Object.assign(SHEETS, {
  romek_warp: [32, 48, 8, WARP_MS / 8], body: [32, 48, 6, 260], body_green: [32, 48, 6, 180],
  floor1: [32, 32, 8, 0], floor2: [32, 32, 8, 0], wall1: [32, 32, 16, 0], wall2: [32, 32, 16, 0],
  decor: [32, 32, 6, 0], torch: [32, 32, 6, 130], gate: [32, 32, 8, 140],
  crate_yellow: [32, 48, 6, 90], crate_green: [32, 48, 6, 90], key_yellow: [32, 32, 8, 120], key_green: [32, 32, 8, 120],
  lock_yellow: [32, 32, 6, 200], lock_green: [32, 32, 6, 200], unlock_yellow: [32, 32, 8, 55], unlock_green: [32, 32, 8, 55],
  target: [32, 32, 6, 170], target_on: [32, 32, 6, 170], flag_closed: [32, 48, 8, 180], flag_open: [32, 48, 8, 110],
  hazard: [32, 32, 8, 130], fx_reset: [32, 32, 8, 55], fx_dust: [32, 32, 6, 55], fx_spark: [32, 32, 6, 60]
});
// Sheets whose glint should rest between two runs: pause in milliseconds.
const REST = { crate_yellow: 3200, crate_green: 3200, lock_yellow: 2400, lock_green: 2400, body: 2500 };
const images = {};

function loadArt() {
  return Promise.all(Object.keys(SHEETS).map(name => new Promise(done => {
    const im = new Image();
    im.onload = () => {
      const [w, h, n] = SHEETS[name];
      if (im.width === w * n && im.height === h) images[name] = im;
      else console.warn('art/' + name + '.png is ' + im.width + 'x' + im.height + ', wanted ' + w * n + 'x' + h);
      done();
    };
    im.onerror = done;
    im.src = 'art/' + name + '.png';
  })));
}

/* ---- the original sprites, for pictures that do not exist yet ---- */
const COLOR = { b: '#111111', o: '#e6a06a', w: '#ffffff', u: '#3498db', y: '#f5d033', k: '#38220f', r: '#e74c3c',
  d: '#1a2556', D: '#3f62d8', g: '#55efc4', G: '#1b7a3e', h: '#e67e22', a: '#7f8c8d', l: '#bdc3c7', n: '#5c3a21', N: '#523319' };
const MAN = '.bbb. .ooo. wwwww .uuu. .u.u.', GREEN = '.ggg. .ggg. ggggg .ggg. .g.g.';
const KEY = '..... yyyyy y.y.y yyy.. .....', LOCK = '.yyy. yyyyy ykyyy yyyyy yyyyy', BOX = 'yyyyy y...y y...y y...y yyyyy';
const toGreen = s => s.replace(/y/g, 'g').replace(/k/g, 'G');
const OLD = { romek: MAN, green: GREEN, body: '.aaa. .lll. wwwww .aaa. .a.a.', body_green: '.aaa. .aaa. aagaa .aaa. .a.a.',
  floor1: 'nnnnn nnnnn nnnnn nnnnn nnnnN', floor2: 'nnnnn nnnnn nnnnn nnnnn Nnnnn', wall1: 'yyyky kkkkk kyyyy kkkkk yyyky',
  crate_yellow: BOX, crate_green: toGreen(BOX), key_yellow: KEY, key_green: toGreen(KEY), lock_yellow: LOCK,
  lock_green: toGreen(LOCK), target: '..... .ddd. .dDd. .ddd. .....', target_on: 'ddddd dDDDd dDDDd dDDDd ddddd',
  flag_closed: '.rrry .rrry .rrry ....y ....y', flag_open: '.yyyy .yyyy .yyyy ....y ....y', hazard: '.hhh. hhhhh h.h.h hhhhh .h.h.' };
OLD.wall2 = OLD.wall1;

class View {
  constructor(canvas) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.calm = root.matchMedia && root.matchMedia('(prefers-reduced-motion: reduce)').matches;
    this.fx = [];
    this.resize();
  }

  resize() {
    const css = this.canvas.clientWidth || SIZE;
    this.k = Math.max(1, Math.min(4, Math.ceil(css * (root.devicePixelRatio || 1) / SIZE)));
    this.canvas.width = this.canvas.height = SIZE * this.k;
  }

  /* ---- what is shown ---- */
  setGame(game, now, keepFacing) {
    this.game = game;
    this.turn = null;
    this.fx = [];
    this.openShown = game.open;
    if (!keepFacing) { this.dir = 'down'; this.steps = 0; }
    this.idleSince = now;
    this.bumpAt = -1e9;
    const p = game.player();
    this.room = p >= 0 ? roomOf(p) : (keepFacing ? this.room : 0);
    this.cam = this.room;
    this.pan = null;
    if (!keepFacing) this.dress();
  }

  // Fixed things of a level: gates in the gaps between the rooms, lamps and ornaments on the walls.
  dress() {
    const { home, floor } = this.game, wall = i => isWall(home[i]);
    this.gates = [];
    for (let y = 1; y < H - 1; y++) {
      const a = y * W + ROOM - 1, b = a + 1;
      if (!wall(a) && !wall(b)) this.gates.push(a, b);
    }
    this.decor = new Map();
    let seed = 7;
    for (let i = 0; i < home.length; i++) seed = (seed * 31 + home[i] + floor[i] * 5) % 100003;
    for (let room = 0; room < 2; room++) {
      const fronts = [];
      for (let y = 0; y < H - 1; y++) for (let x = room * ROOM; x < (room + 1) * ROOM; x++) {
        const i = y * W + x;
        if (wall(i) && !wall(i + W) && !home[i + W] && wall(i - 1) && wall(i + 1) && x % ROOM && x % ROOM < ROOM - 1) fronts.push(i);
      }
      let last = -9;
      for (let n = 0; n < fronts.length; n++) {
        if (n - last < 3) continue;
        seed = (seed * 1103 + 377) % 100003;
        if (seed % 3 === 0) continue;
        this.decor.set(fronts[n], seed % 5 < 2 ? 'torch' : [0, 1, 2, 3, 5][seed % 7 % 5]);
        last = n;
      }
    }
  }

  bump(dir, now) { this.finish(now); this.dir = dir; this.bumpAt = now; this.idleSince = now; }

  play(before, events, dir, now) {
    this.finish(now);
    const mid = before.slice(), moves = events.filter(e => e.type === 'move'), unlock = events.find(e => e.type === 'unlock');
    if (unlock) mid[unlock.at] = mid[unlock.keyAt] = 0;
    for (const m of moves) mid[m.from] = 0;
    const still = mid.slice();                 // everything that does not move
    for (const m of moves) mid[m.to] = m.e;
    this.dir = dir;
    this.steps++;
    this.bumpAt = -1e9;
    const t = this.turn = { t0: now, moves, still, mid, unlock, push: moves.length > 1 || !!unlock, cells: new Map() };
    if (moves.length > 1) {
      const last = moves[moves.length - 1];    // events run from the front of the row to the player
      if (!this.calm) this.effect('fx_dust', last.to, now + 30);
    }
    if (unlock) this.effect('unlock_' + (unlock.lock === E.GLOCK ? 'green' : 'yellow'), unlock.at, now + 60);

    // After the step: death, waking up, being sent back.  Every one hides the plain picture of its cell.
    let at = now + MOVE_MS, end = at;
    for (const e of events) {
      const who = e.e === E.GP ? 'green' : 'romek';
      if (e.type === 'die') {
        t.cells.set(e.at, { sheet: who + '_die', t0: at, before: e.e });
        end = Math.max(end, at + DIE_MS);
        at += DIE_MS * .6;
      } else if (e.type === 'leave') {
        t.cells.set(e.at, { sheet: 'romek_warp', t0: at, before: e.e });
        end = Math.max(end, at + WARP_MS);
      } else if (e.type === 'wake') {
        t.cells.set(e.at, { sheet: who + '_wake', t0: at, before: e.body, stay: true });
        end = Math.max(end, at + WAKE_MS);
        t.wakeAt = at;
      } else if (e.type === 'warp') {
        t.cells.set(e.to, { sheet: 'romek_warp', t0: at, back: true, before: 0, stay: true });
        end = Math.max(end, at + WARP_MS);
      } else if (e.type === 'reset' && e.e && !isWall(e.e)) {
        this.effect('fx_reset', e.at, at);
      } else if (e.type === 'flag') {
        t.flagAt = now + MOVE_MS;
        if (e.open) this.game.floor.forEach((f, i) => { if (f & FLAG) this.effect('fx_spark', i, now + MOVE_MS); });
      }
    }
    t.end = end;
    const p = this.game.player(), room = p >= 0 ? roomOf(p) : this.room;
    if (room !== this.room) {
      const t0 = t.wakeAt !== undefined ? t.wakeAt : now;
      this.pan = { from: this.room, to: room, t0 };
      if (t.wakeAt !== undefined) {            // first go there, then wake up
        for (const c of t.cells.values()) if (c.stay) c.t0 += PAN_MS * .7;
        t.end += PAN_MS * .7;
      }
      this.room = room;
    }
    this.idleSince = t.end;
  }

  finish() {
    if (!this.turn) return;
    this.turn = null;
    this.openShown = this.game.open;
    if (this.pan) this.pan = null;
    this.cam = this.room;
  }

  // The next step may begin (a held key walks on without a stop).
  ready(now) { return !this.turn || now >= this.turn.t0 + MOVE_MS && now >= this.turn.end - 90; }

  effect(sheet, at, t0) { this.fx.push({ sheet, at, t0 }); }

  /* ---- drawing ---- */
  frame(name, now, rest) {
    const [, , n, ms] = SHEETS[name], cycle = n * ms + (rest === undefined ? REST[name] || 0 : rest);
    return Math.min(n - 1, Math.floor(now % cycle / ms)) % n;
  }

  // Draw one frame.  x and y are the top left corner of the cell in room pixels.
  put(name, f, x, y, flip) {
    if (!images[name] && /^(romek|green)_/.test(name)) {       // not drawn yet: borrow a finished one
      const other = name.includes('_push_') ? name.replace('_push', '') : /_(wait|bump|win)$/.test(name) ? name.split('_')[0] + '_idle' : '';
      if (images[other]) { name = other; f %= SHEETS[other][2]; }
    }
    const c = this.ctx, k = this.k, im = images[name];
    const px = Math.round((x - this.camX) * k), py = Math.round(y * k);
    if (px <= -T * k || px >= SIZE * k) return;
    if (im) {
      const [w, h] = SHEETS[name];
      if (flip) {
        c.save(); c.translate(px + w * k, 0); c.scale(-1, 1);
        c.drawImage(im, f * w, 0, w, h, 0, py - (h - T) * k, w * k, h * k);
        c.restore();
      } else c.drawImage(im, f * w, 0, w, h, px, py - (h - T) * k, w * k, h * k);
      return;
    }
    const old = OLD[name] || OLD[name.split('_')[0]];
    if (!old || name.startsWith('unlock')) return;
    if (/_die$|_warp$/.test(name)) c.globalAlpha = 1 - f / 7;
    const rows = old.split(' '), s = T * k / 5, bob = /_(idle|wait)$/.test(name) && f % 8 > 3 ? k : 0;
    for (let r = 0; r < 5; r++) for (let q = 0; q < 5; q++) {
      const ch = rows[r][q];
      if (ch === '.') continue;
      c.fillStyle = COLOR[ch];
      const x0 = Math.floor(q * s), y0 = Math.floor(r * s);
      c.fillRect(px + x0, py + y0 + (r < 3 ? bob : 0), Math.ceil((q + 1) * s) - x0, Math.ceil((r + 1) * s) - y0);
    }
    c.globalAlpha = 1;
  }

  wallMask(ent, i) {
    const x = i % W, y = i / W | 0, solid = j => isWall(ent[j]) || isLock(ent[j]);
    return (y === 0 || solid(i - W) ? 1 : 0) + (x === 0 || solid(i - 1) ? 2 : 0) +
      (x === W - 1 || solid(i + 1) ? 4 : 0) + (y === H - 1 || solid(i + W) ? 8 : 0);
  }

  thing(e, i, x, y, now, ent) {
    const shift = now + i * 137;               // neighbours do not move in step
    switch (e) {
      case E.WALL1: case E.WALL2: {
        this.put(e === E.WALL1 ? 'wall1' : 'wall2', this.wallMask(ent, i), x, y);
        const d = this.decor.get(i);
        if (d === 'torch') { if (images.torch) this.put('torch', this.frame('torch', shift), x, y); }
        else if (d !== undefined && images.decor) this.put('decor', d, x, y);
        break;
      }
      case E.LOCK1: this.put('lock_yellow', this.frame('lock_yellow', shift), x, y); break;
      case E.GLOCK: this.put('lock_green', this.frame('lock_green', shift), x, y); break;
      case E.KEY1: this.put('key_yellow', this.frame('key_yellow', shift), x, y); break;
      case E.GKEY: this.put('key_green', this.frame('key_green', shift), x, y); break;
      case E.CRATE1: case E.CRATE2: this.put('crate_yellow', this.frame('crate_yellow', shift), x, y); break;
      case E.GCRATE: this.put('crate_green', this.frame('crate_green', shift), x, y); break;
      case E.DEAD1: this.put('body', this.frame('body', shift), x, y); break;
      case E.GDEAD: this.put('body_green', this.frame('body_green', shift), x, y); break;
      case E.P1: case E.P2: case E.GP: this.hero(e, x, y, now); break;
    }
  }

  hero(e, x, y, now) {
    const who = e === E.GP ? 'green_' : 'romek_', t = this.turn, d = this.dir;
    const side = d === 'left' || d === 'right' ? 'side' : d, flip = d === 'left';
    if (this.game.won && (!t || now > t.t0 + MOVE_MS)) return this.put(who + 'win', this.frame(who + 'win', now), x, y);
    if (t && now < t.t0 + MOVE_MS + 40) {
      const part = Math.min(.999, (now - t.t0) / MOVE_MS);
      const name = who + (t.push ? 'push_' : '') + side, n = SHEETS[name][2] / 2;
      return this.put(name, Math.floor((part + this.steps % 2) * n), x, y, flip);    // half a walk per cell
    }
    const bump = now - this.bumpAt;
    if (bump < 280) {
      const push = bump < 90 ? Math.sin(bump / 90 * Math.PI) * 4 : 0;
      const dx = d === 'left' ? -push : d === 'right' ? push : 0, dy = d === 'up' ? -push : d === 'down' ? push : 0;
      return this.put(who + 'bump', Math.min(3, bump / 70 | 0), x + dx, y + dy);
    }
    const idle = now - this.idleSince, wait = 12 * SHEETS[who + 'wait'][3], cycle = wait + 7000;
    if (idle > WAIT_AFTER && (idle - WAIT_AFTER) % cycle < wait) {
      return this.put(who + 'wait', Math.floor((idle - WAIT_AFTER) % cycle / SHEETS[who + 'wait'][3]), x, y);
    }
    this.put(who + 'idle', this.frame(who + 'idle', Math.max(0, idle)), x, y);
  }

  draw(now) {
    const g = this.game, c = this.ctx, t = this.turn;
    if (!g) return;
    if (t && now >= t.end && !this.pan) { this.turn = null; this.openShown = g.open; }
    if (this.pan) {
      const p = this.calm ? 1 : Math.max(0, Math.min(1, (now - this.pan.t0) / PAN_MS)), s = p * p * (3 - 2 * p);
      this.cam = this.pan.from + (this.pan.to - this.pan.from) * s;
      if (p >= 1) { this.pan = null; this.cam = this.room; }
    }
    this.camX = this.cam * SIZE;
    c.imageSmoothingEnabled = false;
    const x0 = Math.max(0, Math.floor(this.camX / T)), x1 = Math.min(W - 1, Math.ceil((this.camX + SIZE) / T));
    const open = t && t.flagAt !== undefined && now < t.flagAt ? this.openShown : g.open;
    const moving = t && now < t.t0 + MOVE_MS;
    const ent = moving ? t.still : t ? this.mix(t, now) : g.ent;
    const solid = moving ? t.mid : ent;

    for (let y = 0; y < H; y++) for (let x = x0; x <= x1; x++) {
      const i = y * W + x, X = x * T, Y = y * T, f = g.floor[i];
      if (isWall(ent[i]) && !images.wall1) continue;
      const h = (x * 37 + y * 59 + x * y * 23) % 101;      // a tile with a detail is rare
      this.put(x < ROOM ? 'floor1' : 'floor2', h < 96 ? h % 5 : 5 + h % 3, X, Y);
      if (f & TARGET) {
        const on = solid[i] >= E.CRATE1 && solid[i] <= E.GCRATE ? 'target_on' : 'target';
        this.put(on, this.frame(on, now), X, Y);
      }
      if (f & DEATH) this.put('hazard', this.frame('hazard', now + i * 311), X, Y);
    }
    for (const i of this.gates) if (images.gate) this.put('gate', this.frame('gate', now + i * 90), i % W * T, (i / W | 0) * T);

    for (let y = 0; y < H; y++) {
      for (let x = x0; x <= x1; x++) {
        const i = y * W + x, X = x * T, Y = y * T;
        if (g.floor[i] & FLAG) { const n = open ? 'flag_open' : 'flag_closed'; this.put(n, this.frame(n, now), X, Y); }
        if (ent[i]) this.thing(ent[i], i, X, Y, now, ent);
        const cell = !moving && t && t.cells.get(i);
        if (cell && now >= cell.t0) {
          const [, , n, ms] = SHEETS[cell.sheet], fr = Math.floor((now - cell.t0) / ms);
          if (fr < n) this.put(cell.sheet, cell.back ? n - 1 - fr : fr, X, Y);
        }
      }
      if (moving) {
        const part = Math.max(0, (now - t.t0) / MOVE_MS);
        for (const m of t.moves) if ((m.to / W | 0) === y) {
          const ax = m.from % W, ay = m.from / W | 0, bx = m.to % W;
          this.thing(m.e, m.from, (ax + (bx - ax) * part) * T, (ay + (y - ay) * part) * T, now, ent);
        }
        if (t.unlock && (t.unlock.at / W | 0) === y && part < .5) {
          const u = t.unlock, X = u.at % W * T, Y = y * T;
          this.thing(u.lock, u.at, X, Y, now, ent);
          this.thing(u.key, u.keyAt, u.keyAt % W * T + (X - u.keyAt % W * T) * part, (u.keyAt / W | 0) * T + (Y - (u.keyAt / W | 0) * T) * part, now, ent);
        }
      }
    }
    this.effects(now);
    this.light(now, moving ? t : null);
  }

  // After the step, while somebody dies or wakes up: the new state, but these cells play their own picture.
  mix(t, now) {
    if (!t.cells.size) return this.game.ent;
    const ent = this.game.ent.slice();
    for (const [i, cell] of t.cells) {
      const [, , n, ms] = SHEETS[cell.sheet];
      if (now < cell.t0) ent[i] = cell.before;
      else if (now < cell.t0 + n * ms) ent[i] = 0;
    }
    return ent;
  }

  effects(now) {
    const c = this.ctx, k = this.k;
    this.fx = this.fx.filter(f => now < f.t0 + SHEETS[f.sheet][2] * SHEETS[f.sheet][3]);
    for (const f of this.fx) {
      if (now < f.t0) continue;
      const n = SHEETS[f.sheet][2], fr = Math.min(n - 1, Math.floor((now - f.t0) / SHEETS[f.sheet][3]));
      const x = f.at % W * T, y = (f.at / W | 0) * T;
      if (images[f.sheet]) { this.put(f.sheet, fr, x, y); continue; }
      c.fillStyle = f.sheet === 'fx_dust' ? '#a07850' : f.sheet === 'fx_spark' ? '#ffffff' : /green/.test(f.sheet) ? COLOR.g : COLOR.y;
      const p = fr / (n - 1), r = f.sheet === 'fx_reset' ? (1 - p) * 22 : p * 20;
      for (let a = 0; a < 8; a++) {
        const s = 4 * (f.sheet === 'fx_reset' ? .5 + p / 2 : 1 - p);
        c.fillRect((x - this.camX + 16 + Math.cos(a * .785) * r - s / 2) * k, (y + 16 + Math.sin(a * .785) * r - s / 2) * k, s * k, s * k);
      }
    }
  }

  // Neutral light only: a coloured one would change what the colours mean.
  light(now, t) {
    const c = this.ctx, k = this.k, p = this.game.player();
    if (p < 0) return;
    let x = p % W * T + 16, y = (p / W | 0) * T + 12;
    const m = t && t.moves[t.moves.length - 1];
    if (m) {
      const part = Math.min(1, (now - t.t0) / MOVE_MS);
      x = (m.from % W + (m.to % W - m.from % W) * part) * T + 16;
      y = ((m.from / W | 0) + ((m.to / W | 0) - (m.from / W | 0)) * part) * T + 12;
    }
    const g = c.createRadialGradient((x - this.camX) * k, y * k, 50 * k, (x - this.camX) * k, y * k, 400 * k);
    g.addColorStop(0, 'rgba(0,0,0,0)');
    g.addColorStop(1, 'rgba(0,0,0,.28)');
    c.fillStyle = g;
    c.fillRect(0, 0, this.canvas.width, this.canvas.height);
  }
}

root.View = View;
root.loadArt = loadArt;
root.artImages = images;
})(window);
