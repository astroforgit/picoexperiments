#!/usr/bin/env python3
"""Music for one POKEY with real Raster Music Tracker (RMT) instruments.

    amusic.py instruments [DONOR.rmt] [--mp3 DIR]   what every instrument of a module does
    amusic.py build SONG.py [-o DIR] [--regions 4a00-4fff,...]
                                    NAME.asm (Atari), NAME.js and pokey.js (browser), NAME-SECTION.rmt,
                                    NAME.instruments.json (captured once; then no node is needed)
    amusic.py check SONG.py [-o DIR]    the 6502 player against ASAP frame by frame, memory, time, tuning
    amusic.py mp3 SONG.py [-o DIR]      NAME-SECTION.mp3 to listen to

A song is a Python file (docs/COMPOSING.md).  build needs only Python once the instruments are
captured; the capture needs node, check also mads and py65, mp3 node and ffmpeg."""
import argparse
import importlib.util
import json
import math
import re
import struct
import subprocess
import sys
import tempfile
from pathlib import Path
HERE = Path(__file__).resolve().parent
HOME = HERE.parent
REPO = HOME.parent
ASAP = REPO / 'atari-sound/web/vendor/asap.js'
DONOR = REPO / 'steamlinejs/atari/vbxe/examples/gacek/ingame1.rmt'
FPS = 1773447 / 35568                       # PAL
FIXED = 96                                  # instead of half tones: AUDF as it is
MOST = 85                                   # frames of an instrument in the player (3 tables below 256 bytes)
N = {'c': 0, 'c#': 1, 'd': 2, 'd#': 3, 'e': 4, 'f': 5, 'f#': 6, 'g': 7, 'g#': 8, 'a': 9, 'a#': 10, 'b': 11}
FLAT = {'db': 'c#', 'eb': 'd#', 'gb': 'f#', 'ab': 'g#', 'bb': 'a#'}


# ---------------------------------------------------------------- writing music
# A voice of one line of the song is a list of ROWS rows:
#   None = go on, 'off' = silence, (k, note) = instrument k of the voice's BAND entry.
# Pure tones: note 0 = C3, 12 = C4 (262 Hz).  Bass (distortion C): 12 = C2, deep bass: 12 = C1;
# 9 = A is the lowest note of both.

def semitone(name):
    return N[FLAT.get(name.lower(), name.lower())]


def tune(text, inst=0, up=0):
    """'d5:4 a4:2 r:2' = note:length in rows, r = rest"""
    out = []
    for word in text.split():
        name, length = word.split(':')
        note = 'off' if name == 'r' else (inst, semitone(name[:-1]) + 12 * (int(name[-1]) - 3) + up)
        out += [note] + [None] * (int(length) - 1)
    return out


def chord(name):
    """'F#m' -> (6, True)"""
    m = re.fullmatch(r'([A-G][#b]?)(m?)', name)
    assert m, 'chord %r: a letter, # or b, and m for minor' % name
    return semitone(m[1]), bool(m[2])


