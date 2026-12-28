// The rules of transition.txt without any drawing.  Works in the browser and in Node (tests/).
// Late rules run in the order of the original file; tests/compare.js checks them against the
// official PuzzleScript engine.  Purple things and the second body are in no level and left out.
(function (root) {
'use strict';
const W = 26, H = 13, ROOM = 13, N = W * H;

// What stands in a cell.  One thing at most: they all share one collision layer.
const E = { NONE: 0, WALL1: 1, WALL2: 2, LOCK1: 3, GLOCK: 4, KEY1: 5, GKEY: 6, CRATE1: 7, CRATE2: 8,
  GCRATE: 9, DEAD1: 10, GDEAD: 11, P1: 12, P2: 13, GP: 14 };
// What lies on the floor (fixed) and the start marks of the players (they move).
const TARGET = 1, FLAG = 2, DEATH = 4;
const START1 = 1, START2 = 2;

const LEGEND = {
  '#': { e: E.WALL1, home: 1 }, 'z': { e: E.WALL2, home: 1 }, 'l': { e: E.LOCK1, home: 1 },
  'j': { e: E.KEY1, home: 1 }, '*': { e: E.CRATE1, home: 1 }, '3': { e: E.DEAD1, home: 1 },
  '0': { e: E.CRATE1, home: 1, f: TARGET }, '9': { e: E.CRATE2, home: 1, f: TARGET },
  'x': { e: E.GLOCK }, 'b': { e: E.GKEY }, 'h': { e: E.GCRATE }, '&': { e: E.GCRATE, f: TARGET },
  '5': { e: E.GDEAD }, 'g': { e: E.GP }, 'p': { e: E.P1, start: START1 },
  'o': { f: TARGET }, 'a': { f: FLAG, open: true }, '%': { f: FLAG }, 'd': { f: DEATH }, '.': {}
};

const isPlayer = e => e >= E.P1;
const isWall = e => e === E.WALL1 || e === E.WALL2;
const isLock = e => e === E.LOCK1 || e === E.GLOCK;
const isKey = e => e === E.KEY1 || e === E.GKEY;
const isCrate = e => e >= E.CRATE1 && e <= E.GCRATE;
const isPushable = e => e >= E.KEY1 && e <= E.GDEAD;
const isGreen = e => e === E.GCRATE || e === E.GKEY || e === E.GDEAD;   // "gobject": blocks a start place
const FAMILY1 = [E.CRATE1, E.KEY1, E.LOCK1, E.WALL1, E.DEAD1];
const FAMILY2 = [E.CRATE2, E.WALL2];
const roomOf = i => i % W < ROOM ? 0 : 1;

// The original engine searches column by column.
const SCAN = [];
for (let x = 0; x < W; x++) for (let y = 0; y < H; y++) SCAN.push(y * W + x);
const find = test => { for (const i of SCAN) if (test(i)) return i; return -1; };

const DIRS = { up: -W, down: W, left: -1, right: 1 };

class Game {
  constructor(map) {
    this.floor = new Uint8Array(N);          // TARGET, FLAG, DEATH
    this.home = new Uint8Array(N);           // which thing returns to this cell
    this.ent = new Uint8Array(N);
    this.start = new Uint8Array(N);          // START1, START2
    this.open = false;                       // the flag
    for (let i = 0; i < N; i++) {
      const c = LEGEND[map[i / W | 0][i % W]];
      if (!c) throw new Error('unknown map character ' + map[i / W | 0][i % W]);
      this.ent[i] = c.e || 0;
      this.floor[i] = c.f || 0;
      this.home[i] = c.home ? c.e : 0;
      this.start[i] = c.start || 0;
      if (c.open) this.open = true;
    }
    this.hasTarget = this.floor.some(f => f & TARGET);
    this.won = false;
    this.lateRules([]);                      // run_rules_on_level_start
    this.won = false;
  }

  save() { return { ent: this.ent.slice(), start: this.start.slice(), open: this.open }; }
  load(s) { this.ent = s.ent.slice(); this.start = s.start.slice(); this.open = s.open; this.won = false; }
  player() { return find(i => isPlayer(this.ent[i])); }

  // One turn.  Returns null when nothing can move, else the list of events for the picture.
  move(dirName) {
    const d = DIRS[dirName], from = this.player();
    if (from < 0 || this.won) return null;
    const before = this.save(), ent = this.ent, events = [], chain = [from];
    for (;;) {
      const at = chain[chain.length - 1], to = at + d;
      if (to < 0 || to >= N || (Math.abs(d) === 1 && (to / W | 0) !== (at / W | 0))) return null;
      if (isKey(ent[at]) && isLock(ent[to])) {               // [ > key | lock ] -> [ | ]
        events.push({ type: 'unlock', at: to, lock: ent[to], keyAt: at, key: ent[at] });
        ent[to] = ent[at] = 0;
        chain.pop();
        break;
      }
      if (isPushable(ent[to])) { chain.push(to); continue; }
      if (ent[to]) return null;
      break;
    }
    for (let k = chain.length - 1; k >= 0; k--) {
      const at = chain[k];
      events.push({ type: 'move', from: at, to: at + d, e: ent[at] });
      ent[at + d] = ent[at];
      ent[at] = 0;
    }
    this.lateRules(events);
    if (isPlayer(this.ent[from]) && !this.won) {             // require_player_movement
      this.load(before);
      return null;
    }
    return events;
  }

  lateRules(events) {
    const { ent, start, floor } = this;
    const body = (e, room) => find(i => ent[i] === e && (room === undefined || roomOf(i) === room));
    const wake = (at, player, mark) => {
      events.push({ type: 'wake', at, body: ent[at], e: player });
      ent[at] = player;
      start[at] |= mark;
    };
    const dying = (...types) => find(i => floor[i] & DEATH && types.includes(ent[i]));
    const die = at => { events.push({ type: 'die', at, e: ent[at] }); ent[at] = 0; };
    const blocked = (mark, room) => find(i => start[i] & mark && isGreen(ent[i]) && (room === undefined || roomOf(i) === room));
    const player = (e, room) => find(i => ent[i] === e && roomOf(i) === room);
    let p, b, s;

    // --- the player dies and has a start mark: the mark moves to the body
    if ((p = dying(E.P1)) >= 0 && (b = body(E.DEAD1)) >= 0 && (s = find(i => start[i] & START1)) >= 0) {
      die(p); wake(b, E.P1, START1); start[s] &= ~START1;
    }
    // --- a green thing on the start place: the player goes into a body instead of going back
    if ((s = blocked(START1, 0)) >= 0 && (p = player(E.P1, 1)) >= 0 && (b = body(E.DEAD1, 1)) >= 0) {
      events.push({ type: 'leave', at: p, e: ent[p] });
      start[s] &= ~START1; ent[p] = 0; wake(b, E.P2, START2);
    }
    if ((p = player(E.P1, 1)) >= 0 && (s = blocked(START1)) >= 0 && (b = body(E.DEAD1)) >= 0) {
      events.push({ type: 'leave', at: p, e: ent[p] });
      ent[p] = 0; start[s] &= ~START1; wake(b, E.P1, START1);
    }
    if ((s = blocked(START2, 1)) >= 0 && (p = player(E.P2, 0)) >= 0 && (b = body(E.DEAD1, 0)) >= 0) {
      events.push({ type: 'leave', at: p, e: ent[p] });
      start[s] &= ~START2; ent[p] = 0; wake(b, E.P1, START1);
    }
    // --- the player dies: which body is next?  Without a body he is gone
    if ((p = dying(E.P1, E.P2, E.GP)) >= 0 && (b = body(E.DEAD1, 1)) >= 0) { die(p); wake(b, E.P2, START2); }
    for (const who of [E.P1, E.P2, E.GP]) {
      if ((p = dying(who)) >= 0 && (b = body(E.DEAD1)) >= 0) { die(p); wake(b, E.P1, START1); }
      while ((p = dying(who)) >= 0 && (b = body(E.GDEAD)) >= 0) { die(p); wake(b, E.GP, 0); }
    }
    while ((p = dying(E.P1, E.P2, E.GP)) >= 0) die(p);

    // --- the room without the player goes back to its beginning, except green things
    p = this.player();
    if (p >= 0) this.resetFamily(roomOf(p) === 1 ? FAMILY1 : FAMILY2, events);

    // --- a mortal player in the wrong room goes back to his start place
    for (let n = 0; n < 200 && (p = player(E.P1, 1)) >= 0; n++) {
      s = find(i => start[i] & START1 && !isGreen(ent[i]) && i !== p);
      if (s < 0) break;
      events.push({ type: 'warp', from: p, to: s, e: E.P1 });
      ent[p] = 0; ent[s] = E.P1;
    }
    if ((p = player(E.P1, 1)) >= 0 && blocked(START1) >= 0) { events.push({ type: 'leave', at: p, e: E.P1 }); ent[p] = 0; }
    for (let n = 0; n < 200 && (p = player(E.P2, 0)) >= 0; n++) {
      s = find(i => start[i] & START2 && i !== p);
      if (s < 0) break;
      events.push({ type: 'warp', from: p, to: s, e: E.P2 });
      ent[p] = 0; ent[s] = E.P2;
    }

    // --- targets and flag
    if (this.hasTarget) {
      const open = !floor.some((f, i) => f & TARGET && !isCrate(ent[i]));
      if (open !== this.open) events.push({ type: 'flag', open });
      this.open = open;
    }
    p = this.player();
    if (p >= 0 && this.open && floor[p] & FLAG) { this.won = true; events.push({ type: 'win', at: p }); }
  }

  resetFamily(family, events) {
    const { ent, home } = this;
    const old = ent.slice();
    for (const e of family) {
      for (let i = 0; i < N; i++) if (ent[i] === e) ent[i] = 0;
      for (let i = 0; i < N; i++) if (home[i] === e && !isGreen(ent[i])) ent[i] = e;
    }
    for (let i = 0; i < N; i++) {
      if (ent[i] !== old[i]) events.push({ type: 'reset', at: i, old: old[i], e: ent[i] });
    }
  }
}

const api = { Game, E, TARGET, FLAG, DEATH, START1, START2, W, H, ROOM, isPlayer, isWall, isLock, isKey,
  isCrate, isPushable, isGreen, roomOf };
if (typeof module === 'object') module.exports = api; else root.Rules = api;
})(this);
