#!/usr/bin/env python3
"""The band: instruments of a real Raster Music Tracker module, and the song as
such a module.

    python3 tools/rmt.py            # write music/disco-polo.rmt (opens in RMT) and .mp3, compare it
                                    # with the player of the game, frame by frame
    python3 tools/rmt.py --capture  # read the instruments again: music/instruments.json

ASAP (../../atari-sound/web/vendor, needs node) plays the modules.  The normal
build needs only music/instruments.json."""
import json
import struct
import subprocess
import sys
import tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
DONOR = REPO / 'steamlinejs/atari/vbxe/examples/gacek/ingame1.rmt'
ASAP = REPO / 'atari-sound/web/vendor/asap.js'
FILE = ROOT / 'music' / 'instruments.json'
SONG = ROOT / 'music' / 'disco-polo.rmt'
FRAMES = 56                                 # of a long note
SCRIPT = '''
import {ASAP} from './asap.mjs'; import fs from 'fs';
const [n, wav, ...files] = process.argv.slice(2), out = [];
for (const f of files) {
  const d = fs.readFileSync(f), a = new ASAP(), r = [];
  a.load(f, d, d.length); a.playSong(0, -1);
  if (wav != '-') { const b = new Uint8Array(44100 * 2 * Math.round(n / 49.86)); a.generate(b, b.length, 1); fs.writeFileSync(wav, b); }
  else { for (let i = 0; i < n; i++) r.push(a.frame()); out.push(r); }
}
console.log(JSON.stringify(out));
'''
FRAME = '''\tframe()
\t{
\t\tthis.#doFrame();
\t\tlet o = [];
\t\tfor (let c of this.#pokeys.basePokey.channels) o.push(c.audf, c.audc);
\t\treturn o;
\t}

'''


def play(modules, n, wav='-'):
    """The registers AUDF1, AUDC1, AUDF2 ... of n TV frames for every module."""
    with tempfile.TemporaryDirectory() as t:
        t = Path(t)
        s, at = ASAP.read_text(), '\t#doFrame()\n'
        assert s.count(at) == 1
        (t / 'asap.mjs').write_text(s.replace(at, FRAME + at))
        (t / 'play.mjs').write_text(SCRIPT)
        for i, m in enumerate(modules):
            (t / f'{i}.rmt').write_bytes(m)
        r = subprocess.run(['node', 'play.mjs', str(n), wav] + [f'{i}.rmt' for i in range(len(modules))],
                           cwd=t, capture_output=True, text=True)
        assert not r.returncode, r.stderr
        return json.loads(r.stdout)


