#!/usr/bin/env python3
"""The music: our own disco polo song for POKEY, 125 beats a minute -> gen/music.asm.

Voice 1 lead, 2 chords, 3 bass, 4 drums (sound effects take this voice).  The
instruments come from a Raster Music Tracker module (tools/rmt.py)."""
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
ROWS, SPEED = 64, 6                         # rows of a part (4 bars), TV frames of a row (PAL)
BAND = [[51, 37, 49], [16, 21], [20], [27, 2, 8, 9]]    # RMT instruments of the voices
LEAD, PLUCK, SOFT = 0, 1, 2
N = {'c': 0, 'c#': 1, 'd': 2, 'd#': 3, 'e': 4, 'f': 5, 'f#': 6, 'g': 7, 'g#': 8, 'a': 9, 'a#': 10, 'b': 11}

# four bars each: note:length in sixteenths, r = rest
TUNES = {
    'riff': 'a5:2 e5:1 a5:1 c6:2 b5:2 a5:2 e5:2 c5:2 e5:2   f5:2 c5:1 f5:1 a5:2 g5:2 f5:4 r:2 e5:2 '
            'g5:2 d5:1 g5:1 b5:2 a5:2 g5:2 d5:2 b4:2 d5:2   e5:2 g#5:2 b5:2 g#5:2 e5:4 r:4',
    'verse1': 'a4:2 a4:2 c5:2 a4:2 e5:3 d5:1 c5:4           b4:2 c5:2 b4:2 a4:2 e4:6 r:2 '
              'd5:2 d5:2 f5:2 d5:2 a5:3 g5:1 f5:4           e5:2 f5:2 e5:2 d5:2 c5:6 r:2',
    'verse2': 'a4:2 a4:2 c5:2 a4:2 f5:3 e5:1 d5:2 c5:2      g4:2 c5:2 e5:2 c5:2 g5:6 r:2 '
              'b4:2 b4:2 d5:2 b4:2 g#5:3 f5:1 e5:2 d5:2     c5:4 b4:2 c5:2 a4:6 r:2',
    'chorus1': 'a5:3 a5:3 g5:2 a5:2 c6:4 r:2                b5:3 b5:3 a5:2 b5:2 d6:4 r:2 '
               'c6:3 b5:3 a5:2 g5:4 e5:4                    a5:6 e5:2 a5:2 b5:2 c6:4',
    'chorus2': 'd6:3 c6:3 a5:2 f5:4 a5:4                    b5:3 a5:3 g#5:2 e5:4 g#5:4 '
               'a5:3 a5:3 b5:2 c6:2 b5:2 a5:2 e5:2          a5:6 r:2 e5:2 a5:2 r:4',
}
CHORDS = {'riff': 'Am F G E', 'verse1': 'Am Am Dm Am', 'verse2': 'F C E Am', 'chorus1': 'F G C Am',
          'chorus2': 'Dm E Am Am', 'break': 'Dm Am F E'}
SONG = [    # part, lead, chords, bass, drums, half tones up
    ('riff', LEAD, 'stab', 'octave', 'start', 0), ('riff', LEAD, 'stab', 'octave', 'fill', 0),
    ('verse1', LEAD, 'stab', 'walk', 'beat', 0), ('verse2', LEAD, 'stab', 'walk', 'fill', 0),
    ('chorus1', LEAD, 'pump', 'octave', 'beat', 0), ('chorus2', LEAD, 'pump', 'octave', 'fill', 0),
    ('riff', LEAD, 'stab', 'octave', 'fill', 0),
    ('verse1', PLUCK, 'stab', 'walk', 'beat', 0), ('verse2', PLUCK, 'stab', 'walk', 'fill', 0),
    ('chorus1', LEAD, 'pump', 'octave', 'beat', 0), ('chorus2', LEAD, 'pump', 'octave', 'fill', 0),
    ('break', PLUCK, 'long', 'long', 'roll', 0),
    ('chorus1', LEAD, 'pump', 'octave', 'beat', 2), ('chorus2', LEAD, 'pump', 'octave', 'fill', 2),  # everybody!
    ('riff', SOFT, 'stab', 'octave', 'fill', 2),
]
# drums: k kick, s snare, h hat, . soft hat, - nothing
BEAT = 'k-h.s-h.k-h.s-hh'
DRUMS = {'beat': BEAT * 4, 'fill': BEAT * 3 + 'k-h.s-h.k-s.ssss', 'start': 'k-h.k-h.k-h.k-h.' * 2 + BEAT + 'k-h.s-h.k-s.ssss',
         'roll': 'k---h---k---h---' + 'k---h-h-k---h-h-' + 'k-h-k-h-k-h-k-h-' + 's-s-s-s-ssssssss'}


def root_of(chord):
    return N[chord.rstrip('m').lower()]