def bars(names, shape):
    """Every chord with its part of the shape; the shape is one bar, or as long as all of them."""
    names, shape = names.split(), shape.replace(' ', '')
    for k, name in enumerate(names):
        one = shape[k * len(shape) // len(names):(k + 1) * len(shape) // len(names)] if len(shape) > 16 else shape
        yield chord(name), chord(names[(k + 1) % len(names)]), one


def chords(names, shape, major=0, minor=1, up=0, base=12):
    """Arpeggio instruments, one for major and one for minor.  x = strike, - = go on, . = silence"""
    return [{'x': (minor if m else major, root + base + up), '-': None, '.': 'off'}[c]
            for (root, m), _, one in bars(names, shape) for c in one]


def bass(names, shape, inst=0, up=0, lowest=9):
    """r root, o octave, 5 fifth, 3 third, n one half tone below the next root, - go on, . silence"""
    low = lambda s: s + 12 * (s < lowest)
    out = []
    for (root, m), (next_, _), one in bars(names, shape):
        r = low(root)
        n = low(next_) - 1
        note = {'r': r, 'o': r + 12, '5': r + 7, '3': r + (3 if m else 4), 'n': n if n >= lowest else n + 12}
        out += [{'-': None, '.': 'off'}[c] if c in '-.' else (inst, note[c] + up) for c in one]
    return out


def arp(names, order, inst=0, up=0, base=12):
    """Broken chords: 1 3 5 8 = root, third, fifth, octave, 0 = twelfth, - go on, . silence"""
    out = []
    for (root, m), _, one in bars(names, order):
        r = root + base + up
        note = {'1': r, '3': r + (3 if m else 4), '5': r + 7, '8': r + 12, '0': r + 19}
        out += [{'-': None, '.': 'off'}[c] if c in '-.' else (inst, note[c]) for c in one]
    return out


def drums(shape, names='ksht', note=12):
    """One letter per row, its place in names = instrument of the voice; - = go on"""
    return [None if c == '-' else 'off' if c == '.' else (names.index(c), note) for c in shape.replace(' ', '')]


class Section:
    """lines: [voice 1, voice 2, voice 3, voice 4] each.  speed: TV frames of a row (PAL).
    loop: number of the line to go on with after the last one, None = stop."""
    def __init__(self, name, lines, speed=6, loop=0):
        self.name, self.lines, self.speed, self.loop = name, lines, speed, loop


# ---------------------------------------------------------------- RMT modules and ASAP

SCRIPT = '''
import {ASAP} from './asap.mjs'; import fs from 'fs';
const [n, wav, ...files] = process.argv.slice(2), out = [];
for (const f of files) {
  const d = fs.readFileSync(f), a = new ASAP(), r = [];
  a.load(f, d, d.length); a.playSong(0, -1);
  if (wav != '-') { const b = new Uint8Array(2 * Math.round(44100 * n * 35568 / 1773447)); a.generate(b, b.length, 1); fs.writeFileSync(wav, b); }
  else { for (let i = 0; i < n; i++) r.push(a.frame()); out.push(r); }
}
console.log(JSON.stringify(out));
'''
FRAME = '''\tframe()
\t{
\t\tthis.#doFrame();
\t\tlet o = [], p = this.#pokeys.basePokey;
\t\tfor (let c of p.channels) o.push(c.audf, c.audc);
\t\to.push(p.audctl);
\t\treturn o;
\t}

'''


def play(modules, n, wav='-'):
    """AUDF1, AUDC1 ... AUDC4, AUDCTL of n frames for every module; or n frames of the first as raw sound."""
    with tempfile.TemporaryDirectory() as t:
        t = Path(t)
        s, at = ASAP.read_text(), '\t#doFrame()\n'
        assert s.count(at) == 1, 'another version of asap.js'
        (t / 'asap.mjs').write_text(s.replace(at, FRAME + at))
        (t / 'play.mjs').write_text(SCRIPT)
        for i, m in enumerate(modules):
            (t / f'{i}.rmt').write_bytes(m)
        r = subprocess.run(['node', 'play.mjs', str(n), str(wav)] + [f'{i}.rmt' for i in range(len(modules))],
                           cwd=t, capture_output=True, text=True)
        assert not r.returncode, r.stderr[-1500:]
        return json.loads(r.stdout)


def donor(path):
    """(bytes with Atari header, start, instrument table, number of instruments, place where the tracks began)"""
    raw = Path(path).read_bytes()
    if raw[:2] != b'\xff\xff':              # stripped module: begins with "RMT4"
        start = struct.unpack_from('<H', raw, 8)[0] - 16
        raw = b'\xff\xff' + struct.pack('<HH', start, start + len(raw) - 1) + raw
    start, end = struct.unpack_from('<HH', raw, 2)
    raw = bytearray(raw[:6 + end - start + 1])
    ins, lo, hi, _ = struct.unpack_from('<HHHH', raw, 14)
    tracks = [raw[lo - start + 6 + i] + 256 * raw[hi - start + 6 + i] for i in range(hi - lo)]
    first = min(p for p in tracks if p)
    where = [struct.unpack_from('<H', raw, ins - start + 6 + 2 * i)[0] for i in range((lo - ins) // 2)]
    assert max(where) < first, '%s: instruments behind the tracks, take another donor' % path
    return raw, start, where, lo, hi, first


def module(path, tracks, song, rows=64, speed=6, loop=0):
    """The donor's instruments with our tracks (rows: None | 'off' | (RMT instrument, note, volume))
    and song (lines of four track numbers, 255 = no track)."""
    raw, start, _, lo, hi, first = donor(path)
    at = lambda a: a - start + 6
    n = hi - lo
    if loop is None:                        # a silent line for ever
        tracks, song, loop = tracks + [['off'] + [None] * (rows - 1)], song + [[len(tracks)] * 4], len(song)
    assert len(tracks) <= n, '%d different tracks, the donor has room for %d' % (len(tracks), n)
    raw = raw[:at(first)]
    raw[at(lo):at(lo) + 2 * n] = bytes(2 * n)
    raw[9] = ord('4')
    raw[10], raw[11], raw[12] = rows & 255, speed, 1
    here = lambda: start + len(raw) - 6
    for i, t in enumerate(tracks):
        raw[at(lo) + i], raw[at(hi) + i] = here() & 255, here() >> 8
        for x in t:
            raw += bytes((62, 1) if x is None else (61, 0)) if x in (None, 'off') else struct.pack('<H', x[1] | x[2] << 6 | x[0] << 10)
        raw.append(255)
    head = here()
    for line in song:
        raw += bytes(line)
    raw += struct.pack('<BBH', 254, loop, head + 4 * loop)
    struct.pack_into('<H', raw, 20, head)
    struct.pack_into('<H', raw, 4, here() - 1)
    return bytes(raw)


def alone(path, inst, note, volume=15):
    return module(path, [[(inst, note, volume)] + [None] * 63], [[0, 255, 255, 255]])


TABLES = json.loads((HERE / 'pitch.json').read_text()) if (HERE / 'pitch.json').exists() else None


def make_tables():
    """RMT's own AUDF values: pure tones, bass and deep bass (distortion C) -> pitch.json"""
    def table(i):
        return [next(f[0] for f in r if f[1] & 15) for r in play([alone(DONOR, i, n) for n in range(61)], 6)]
    (HERE / 'pitch.json').write_text(json.dumps({'pure': table(23), 'bass': table(20), 'deep': table(43)}) + '\n')


def fit(runs, notes):
    """[kind, frames [AUDC, half tones or None = fixed AUDF, fine tune or AUDF]], or a reason why not."""
    out, low = [], 'bass'
    first = next((f for f in zip(*runs) if f[0][1] >> 4 == 12 and f[0][1] & 15), None)
    if first and all(TABLES['deep'][n] == x[0] for n, x in zip(notes, first)):
        low = 'deep'
    for f in zip(*runs):
        c = f[0][1]
        if any(x[8] for x in f):
            return 'uses AUDCTL (filter or 16 bit)'
        if any(any(x[k] & 15 for k in (3, 5, 7)) for x in f):
            return 'needs a second voice'
        if any(x[1] != c for x in f):
            return 'sounds different on other notes'
        tab = TABLES[low if c >> 4 == 12 else 'pure']
        fits = [(abs(d), abs(s), s, d) for s in range(-12, 25) for d in [f[0][0] - tab[12 + s]]
                if abs(d) < 5 and all(tab[n + s] + d == x[0] for n, x in zip(notes, f))]
        if not c & 15:
            out.append([0, None, 0])
        elif fits:
            out.append([c] + list(min(fits)[2:]))
        elif len({x[0] for x in f}) == 1:
            out.append([c, None, f[0][0]])
        else:
            return 'its pitch moves in a way the player does not know'
    return [low, out]


def capture(path, wanted, n=260):
    """{(instrument, volume): frames | reason}, every instrument struck alone in ASAP"""
    notes = (12, 19, 24, 31)
    runs = play([alone(path, i, k, v) for i, v in wanted for k in notes], n + 8)
    out = {}
    for j, key in enumerate(wanted):
        r = runs[4 * j:4 * j + 4]
        first = next((k for k, f in enumerate(r[0]) if f[1] & 15), None)
        out[key] = 'silent' if first is None else fit([x[first:first + n] for x in r], notes)
    return out


def shorten(frames, need):
    """(frames, loop place) for notes of up to need frames: a true copy if it fits into MOST frames"""
    if not any(f[0] for f in frames[-60:]):
        end = max(k for k, f in enumerate(frames) if f[0]) + 2
        frames = frames[:end]               # it fades away
        need = min(need, end)
    if need <= MOST:
        return frames[:need], need - 1, True
    for period in list(range(1, 33)):       # vibrato goes round
        for size in range(period, MOST + 1):
            if all(frames[k] == frames[size - period + (k - size) % period] for k in range(size, min(need, len(frames)))):
                return frames[:size], size - period, True
    period = next((p for p in range(1, 33) if all(frames[k][1:] == frames[k - p][1:] for k in range(MOST, min(need, len(frames))))), 1)
    return frames[:MOST], MOST - period, False


# ---------------------------------------------------------------- a song file -> data

class Song:
    def __init__(self, path, out=None):
        path = Path(path).resolve()
        sys.path[:0] = [str(HERE), str(path.parent)]
        sys.modules.setdefault('amusic', sys.modules[__name__])
        spec = importlib.util.spec_from_file_location('song_' + re.sub(r'\W', '_', path.stem), path)
        m = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(m)
        self.name = getattr(m, 'NAME', path.stem)
        self.out = Path(out).resolve() if out else path.parent
        self.out.mkdir(parents=True, exist_ok=True)
        self.donor = Path(getattr(m, 'DONOR', DONOR))
        if not self.donor.is_absolute():
            self.donor = REPO / self.donor
        self.rows, self.sections = getattr(m, 'ROWS', 64), m.SECTIONS
        self.band = [[self.member(x) for x in v] for v in m.BAND]
        assert len(self.band) == 4 and all(1 <= len(v) <= 4 for v in self.band), 'BAND: four voices with 1 to 4 instruments'
        assert 1 <= self.rows <= 128
        for s in self.sections:
            for i, line in enumerate(s.lines):
                assert len(line) == 4, '%s line %d: four voices' % (s.name, i)
                for v, r in enumerate(line):
                    assert len(r) == self.rows, '%s line %d voice %d has %d rows, not %d' % (s.name, i, v + 1, len(r), self.rows)
                    for x in r:
                        assert x is None or x == 'off' or (x[0] < len(self.band[v]) and 0 < x[1] <= 60), '%s line %d voice %d: %s' % (s.name, i, v + 1, x)
        self.used = sorted({i for v in self.band for i in v})
        self.load()

    @staticmethod
    def member(x):
        """51 or '51@10' = instrument 51 with note volume 10 (else 15)"""
        a, _, b = str(x).partition('@')
        return int(a), int(b or 15)

    def load(self):
        file = self.out / (self.name + '.instruments.json')
        key = lambda i: '%d@%d' % i
        data = json.loads(file.read_text()) if file.exists() else {}
        source = str(self.donor.relative_to(REPO)) if REPO in self.donor.parents else self.donor.name
        if data.get('source') != source or any(key(i) not in data['instruments'] for i in self.used):
            got = capture(self.donor, self.used)
            for i, f in got.items():
                assert not isinstance(f, str), 'instrument %d: %s' % (i[0], f)
            rows = ',\n  '.join('"%s": %s' % (key(i), json.dumps(got[i], separators=(',', ':'))) for i in self.used)
            file.write_text('{"source": %s,\n "instruments": {\n  %s}}\n' % (json.dumps(source), rows))
            data = json.loads(file.read_text())
        need = dict.fromkeys(self.used, 1)  # the longest note of every instrument
        for s in self.sections:
            for v in range(4):
                now, long = None, 0
                order = s.lines + (s.lines[s.loop:] if s.loop is not None else [])
                for r in (x for line in order for x in line[v]):
                    if r is not None:
                        now, long = (None if r == 'off' else self.band[v][r[0]]), 0
                    long += s.speed
                    if now:
                        need[now] = max(need[now], long)
        self.ins, self.notes = {}, []
        for i in self.used:
            kind, f = data['instruments'][key(i)]
            f, loop, true = shorten(f, need[i])
            self.ins[i] = f, loop, kind
            if not true:
                self.notes.append('instrument %d: a note of %d frames is longer than %d frames can copy; its end sounds a little different' % (i[0], need[i], MOST))

    def tracks(self, s):
        """The section with RMT numbers: different tracks and lines of track numbers"""
        found, lines = [], []
        for line in s.lines:
            lines.append([])
            for v, r in enumerate(line):
                t = [self.band[v][x[0]][:1] + (x[1],) + self.band[v][x[0]][1:] if isinstance(x, tuple) else x for x in r]
                t in found or found.append(t)
                lines[-1].append(found.index(t))
        return found, lines

    def rmt(self, s):
        return module(self.donor, *self.tracks(s), rows=self.rows, speed=s.speed, loop=s.loop)

    def data(self):
        """Everything the players need, as numbers"""
        seen, first, lines = [], [], []
        for s in self.sections:
            first.append(len(lines))
            for line in s.lines:
                lines.append([])
                for r in line:
                    b = [0 if x is None else 255 if x == 'off' else x[0] << 6 | x[1] for x in r]
                    b in seen or seen.append(b)
                    lines[-1].append(seen.index(b))
        ends = first[1:] + [len(lines)]
        assert len(lines) < 255 and len(seen) < 256
        pitch, deepest, ins = sum(((TABLES[k] + [0] * 64)[:64] for k in ('pure', 'bass', 'deep')), []), 0, []
        for i in self.used:
            f, loop, kind = self.ins[i]
            low = lambda x: {'bass': 64, 'deep': 128}[kind] if x[0] >> 4 == 12 else 0
            deepest = max([deepest] + [low(x) for x in f])
            ins.append({'loop': loop, 'c': [x[0] for x in f], 's': [FIXED if x[1] is None else x[1] + low(x) & 255 for x in f],
                        'd': [x[2] & 255 for x in f]})
        return {'rows': self.rows, 'pitch': pitch[:deepest + 61], 'ins': ins, 'patterns': seen, 'lines': lines,
                'band': [self.used.index((v + v[:1] * 4)[k]) for v in self.band for k in range(4)],
                'sections': [{'name': s.name, 'speed': s.speed, 'first': a, 'end': b, 'loop': None if s.loop is None else a + s.loop}
                             for s, a, b in zip(self.sections, first, ends)]}


def asm(song, regions=None):
    """The data for player/player.asm.  regions: free pieces of memory; else all in one piece here."""
    d = song.data()
    blocks = []                             # (bytes, text)
    def table(label, x, words=None):
        rows = [' dta ' + ','.join(map(str, x[k:k + 24])) for k in range(0, len(x), 24)]
        blocks.append((len(x), '\n'.join([label] + rows)))
    s = d['sections']
    table('mus_first', [x['first'] for x in s])
    table('mus_end', [x['end'] for x in s])
    table('mus_loop', [255 if x['loop'] is None else x['loop'] for x in s])
    table('mus_speed', [x['speed'] for x in s])
    for v in range(4):
        table('mus_l%d' % v, [x[v] for x in d['lines']])
    for ch, b in (('lo', '<'), ('hi', '>')):
        table('mus_p' + ch, ['%smus_p%d' % (b, i) for i in range(len(d['patterns']))])
        table('mus_i' + ch, ['%smus_i%d' % (b, i) for i in range(len(d['ins']))])
    table('mus_ilen', [len(x['c']) for x in d['ins']])
    table('mus_iloop', [x['loop'] for x in d['ins']])
    table('mus_band', d['band'])
    table('mus_pitch', d['pitch'])
    for i, x in enumerate(d['ins']):
        table('mus_i%d' % i, x['c'] + x['s'] + x['d'])
    for i, x in enumerate(d['patterns']):
        table('mus_p%d' % i, x)
    out = ['; generated by makeatarimusic/tools/amusic.py from %s' % song.name, 'MUS_ROWS = %d' % d['rows']]
    out += ['MUS_%s = %d' % (re.sub(r'\W', '_', x['name']).upper(), i) for i, x in enumerate(s)]
    total = sum(n for n, _ in blocks)
    if not regions:
        return '\n'.join(out + [t for _, t in blocks]) + '\n', total
    parts = [[a, b, []] for a, b in regions]
    for n, t in sorted(blocks, key=lambda x: -x[0]):
        r = min((r for r in parts if r[1] - r[0] + 1 >= n), key=lambda r: r[1] - r[0], default=None)
        assert r, 'the regions are too small: %d bytes of music, %d free' % (total, sum(b - a + 1 for a, b in regions))
        r[0] += n
        r[2].append(t)
    for (a, b), r in zip(regions, parts):
        if r[2]:
            out += [' org $%04x                 ; up to $%04x, free to $%04x' % (a, r[0] - 1, b)] + r[2]
    return '\n'.join(out) + '\n', total


def js(song):
    return '// generated by makeatarimusic/tools/amusic.py; play it with makeatarimusic/web/pokey.js\n' \
        '(typeof window === "undefined" ? globalThis : window).ATARI_SONGS = Object.assign((typeof window === "undefined" ? globalThis : window).ATARI_SONGS || {}, {%s: %s});\n' % (
            json.dumps(song.name), json.dumps(song.data(), separators=(',', ':')))


def build(song, regions=None):
    text, size = asm(song, regions)
    (song.out / (song.name + '.asm')).write_text(text)
    (song.out / (song.name + '.js')).write_text(js(song))
    (song.out / 'pokey.js').write_text((HOME / 'web' / 'pokey.js').read_text())
    for s in song.sections:
        (song.out / ('%s-%s.rmt' % (song.name, s.name))).write_bytes(song.rmt(s))
        print('%-10s %3d lines, %.0f seconds, %s' % (s.name, len(s.lines), len(s.lines) * song.rows * s.speed / FPS,
              'then it stops' if s.loop is None else 'goes on with line %d' % s.loop))
    print('%d bytes of data for the Atari in %s' % (size, song.out / (song.name + '.asm')))
    for n in song.notes:
        print('note:', n)


# ---------------------------------------------------------------- proof

HOST = ''' opt h-
MUS_ZP = $80
 org $2000
 jmp mus_init
 jmp mus_start
 jmp mus_frame
 icl '%s'
 icl '%s'
'''


class Player:
    """player/player.asm with the song in a 6502 emulator, without any computer around it"""
    def __init__(self, song, pal=True):
        from py65.devices.mpu6502 import MPU
        with tempfile.TemporaryDirectory() as t:
            t = Path(t)
            (t / 'song.asm').write_text(asm(song)[0])
            (t / 'host.asm').write_text(HOST % (HOME / 'player' / 'player.asm', t / 'song.asm'))
            r = subprocess.run(['mads', 'host.asm', '-o:host.bin', '-t:host.lab'], cwd=t, capture_output=True, text=True)
            assert not r.returncode, r.stdout[-2000:]
            code = (t / 'host.bin').read_bytes()
            self.lab = {p[2]: int(p[1], 16) for p in (x.split() for x in (t / 'host.lab').read_text().splitlines()) if len(p) == 3 and len(p[1]) == 4}
        self.size = self.lab['MUS_FIRST'] - 0x2009
        self.mem = [0] * 65536
        self.mem[0x2000:0x2000 + len(code)] = code
        self.mem[0xd014] = 1 if pal else 15
        self.cpu, self.worst = MPU(memory=self.mem), 0
        self.call(0x2000)

    def call(self, address, a=0):
        c = self.cpu
        c.a, c.sp, c.pc = a, 0xfd, address
        self.mem[0x1fe], self.mem[0x1ff] = 0xff, 0x02
        t = c.processorCycles
        while c.pc != 0x300:
            c.step()
        return c.processorCycles - t

    def frame(self):
        self.worst = max(self.worst, self.call(0x2006))
        return self.mem[0xd200:0xd208]


def heard(f):
    """What one hears of a frame: the pitch of a silent voice does not matter"""
    return tuple((f[k], f[k + 1]) if f[k + 1] & 15 else (0, 0) for k in (0, 2, 4, 6))


def check(song):
    bad = 0
    p = Player(song)
    for number, s in enumerate(song.sections):
        n = len(s.lines) * song.rows * s.speed + 100          # over the loop
        want = [heard(f) for f in play([song.rmt(s)], n + 12)[0]]
        p.call(0x2003, number)
        got = [heard(p.frame()) for _ in range(n)]
        a, b = (next(i for i, f in enumerate(x) if any(c for _, c in f)) for x in (want, got))
        wrong = [i for i in range(n - max(a, b)) if want[a + i] != got[b + i]]
        print('%-10s %d of %d frames differ from RMT' % (s.name, len(wrong), n))
        for i in wrong[:3]:
            print('    line %d row %d: RMT %s, player %s' % (i // s.speed // song.rows, i // s.speed % song.rows, want[a + i], got[b + i]))
        bad += len(wrong) > (n // 20 if song.notes else 0)
    print('player %d bytes, at most %d cycles a frame (a PAL frame has 35568)' % (p.size, p.worst))
    q = Player(song, pal=False)             # NTSC: the same tempo
    for number, s in enumerate(song.sections):
        q.call(0x2003, number)
        k, row = 0, 20
        while k < 3000 and (q.mem[q.lab['MUS_ROW']], q.mem[q.lab['MUS_LINE']]) != (row, q.mem[q.lab['MUS_FIRST'] + number]):
            q.frame()
            k += 1
        t, w = (k - 1) / 59.92, (row - 1) * s.speed / FPS
        print('%-10s NTSC tempo %+.1f %%' % (s.name, 100 * (w / t - 1)))
        bad += abs(w / t - 1) > .02
    off = {}                                # half tones out of tune
    for s in song.sections:
        for line in s.lines:
            for v, r in enumerate(line):
                for x in r:
                    if isinstance(x, tuple):
                        ins, _, kind = song.ins[song.band[v][x[0]]]
                        f = ins[0]
                        if f[1] is not None and f[0] >> 4 in (10, 12):
                            low = f[0] >> 4 == 12
                            kind = kind if low else 'pure'
                            k = TABLES[kind][x[1]] + 1
                            hz = 1773447 / 28 / k / ((5 if k % 3 == 0 else 15) if low else 2)
                            c = 1200 * math.log2(hz / (440 * 2 ** ((x[1] + {'pure': 48, 'bass': 24, 'deep': 12}[kind] - 69) / 12)))
                            if abs(c) > 35:
                                off[kind, x[1]] = round(c)
    for n in song.notes:
        print('note:', n)
    for (kind, note), c in sorted(off.items()):
        print('note: %s %d is %+d cents out of tune' % (kind, note, c))
    return bad


def sound(song, s, more=0):
    """The section as ASAP plays it: numpy array, 44100 Hz"""
    import numpy as np
    with tempfile.NamedTemporaryFile() as t:
        play([song.rmt(s)], len(s.lines) * song.rows * s.speed + more, t.name)
        return np.frombuffer(Path(t.name).read_bytes(), np.int16) / 32768


def mp3(song):
    for s in song.sections:
        x = sound(song, s, 0 if s.loop is not None else 50)
        file = song.out / ('%s-%s.mp3' % (song.name, s.name))
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', '44100', '-ac', '1', '-i', '-', '-b:a', '96k', str(file)],
                       input=(x * 32767).astype('<i2').tobytes(), check=True)
        print('%s: %.0f seconds, loudest %.2f, average %.3f' % (file.name, len(x) / 44100, abs(x).max(), (x ** 2).mean() ** .5))


def instruments(path, folder):
    _, _, where, _, _, _ = donor(path)
    names = [(i, 15) for i, p in enumerate(where) if p]
    got = capture(path, names, 60)
    print('| No. | Kind | Volume: frames 0, 6, 12, 24, 48 | Movement | Remark |\n|---|---|---|---|---|')
    for i, v in names:
        f = got[i, v]
        if isinstance(f, str):
            print('| %d | - | | | %s |' % (i, f))
            continue
        low, f = f
        kinds = {10: 'pure', 12: low, 8: 'noise', 0: 'noise', 2: 'buzz', 4: 'buzz', 6: 'buzz'}
        loud = [x for x in f if x[0] & 15]
        kind = 'drum' if any(x[1] is None for x in loud) else '+'.join(dict.fromkeys(kinds.get(x[0] >> 4, '?') for x in loud))
        steps = list(dict.fromkeys(x[1] for x in loud if x[1] is not None))
        chord_ = {(0, 4, 7): 'major chord', (0, 3, 7): 'minor chord', (0, 12): 'octaves'}.get(tuple(sorted(steps)), '')
        move = 'fixed pitch' if kind == 'drum' else 'half tones ' + ' '.join(map(str, steps)) if len(steps) > 1 else ''
        if kind != 'drum' and any(x[2] for x in loud):
            move += (', ' if move else '') + 'vibrato'
        vol = ' '.join(str(f[min(k, len(f) - 1)][0] & 15) for k in (0, 6, 12, 24, 48))
        print('| %d | %s | %s | %s | %s |' % (i, kind, vol, move, chord_ or ('%d frames' % len([1 for x in f if x[0]]) if kind == 'drum' else '')))
        if folder:
            Path(folder).mkdir(parents=True, exist_ok=True)
            notes = [(i, k, 15) for k in ((12, 16, 19, 24) if kind not in ('bass', 'deep') else (12, 19, 24, 12))]
            m = module(path, [sum(([n] + [None] * 15 for n in notes), [])], [[0, 255, 255, 255]])
            with tempfile.NamedTemporaryFile() as t:
                play([m], 64 * 6, t.name)
                subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', '44100', '-ac', '1', '-i', t.name, str(Path(folder) / ('%02d.mp3' % i))], check=True)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('what', choices=('instruments', 'build', 'check', 'mp3', 'tables'))
    p.add_argument('file', nargs='?')
    p.add_argument('-o', '--out')
    p.add_argument('--regions', help='free memory for the data: 4a00-4fff,5a00-5fff')
    p.add_argument('--mp3', metavar='DIR', help='instruments: also a sample of each')
    a = p.parse_args()
    if a.what == 'tables':
        return make_tables()
    if a.what == 'instruments':
        return instruments(a.file or DONOR, a.mp3)
    if not a.file:
        p.error('which song?')
    song = Song(a.file, a.out)
    if a.what == 'build':
        build(song, [tuple(int(x, 16) for x in r.split('-')) for r in a.regions.split(',')] if a.regions else None)
    elif a.what == 'mp3':
        mp3(song)
    else:
        sys.exit(1 if check(song) else 0)


if __name__ == '__main__':
    main()
