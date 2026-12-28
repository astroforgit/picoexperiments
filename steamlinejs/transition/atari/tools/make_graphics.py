#!/usr/bin/env python3
"""Packs the pictures of art/ and the maps of levels.inc into gfx.inc (tables in the program) and gfxdata.inc
(data in the free memory).  A sheet that is missing in art/ is reduced from the browser picture."""
import re, sys
from pathlib import Path
import numpy as np
from PIL import Image
HERE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(HERE / 'art'))
from spec import COLOURS, HERO, SPRITES, TILES, W, H
BIG = HERE.parent / 'art'
# free memory, first the largest; 5A00-5BFF lies below the player graphics at 5C00
HOLES = [(0xa000, 0xbfff), (0x6a00, 0x6fff), (0x5a00, 0x5bff), (0x7e80, 0x7fff), (0x4e80, 0x4fff)]
# colour numbers of GTIA mode 10 while brown Romek lives; RemapTiles swaps them for green Romek
NIBBLE = {'dark': 0, 'orange': 1, 'white': 6, 'blue': 3, 'gray': 4, 'green': 5, 'yellow': 7, 'brown': 8}
SOURCE = {'crate_yellow_on': 'crate_yellow', 'crate_green_on': 'crate_green', 'floor': 'floor1'}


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


def near(p, _):
    if not p[3]:
        return 'brown'
    return min(COLOURS, key=lambda c: sum((int(p[i]) - COLOURS[c][i]) ** 2 for i in range(3)))


def part(p, y):
    r, g, b, a = map(int, p)
    if not a or y >= 42 and r + g + b < 150:
        return None
    return 'jeans' if b > r + 30 and r + g + b > 150 else 'outline' if r + g + b < 150 else 'skin' if r > 200 and g > 110 else 'jacket'


def big(name, box_height):
    im = Image.open(BIG / (name + '.png')).convert('RGBA')
    a = np.asarray(im)
    return [a[:, i * 32:i * 32 + 32] for i in range(im.width // 32)]


def tiles():
    out, borrowed = [], []
    for name, n in TILES.items():
        own = sheet(HERE / 'art' / (name + '.png'), 6, 14, n)
        if own:
            out += [(name, i, exact(f, COLOURS)) for i, f in enumerate(own)]
            continue
        borrowed.append(name)
        src = big(SOURCE.get(name, name), 32)
        for i in range(n):
            f = src[i if n == 16 else i * len(src) // n]
            top = f.shape[0] - 32
            t = vote(f, (0, top, 32, top + 32), 6, 14, near)
            if name == 'floor':
                t = [['brown'] * 6 for _ in range(14)]
                if i:
                    t[1 + 3 * i][i] = 'dark'
            if name.endswith('_on'):
                t = [['blue' if y in (0, 13) or x in (0, 5) else c for x, c in enumerate(r)] for y, r in enumerate(t)]
            out.append((name, i, t))
    return out, borrowed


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


blocks, t_tiles, t_hero, borrowed = [], tiles(), heroes(), []
borrowed = t_tiles[1] + t_hero[1]
maps = re.findall(r"'([^']{26})'", (HERE / 'levels.inc').read_text())
assert len(maps) == 21 * 13
for l in range(21):
    blocks.append(('lev%d' % l, pack(''.join(maps[l * 13:l * 13 + 13]))))
for i, (_, _, f) in enumerate(t_hero[0]):
    planes = [plane(f, c) for c in HERO]
    blocks.append(('her%d' % i, [p[0] for p in planes] + sum((p[1] for p in planes), [])))
place, used = {}, []
tile_blocks = [('til%d' % i, [NIBBLE[a or 'brown'] * 16 + NIBBLE[b or 'brown'] for r in t for a, b in zip(r[::2], r[1::2])])
               for i, (_, _, t) in enumerate(t_tiles[0])]
free = [list(h) for h in HOLES]
data = []
for name, b in tile_blocks[::-1] + sorted(blocks, key=lambda x: -len(x[1])):
    for h in (free[1:] + free[:1] if name.startswith('til') else free):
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
    for prefix, items in (('T_', t_tiles[0]), ('H_', t_hero[0])):
        for i, (name, n, _) in enumerate(items):
            if n == 0:
                f.write('%s = %d\n' % ((prefix + name).upper(), i))
    f.write('TILE_COUNT = %d\n' % len(tile_blocks))
    for label, key, n in (('tile', 'til', len(tile_blocks)), ('hero_data', 'her', len(t_hero[0])), ('level_pack', 'lev', 21)):
        for part_, op in (('lo', 'l'), ('hi', 'h')):
            f.write('%s_%s\n' % (label, part_))
            for i in range(0, n, 8):
                f.write(' dta ' + ','.join('%s(%s%d)' % (op, key, j) for j in range(i, min(n, i + 8))) + '\n')
print('%d tiles, %d sprite frames, free: %s' % (len(tile_blocks), len(t_hero[0]),
      ', '.join('%04X-%04X' % tuple(h) for h in free if h[1] > h[0])))
if borrowed:
    print('reduced browser pictures for: ' + ' '.join(borrowed))