def module(tracks, song, rows, speed):
    """The donor with its instruments, but our tracks (lists of None | 'off' | (instrument, note))
    and song (lines of four track numbers)."""
    raw = DONOR.read_bytes()
    if raw[:2] != b'\xff\xff':
        raw = b'\xff\xff' + struct.pack('<HH', *(lambda a: (a, a + len(raw) - 1))(struct.unpack_from('<H', raw, 8)[0] - 16)) + raw
    start, end = struct.unpack_from('<HH', raw, 2)
    raw = bytearray(raw[:6 + end - start + 1])
    ins, lo, hi, _ = struct.unpack_from('<HHHH', raw, 14)
    at = lambda a: a - start + 6
    word = lambda i: raw[i] + 256 * raw[i + 1]
    n = hi - lo
    first = min(p for p in (raw[at(lo) + i] + 256 * raw[at(hi) + i] for i in range(n)) if p)
    assert max(word(at(ins) + 2 * i) for i in range((lo - ins) // 2)) < first, 'instruments behind the tracks'
    assert len(tracks) <= n, '%d tracks, room for %d' % (len(tracks), n)
    raw = raw[:at(first)]
    raw[at(lo):at(lo) + 2 * n] = bytes(2 * n)
    raw[10], raw[11], raw[12] = rows, speed, 1
    here = lambda: start + len(raw) - 6
    for i, t in enumerate(tracks):
        raw[at(lo) + i], raw[at(hi) + i] = here() & 255, here() >> 8
        for x in t:
            raw += bytes((62, 1) if x is None else (61, 0)) if x in (None, 'off') else struct.pack('<H', x[1] | 15 << 6 | x[0] << 10)
        raw.append(255)
    head = here()
    for line in song:
        raw += bytes(line)
    raw += struct.pack('<BBH', 254, 0, head)
    struct.pack_into('<H', raw, 20, head)
    struct.pack_into('<H', raw, 4, here() - 1)
    return bytes(raw)


def capture(numbers):
    """Every instrument as frames [AUDC, half tones, fine tune]; half tones None: a fixed AUDF."""
    def table(i):
        one = [module([[(i, note)] + [None] * 63], [(0, 255, 255, 255)], 64, 6) for note in range(61)]
        return [next(f[0] for f in r if f[1] & 15) for r in play(one, 6)]
    pure, bass = table(23), table(20)
    out = {}
    for i in numbers:
        notes = (12, 19, 24, 31)
        runs = play([module([[(i, n)] + [None] * 63], [(0, 255, 255, 255)], 64, 6) for n in notes], FRAMES + 8)
        first = next(k for k, f in enumerate(runs[0]) if f[1] & 15)
        runs = [r[first:first + FRAMES] for r in runs]
        frames = []
        for f in zip(*runs):
            c = f[0][1]
            assert all(x[1] == c for x in f)
            tab = bass if c >> 4 == 12 else pure
            fits = [(abs(d), abs(s), s, d) for s in range(-12, 25) for d in [f[0][0] - tab[12 + s]]
                    if abs(d) < 4 and all(tab[n + s] + d == x[0] for n, x in zip(notes, f))]
            if not c & 15:
                frames.append([0, None, 0])
            elif fits:
                frames.append([c, min(fits)[2], min(fits)[3]])
            else:
                assert len({x[0] for x in f}) == 1, (i, f)
                frames.append([c, None, f[0][0]])
        while len(frames) > 1 and not frames[-1][0] and not frames[-2][0]:
            frames.pop()
        out[str(i)] = frames
    return {'source': str(DONOR.relative_to(REPO)), 'pure': pure, 'bass': bass, 'instruments': out}


def main():
    import music
    if '--capture' in sys.argv:
        d = capture(sorted({i for v in music.BAND for i in v}))
        rows = ',\n  '.join('"%s": %s' % (k, json.dumps(v)) for k, v in d['instruments'].items())
        FILE.write_text('{"source": %s,\n "pure": %s,\n "bass": %s,\n "instruments": {\n  %s}}\n' % (
            *(json.dumps(d[k]) for k in ('source', 'pure', 'bass')), rows))
        print('instruments:', {k: len(v) for k, v in d['instruments'].items()})
    tracks, lines = music.tracks()
    rmt = module(tracks, lines, music.ROWS, music.SPEED)
    SONG.write_bytes(rmt)
    n = len(lines) * music.ROWS * music.SPEED
    print('%s: %d bytes, %d tracks, %.0f seconds' % (SONG.relative_to(ROOT), len(rmt), len(tracks), n / 49.86))
    with tempfile.NamedTemporaryFile(suffix='.raw') as t:
        play([rmt], n, t.name)
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', '44100', '-ac', '1', '-i', t.name,
                        '-b:a', '96k', str(SONG.with_suffix('.mp3'))], check=True)
    want = play([rmt], n + 400)[0]          # and the game, from the title on
    got = music.listen(n + 200)
    quiet = lambda f: tuple((f[k], f[k + 1]) if f[k + 1] & 15 else (0, 0) for k in (0, 2, 4, 6))
    want, got = [quiet(f) for f in want], [quiet(f) for f in got]
    a, b = (next(i for i, f in enumerate(x) if any(c for _, c in f)) for x in (want, got))
    bad = [i for i in range(n + 150) if want[a + i] != got[b + i]]
    print('frames that differ between the module and the game: %d of %d' % (len(bad), n + 150))
    for i in bad[:6]:
        print(i, i // 6 % 64, want[a + i], got[b + i])
    sys.exit(bool(bad))


if __name__ == '__main__':
    main()
