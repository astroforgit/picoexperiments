#!/usr/bin/env python3
"""Packs the hero_* pictures of art/ and the maps of levels.inc into gfx.inc (tables in the program) and gfxdata.inc
(data in the free memory).  A sheet that is missing in art/ is reduced from the browser picture."""
import re, sys
from pathlib import Path
import numpy as np
from PIL import Image
HERE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(HERE / 'art'))
from spec import HERO, SPRITES, W, H
BIG = HERE.parent / 'art'
# free memory: the ends of the character sets 9-12 of the board, and below the music
HOLES = [(0x6680, 0x67ff), (0x6a80, 0x6bff), (0x6e80, 0x6fff), (0x7280, 0x73ff), (0xa000, 0xb4ff)]


def sheet(path, w, h, n):
    if path.exists():
        im = Image.open(path).convert('RGBA')
        if im.size == (w * n, h):
            a = np.asarray(im)
            return [a[:, i * w:i * w + w] for i in range(n)]
        print('%s has the wrong size, not used' % path.name)
    return None


def vote(fr, box, w, h, classify):
    """Reduce one browser frame: the most common class of every small area."""
    x0, y0, x1, y1 = box
    out = [[None] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            count = {}
            for yy in range(int(y0 + (y1 - y0) * y / h), max(int(np.ceil(y0 + (y1 - y0) * (y + 1) / h)), 1)):
                for xx in range(int(x0 + (x1 - x0) * x / w), int(np.ceil(x0 + (x1 - x0) * (x + 1) / w))):
                    c = classify(fr[yy, xx], yy)
                    count[c] = count.get(c, 0) + 1
            out[y][x] = max(count, key=count.get)
    return out


def exact(fr, colours):
    names = {v: k for k, v in colours.items()}
    return [[names[tuple(int(v) for v in p[:3])] if p[3] else None for p in row] for row in fr]


def part(p, y):
    r, g, b, a = map(int, p)
    if not a or y >= 42 and r + g + b < 150:
        return None
    return 'jeans' if b > r + 30 and r + g + b > 150 else 'outline' if r + g + b < 150 else 'skin' if r > 200 and g > 110 else 'jacket'


def big(name, box_height):
    im = Image.open(BIG / (name + '.png')).convert('RGBA')
    a = np.asarray(im)
    return [a[:, i * 32:i * 32 + 32] for i in range(im.width // 32)]


def heroes():
    out, borrowed = [], []
    for name, n in SPRITES.items():
        own = sheet(HERE / 'art' / ('hero_' + name + '.png'), W, H, n)
        if own:
            fr = [exact(f, HERO) for f in own]
        else:
            borrowed.append('hero_' + name)
            src = big('romek_' + name, 48)
            fr = [vote(src[i * len(src) // n], (2, 5, 30, 45), W, H, part) for i in range(n)]
        out += [(name, i, f) for i, f in enumerate(fr)]
        if name in ('side', 'push_side'):
            out += [(name + '_left', i, [r[::-1] for r in f]) for i, f in enumerate(fr)]
    return out, borrowed


def plane(frame, colour):
    """Twenty bytes of one player and its shift; pixels outside of its eight columns are lost."""
    cols = [sum(r[x] == colour for r in frame) for x in range(W)]
    shift = max(range(W - 7), key=lambda s: sum(cols[s:s + 8]))
    return shift, [sum((r[shift + b] == colour) << (7 - b) for b in range(8)) for r in frame]


def pack(text):
    out, i = [], 0
    while i < len(text):
        n = 1
        while i + n < len(text) and text[i + n] == text[i] and n < 127:
            n += 1
        out += [128 + n, ord(text[i])] if n > 2 else [ord(c) for c in text[i:i + n]]
        i += n
    return out


blocks, t_hero = [], heroes()
borrowed = t_hero[1]
maps = re.findall(r"'([^']{26})'", (HERE / 'levels.inc').read_text())
assert len(maps) == 21 * 13
for l in range(21):
    blocks.append(('lev%d' % l, pack(''.join(maps[l * 13:l * 13 + 13]))))
for i, (_, _, f) in enumerate(t_hero[0]):
    planes = [plane(f, c) for c in HERO]
    blocks.append(('her%d' % i, [p[0] for p in planes] + sum((p[1] for p in planes), [])))
free = [list(h) for h in HOLES]
data = []
for name, b in sorted(blocks, key=lambda x: -len(x[1])):
    for h in free:
        if h[1] - h[0] + 1 >= len(b):
            data.append((h[0], name, b))
            h[0] += len(b)
            break
    else:
        sys.exit('no room for ' + name)
with open(HERE / 'gfxdata.inc', 'w') as f:
    f.write('; made by tools/make_graphics.py\n')
    for at, name, b in sorted(data):
        f.write(' org $%04x\n%s\n' % (at, name))
        for i in range(0, len(b), 24):
            f.write(' dta ' + ','.join(map(str, b[i:i + 24])) + '\n')
with open(HERE / 'gfx.inc', 'w') as f:
    f.write('; made by tools/make_graphics.py\n')
    for prefix, items in (('H_', t_hero[0]),):
        for i, (name, n, _) in enumerate(items):
            if n == 0:
                f.write('%s = %d\n' % ((prefix + name).upper(), i))
    for label, key, n in (('hero_data', 'her', len(t_hero[0])), ('level_pack', 'lev', 21)):
        for part_, op in (('lo', 'l'), ('hi', 'h')):
            f.write('%s_%s\n' % (label, part_))
            for i in range(0, n, 8):
                f.write(' dta ' + ','.join('%s(%s%d)' % (op, key, j) for j in range(i, min(n, i + 8))) + '\n')
print('%d sprite frames, free: %s' % (len(t_hero[0]),
      ', '.join('%04X-%04X' % tuple(h) for h in free if h[1] > h[0])))
if borrowed:
    print('reduced browser pictures for: ' + ' '.join(borrowed))