def lead(part, inst, up):
    if part == 'break':                     # broken chords
        out = []
        for ch in CHORDS[part].split():
            root = root_of(ch) + (24 if root_of(ch) < 8 else 12)
            third = 3 if ch.endswith('m') else 4
            out += [root + k for k in (0, third, 7, 12, 7, third, 12, 7) * 2]
        return [(inst, n + up) for n in out]
    out = []
    for word in TUNES[part].split():
        note, length = word.split(':')
        out += ['off' if note == 'r' else (inst, N[note[:-1]] + 12 * (int(note[-1]) - 3) + up)] + [None] * (int(length) - 1)
    return out


def chords(part, how, up):
    shape = {'stab': 'o-x-o-x-o-x-o-xx', 'pump': 'x-ox-ox-x-ox-oxx', 'long': 'x-------x-------'}[how]
    out = []
    for ch in CHORDS[part].split():
        x = (int(ch.endswith('m')), root_of(ch) + 12 + up)
        out += [{'o': 'off', 'x': x, '-': None}[c] for c in shape]
    return out


def bass(part, how, up):
    names, out = CHORDS[part].split(), []
    for k, ch in enumerate(names):
        root = root_of(ch)
        root += 12 if root < 9 else 0       # A is the lowest one
        next_ = root_of(names[(k + 1) % 4])
        next_ += 12 if next_ < 9 else 0
        third = 3 if ch.endswith('m') else 4
        notes = {'octave': [root, root + 12] * 8, 'long': [root] + [None] * 3 + [root] + [None] * 3}[how] if how != 'walk' else \
            [root, root + 12, root, root + 12, root + 7, root + 12, root + third, next_ - 1 if next_ > 9 and next_ != root else root + 7]
        for n in notes[:8]:
            out += [None if n is None else (0, n + up), None]
    return out


def parts():
    """The song: for every four bars the rows of the four voices, instruments as numbers in BAND."""
    for part, inst, ch, ba, dr, up in SONG:
        rows = [lead(part, inst, up), chords(part, ch, up), bass(part, ba, up),
                [None if c == '-' else ('ksh.'.index(c), 12) for c in DRUMS[dr]]]
        assert [len(r) for r in rows] == [ROWS] * 4, (part, [len(r) for r in rows])
        yield rows


def tracks():
    """The same as different tracks with RMT instrument numbers, and lines of track numbers."""
    found, lines = [], []
    for rows in parts():
        line = []
        for v, r in enumerate(rows):
            t = [(BAND[v][x[0]], x[1]) if isinstance(x, tuple) else x for x in r]
            t in found or found.append(t)
            line.append(found.index(t))
        lines.append(line)
    return found, lines


def listen(n):
    """The registers of n TV frames (PAL) of the game's title."""
    from game import Game
    g, out = Game(True, boot=False), []
    g.boot(ROOT / 'do-domu.car')
    for _ in range(n):
        g.run_frames(1)
        out.append(list(g.mem.ram[0xd200:0xd208]))
    return out


def main():
    data = json.loads((ROOT / 'music' / 'instruments.json').read_text())
    pure, low = data['pure'], data['bass']
    out = ['; generated by tools/music.py']
    row = lambda x: [' dta ' + ','.join(map(str, x[k:k + 24])) for k in range(0, len(x), 24)]
    pat, lines, seen = [], [], []
    for rows in parts():
        line = []
        for r in rows:
            b = [0 if x is None else 255 if x == 'off' else x[0] << 6 | x[1] for x in r]
            assert all(x is None or x == 'off' or 0 < x[1] < 63 for x in r)
            b in seen or seen.append(b)
            line.append(seen.index(b))
        lines.append(line)
    out += ['MUS_LINES = %d' % len(lines)]
    for v in range(4):
        out.append('mus_l%d dta ' % v + ','.join(str(x[v]) for x in lines))
    for ch, b in (('lo', '<'), ('hi', '>')):
        out.append('mus_%s dta ' % ch + ','.join('%smus_p%d' % (b, i) for i in range(len(seen))))
    for i, b in enumerate(seen):
        out += ['mus_p%d' % i] + row(b)
    used = [i for v in BAND for i in v]
    out.append('mus_band dta ' + ','.join(str(used.index((v + [v[0]] * 4)[k])) for v in BAND for k in range(4)))
    out.append('ins_len dta ' + ','.join(str(len(data['instruments'][str(i)])) for i in used))
    for ch, b in (('lo', '<'), ('hi', '>')):
        out.append('ins_%s dta ' % ch + ','.join('%sins_%d' % (b, i) for i in used))
    for i in used:                          # AUDC, half tones (128 = fixed pitch), fine tune
        f = data['instruments'][str(i)]
        assert len(f) * 3 <= 256
        off = 64 if f[0][0] >> 4 == 12 else 0        # the bass has its own pitches
        out += ['ins_%d' % i] + row([x[0] for x in f]) + row([128 if x[1] is None else x[1] + off & 255 for x in f]) + row([x[2] & 255 for x in f])
    out += ['mus_pitch'] + row((pure + [0] * 64)[:64] + low)
    (ROOT / 'gen' / 'music.asm').write_text('\n'.join(out) + '\n')


if __name__ == '__main__':
    main()
