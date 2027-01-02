"""The metasprites of banks 3 and 4 as flat lists for src/meta.asm.

Frame: window 1, window 1 flipped, window 2, window 2 flipped, then steps:
  n, n * (x + 128, 128 - y, tile, attribute)          draw n tiles
  $FE, v, lo, hi                                      continue at lo/hi unless $D2 & $3F = v
  $00                                                 end
A window is the left edge of a 16 pixel wide player; the class, in the unused bits
2-4 of the NES attribute, says where a tile lies: 0/1 left/right half of window 1, 2/3 of window 2, 4 in neither.
A tile that misses a window by one or two NES pixels (up to one of ours) moves into it: otherwise legs and body
take different players, and the clothes change their colour from step to step.
"""
from collections import Counter
from gfx import FULL

BANKS = {b: (FULL / f'gen/bank{b}.bin').read_bytes() for b in (3, 4, 7)}
GROUPS = list(BANKS[7][0x3A84:0x3A9E])
WHERE = 0xA000
SNAP = 2
NO_FIGURE = (3, 0x9BF9), (4, 0xA412), (3, 0xA412), (4, 0x9BF9)   # pointers behind the end of a group's table


def byte(b, a):
    return BANKS[b][a - 0x8000]


def word(b, a):
    return byte(b, a) | byte(b, a + 1) << 8


def signed(v):
    return v - 256 if v > 127 else v


def chunk(b, p, n, attr):
    tiles, places = word(b, p), word(b, p + 2)
    return [(signed(byte(b, places + 2 * i)), signed(byte(b, places + 2 * i + 1)), byte(b, tiles + i),
             attr if isinstance(attr, int) else byte(b, attr[0] + i)) for i in range(n)]


def program(b, p, single=False, depth=0):
    """[list of tiles | ('if', v, all that follows when $D2 differs)]"""
    assert depth < 24, f'bank {b}: the figure at ${p:04x} has no end'
    op, out = byte(b, p), []
    if op == 0:
        return out
    if op & 0x80 and op < 0xFE:
        out = [('if', (0xFF ^ op) - 1, program(b, word(b, p + 1), single, depth + 1))]
        return out + program(b, p + 3, single, depth + 1)
    if op == 0xFF:                              # a part used by several frames
        out, size = program(b, word(b, p + 1), True, depth + 1), 3
    elif op == 0xFE:
        out, size = [chunk(b, p + 4, byte(b, p + 1), (word(b, p + 2),))], 8
    else:
        out, size = [chunk(b, p + 2, op, byte(b, p + 1))], 6
    if single:
        return out
    rest = program(b, p + size, False, depth + 1)
    return follow(out, rest)


def follow(prog, rest):
    return [('if', s[1], follow(s[2], rest)) if isinstance(s, tuple) else s for s in prog] + rest


def frames():
    """group -> [program or None]"""
    tables = [(b, word(b, 0x8000 + 2 * g)) for g, b in enumerate(GROUPS)]
    out = []
    for b, t in tables:
        end, a, fr = min([x for bb, x in tables if bb == b and x > t] + [0xC000]), t, []
        while a < end:
            p = word(b, a)
            if p > a and p < 0xBFFF and p != 0x9FFF:
                end = min(end, p)
            # $9FFF and $C000 stand for no frame
            try:
                fr.append((p, program(b, p) if 0x8000 <= p < 0xC000 and p != 0x9FFF else []))
            except IndexError:
                assert (b, p) in NO_FIGURE, f'bank {b}: the figure at ${p:04x} cannot be read'
                fr.append((p, []))
            a += 2
        out.append(fr)
    return out


def tiles_of(prog):
    for s in prog:
        if isinstance(s, tuple):
            yield from tiles_of(s[2])
        else:
            yield from s


def gap(x, w):
    """How far a tile at x is from the nearer half of the window at w."""
    return min(x - w, x - w - 8, key=abs)


def windows(prog):
    """The two 16 pixel windows that hold the most tiles."""
    left, out = Counter(t[0] for t in tiles_of(prog)), []
    for _ in range(2):
        def worth(w):
            near = {x: abs(gap(x, w)) for x in left if abs(gap(x, w)) <= SNAP}
            return sum(left[x] for x in near), -sum(left[x] * d for x, d in near.items()), -abs(w + 8)
        best = max(sorted({x + d for x in left for d in (-8, 0)}), key=worth, default=0)
        out.append(best)
        for x in [x for x in left if abs(gap(x, best)) <= SNAP]:
            del left[x]
    return out


def encode(prog, at):
    wins = windows(prog)
    tail, out = [], bytearray()
    for w in wins:
        out += bytes([w + 128 & 255, -w - 9 + 128 & 255])

    def steps(prog):
        code = bytearray()
        for s in prog:
            if isinstance(s, tuple):
                code += bytes([0xFE, s[1], 0, 0])
                tail.append((code, len(code) - 2, s[2]))
            elif s:
                code.append(len(s))
                for x, y, tile, attr in s:
                    near = min((gap(x, w) for w in wins), key=abs)
                    if abs(near) <= SNAP:
                        x -= near
                    d = [x - w for w in wins]
                    cls = 0 if d[0] == 0 else 1 if d[0] == 8 else 2 if d[1] == 0 else 3 if d[1] == 8 else 4
                    assert -127 <= y <= 127
                    code += bytes([x + 128 & 255, 128 - y, tile, attr & 0xE3 | cls << 2])
        code.append(0)
        return code
    blocks, todo = [], [(None, 0, prog)]
    while todo:
        ref = todo.pop(0)
        blocks.append((ref[0], ref[1], steps(ref[2])))
        todo += tail
        tail.clear()
    place, starts = at + len(out), {}
    for ref, off, code in blocks:
        starts[id(code)] = place
        place += len(code)
    for ref, off, code in blocks:
        if ref is not None:
            ref[off], ref[off + 1] = starts[id(code)] & 255, starts[id(code)] >> 8
    return bytes(out) + b''.join(bytes(c) for _, _, c in blocks)


def build(first_bank, room):
    """-> (bank index per group, [data of a bank]); every bank starts with the 26 group pointers."""
    groups, banks, where = frames(), [], [0] * len(GROUPS)
    cur, seen = None, {}
    order = sorted(range(len(groups)), key=lambda g: -sum(len(list(tiles_of(p))) for _, p in groups[g]))
    banks = []
    for g in order:
        for n, (data, done) in enumerate(banks + [(None, None)]):
            if data is None:
                data, done = bytearray(52), {}
                banks.append((data, done))
            trial, known = bytearray(data), dict(done)
            table = len(trial)
            trial += bytes(2 * len(groups[g]))
            for i, (p, prog) in enumerate(groups[g]):
                key = GROUPS[g], p
                if key not in known:
                    known[key] = WHERE + len(trial)
                    trial += encode(prog, WHERE + len(trial))
                trial[table + 2 * i:table + 2 * i + 2] = known[key].to_bytes(2, 'little')
            if len(trial) <= room:
                trial[2 * g:2 * g + 2] = (WHERE + table).to_bytes(2, 'little')
                banks[n] = (trial, known)
                where[g] = first_bank + n
                break
        else:
            raise SystemExit(f'metasprite group {g} does not fit')
    return where, [bytes(d) for d, _ in banks]


if __name__ == '__main__':
    w, b = build(0, 0x1E00)
    print(w, [len(x) for x in b])
