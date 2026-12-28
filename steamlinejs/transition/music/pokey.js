// Plays songs of tools/amusic.py in a browser: no server, no sound files, exact loops.
//   <script src="NAME.js"></script> <script src="pokey.js"></script>
//   const music = AtariMusic(ATARI_SONGS.NAME);
//   music.play(audioContext, 'section', { gain: .3 });  music.stop();  music.gain(.1);
// play may be called again at any time; the same section goes on, another one fades in.
(function (root) {
'use strict';
const CLOCK = 1773447, FRAME = 35568, FPS = CLOCK / FRAME;

// The same steps as player/player.asm (PAL): 8 registers for every TV frame of a section, once through.
// `turns` 2 = its loop part once more, for a seamless loop of notes that last over its end.
function registers(song, section, turns = 1) {
  const out = [], v = [0, 1, 2, 3].map(() => ({ ins: null, note: 0, t: 0 }));
  const line = n => {
    for (let row = 0; row < song.rows; row++) {
      v.forEach((c, k) => {
        const b = song.patterns[song.lines[n][k]][row];
        if (b === 255) c.ins = null;
        else if (b) { c.ins = song.ins[song.band[k * 4 + (b >> 6)]]; c.note = b & 63; c.t = 0; }
      });
      for (let f = 0; f < section.speed; f++) for (const c of v) {
        if (!c.ins) { out.push(0, 0); continue; }
        const i = c.ins, t = c.t, s = i.s[t];
        c.t = t + 1 < i.c.length ? t + 1 : i.loop;
        out.push(s === 96 ? i.d[t] : (song.pitch[(c.note + s) & 255] + i.d[t]) & 255, i.c[t]);
      }
    }
  };
  for (let n = section.first; n < section.end; n++) line(n);
  if (turns > 1 && section.loop !== null) for (let n = section.loop; n < section.end; n++) line(n);
  return out;
}

// POKEY's polynomial counters as strings of bits
function poly(bits, tap) {
  const n = (1 << bits) - 1, out = new Uint8Array(n);
  let x = n;
  for (let i = 0; i < n; i++) { out[i] = x & 1; x = x >> 1 | ((x ^ x >> tap) & 1) << (bits - 1); }
  return out;
}
let P4, P5, P17;

// Registers -> samples.  Every voice is a wave of steps; a sample is the average over its time.
function render(reg, rate) {
  P4 = P4 || poly(4, 1); P5 = P5 || poly(5, 2); P17 = P17 || poly(17, 5);
  const frames = reg.length / 8, per = rate / CLOCK, size = Math.round(frames * FRAME * per), out = new Float32Array(size + 2);
  const add = (from, to, level) => {              // times in clock ticks
    let a = from * per, b = to * per, i = a | 0;
    const j = b | 0;
    if (i === j) { out[i] += (b - a) * level; return; }
    out[i] += (i + 1 - a) * level;
    for (i++; i < j; i++) out[i] += level;
    if (j < out.length) out[j] += (b - j) * level;
  };
  for (let v = 0; v < 4; v++) {
    let next = 0, bit = 1;
    for (let f = 0; f < frames; f++) {
      const n = (reg[f * 8 + v * 2] + 1) * 28, c = reg[f * 8 + v * 2 + 1], vol = (c & 15) / 60, end = (f + 1) * FRAME;
      let t = f * FRAME;
      if (!vol) { if (next < end) next += Math.ceil((end - next) / n) * n; continue; }
      if (c & 16) { add(t, end, vol); continue; } // volume only
      if (next > t + n) next = t + n;
      while (next < end) {
        if (bit && next > t) add(t, next, vol);
        t = Math.max(t, next);
        if (c & 128 || P5[next % 31]) bit = c & 32 ? bit ^ 1 : c & 64 ? P4[next % 15] : P17[next % 131071];
        next += n;
      }
      if (bit && end > t) add(t, end, vol);
    }
  }
  let x0 = 0, y = 0;                              // the coupling capacitor: no constant part
  const k = 1 - 120 / rate, res = out.subarray(0, size);
  for (let i = 0; i < size; i++) { y = y * k + res[i] - x0; x0 = res[i]; res[i] = y; }
  return res;
}

function AtariMusic(song) {
  const ready = {};
  let now = null, loud = .3;
  const find = name => {
    const s = song.sections.find(x => x.name === name);
    if (!s) throw new Error('no section ' + name);
    return s;
  };
  function samples(name, rate) {
    const s = find(name), loop = s.loop !== null, line = song.rows * s.speed * FRAME / CLOCK * rate;
    // Does every voice begin anew in the first row of the loop? Then once through is enough.
    const fresh = loop && song.lines[s.loop].every(p => song.patterns[p][0]);
    const data = render(registers(song, s, fresh ? 1 : 2), rate);
    return { data, from: loop ? Math.round(((fresh ? s.loop : s.end) - s.first) * line) : 0, to: loop ? data.length : 0, loop };
  }
  function stop(fade = .15) {
    if (!now) return;
    const { source, gain, ctx } = now;
    now = null;
    gain.gain.cancelScheduledValues(ctx.currentTime);
    gain.gain.setTargetAtTime(0, ctx.currentTime, fade / 3);
    source.stop(ctx.currentTime + fade * 2);
  }
  return {
    get playing() { return now && now.name; },
    samples,
    play(ctx, name, options = {}) {
      if (options.gain !== undefined) loud = options.gain;
      if (now && now.name === name && now.ctx === ctx) return;
      stop();
      const key = name + '@' + ctx.sampleRate;
      if (!ready[key]) {
        const s = samples(name, ctx.sampleRate), b = ctx.createBuffer(1, s.data.length, ctx.sampleRate);
        b.getChannelData(0).set(s.data);
        ready[key] = { b, s };
      }
      const { b, s } = ready[key], source = ctx.createBufferSource(), gain = ctx.createGain();
      source.buffer = b;
      if (s.loop) { source.loop = true; source.loopStart = s.from / ctx.sampleRate; source.loopEnd = s.to / ctx.sampleRate; }
      gain.gain.value = loud;
      source.connect(gain).connect(ctx.destination);
      source.start();
      const me = now = { name, ctx, source, gain };
      source.onended = () => { if (now === me) now = null; };
    },
    stop,
    gain(x) { loud = x; if (now) now.gain.gain.setTargetAtTime(x, now.ctx.currentTime, .05); }
  };
}
AtariMusic.registers = registers;
AtariMusic.render = render;
AtariMusic.FPS = FPS;
root.AtariMusic = AtariMusic;
if (typeof module !== 'undefined') module.exports = AtariMusic;
})(typeof window === 'undefined' ? globalThis : window);
