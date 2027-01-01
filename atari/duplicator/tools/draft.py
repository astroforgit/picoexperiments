#!/usr/bin/env python3
"""Stand-in pictures for sheets that are missing in art/tiles.  Never overwrites a file.   python3 tools/draft.py"""
import sys
from pathlib import Path
from PIL import Image
ART = Path(__file__).resolve().parent.parent / 'art'
sys.path.insert(0, str(ART))
from spec import *
KEY = {'f': 'floor', 'b': 'black', 's': 'steel', 'a': 'amber', 'g': 'green', 'o': 'orange'}


def rows(text):
    r = text.split()
    assert len(r) == H and all(len(x) == W for x in r), (len(r), text)
    return r


def over(low, high):
    return [''.join(h if h != '.' else l for l, h in zip(a, b)) for a, b in zip(low, high)]


def wall(m):
    up, left, right, down = m & 1, m & 2, m & 4, m & 8
    g = [['s' if (x + y) & 1 else 'f' for x in range(8)] for y in range(16)]
    if m == 15:
        return [''.join('b' if y == 15 or x == 7 and y < 15 else 's' if (y == 0 or x == 0) and (x + y) % 2 == 0 else 'f' for x in range(8)) for y in range(16)]
    for y in range(16):
        for x in range(8):
            if y in (0, 1) and not up or x == 0 and not left or y == 0: g[y][x] = 's'
            if x == 7 and not right: g[y][x] = 'b' if y > 1 else 's'
    for x in range(8):                              # joints
        if down: g[15][x] = 'b'
        if up and right and left: g[8][x] = 'b'
    if right:
        for y in range(2, 15): g[y][7] = 'b'
    for x, y in ((2, 4), (3, 4), (2, 5)): g[y][x] = 's'
    if not down:
        for x in range(8):
            g[9][x] = 's'; g[10][x] = 'b'
            for y in range(11, 15): g[y][x] = 'f' if x % 4 != 3 else 'b'
            g[15][x] = 'b'
    return [''.join(r) for r in g]


F = ['f' * 8] * 16
FLOOR = [over(F, rows(t)) for t in (
    '........ ........ ........ ........ ........ ........ ........ ........ ........ ........ ........ ........ ........ ........ .......b bbbb.bbb',
    '.......b ........ .......b ........ .......b ........ .......b ........ .......b ........ .......b ........ .......b ........ .......b bbbbbbbb',
    '........ .b...b.. ........ ........ ........ ........ ........ ........ ........ ........ ........ ........ .b...b.. ........ ........ bbb.bbbb',
    '........ ........ ...b.... ..b..... ........ ........ ........ .....b.. ........ ........ ........ .b...... ........ ........ ........ bbbb.bbb')]


def cable(dirs):
    g = [['.'] * 8 for _ in range(16)]
    for y in range(16):
        for x in range(8):
            v, h = x in (3, 4), y in (7, 8)
            if 'u' in dirs and y < 9 and v or 'd' in dirs and y > 6 and v: g[y][x] = 's' if x == 3 and y % 4 else 'b'
            if 'l' in dirs and x < 5 and h or 'r' in dirs and x > 2 and h: g[y][x] = 's' if y == 7 and x % 4 else 'b'
    return [''.join(r) for r in g]


def hole(n):
    g = rows('ssssssss sffffffs sfggggfs sgffffgs sgffffgs sgffffgs sgffffgs sgffffgs sgffffgs sgffffgs sgffffgs sgffffgs sgffffgs sfggggfs sffffffs ssssssss')
    if n == 4:
        return rows('ssssssss sbbbbbbs sbssssbs sbsffsbs sbsffsbs sbsffsbs sbsffsbs sbsffsbs sbsffsbs sbsffsbs sbsffsbs sbsffsbs sbsffsbs sbssssbs sbbbbbbs ssssssss')
    g = [list(r) for r in g]
    for y in range(4, 12):
        for x in (2, 3, 4, 5):
            d = min(x - 2, 5 - x) * 2 + min(y - 4, 11 - y)
            if (d - n) % 4 == 0 or d == 5: g[y][x] = 'g'
    return [''.join(r) for r in g]


def plate(marks, c, down):
    g = [['f'] * 8 for _ in range(16)]
    for y in range(2, 14):
        for x in range(8):
            edge = y in (2, 13) or x in (0, 7)
            g[y][x] = 'b' if edge else (c if not down else 'f')
            if not edge and not down and (y == 12 or x == 6): g[y][x] = 'f' if (x + y) & 1 else c
    for x in ((3, 4) if marks == 1 else (2, 5)):
        for y in range(5, 11): g[y][x] = c if down else 'b'
    return [''.join(r) for r in g]


def gate(marks, c, opened):
    if opened:
        t = 'cc....cc cb....bc bb....bb ........ ........ ........ ........ ........ ........ ........ ........ ........ ........ cc....cc cb....bc bb....bb'
    else:
        t = 'cccccccc cbbccbbc cbcccbcc cbbccbbc cbcccbcc cccccccc bbbbbbbb cccccccc cccccccc bbbbbbbb cccccccc cbcccbcc cbbccbbc cbcccbcc cccccccc bbbbbbbb'
    g = [list(r) for r in over(F, rows(t.replace('c', c)))]
    if not opened:
        for y in range(1, 5):
            for x in range(1, 7): g[y][x] = 'b'
        for y in range(11, 14):
            for x in range(1, 7): g[y][x] = 'f' if (x + y) & 1 else c
        for x in ((3, 4) if marks == 1 else (2, 5)):
            for y in range(1, 5): g[y][x] = c
    return [''.join(r) for r in g]


def exit_(n):
    g = [list(r) for r in F]
    for k in range(2):
        for i in range(4):
            y = (k * 8 + i + 1 - n * 2) % 16
            for d in (0, 1):
                g[(y + d) % 16][3 - i] = g[(y + d) % 16][4 + i] = 'g'
    return [''.join(r) for r in g]


CRATE = '........ .aaaaaa. aaaaaaaa abbbbbba abaaaaba ababbaba abaabaaa abaabaaa ababbaba abaaaaba abbbbbba aaaaaaaa bbbbbbbb baabbaab bbbbbbbb ........'
KEYS = ['........ ........ .aaa.... ab.ba... ab..ab.. ab..aaaa ab..abab ab.babab .aaa.bab .bbb..b. ........ ........ ........ ........ ........ ........'] * 4
ENEMY = ['........ s......s gg....gg .gg..gg. ..gggg.. .gsggsg. gggggggg ggagaggg .gggggg. g.gggg.g gg.gg.gg .gg..gg. g......g g......g ........ ........',
         '........ ........ s......s gg....gg .gggggg. .gsggsg. gggggggg ggagaggg .gggggg. g.gggg.g gg.gg.gg .gg..gg. g......g g......g ........ ........',
         '........ ........ s......s gg....gg .gggggg. .ggssgg. gggggggg gggaaggg .gggggg. g.gggg.g gg.gg.gg .gg..gg. g......g g......g ........ ........',
         '........ s......s gg....gg .gg..gg. ..gggg.. .gsggsg. gggggggg ggagaggg .gggggg. g.gggg.g gg.gg.gg .gg..gg. .g....g. .g....g. ........ ........']
RUN = ['........ s......s .gg..gg. ..gggg.. .gsggsg. gggggggg ggaaaagg .gabbag. .gggggg. gg.gg.gg g..gg..g gg....g. .g....gg ......g. ........ ........'.replace('b', 'f'),
       '........ s......s gg....gg .gggggg. .gsggsg. gggggggg ggaaaagg .gabbag. .gggggg. gg.gg.gg g..gg..g .g....gg gg....g. .g...... ........ ........'.replace('b', 'f')]
DOWN = '........ ..bbbb.. .boooob. .bossob. .bobbob. .boaaob. ..bbbb.. .boooob. boossoob bobooboo bobooboa .bboobb. ..boob.. {} ........'
UP = '........ ..bbbb.. .boooob. .boooob. .boooob. .boooob. ..bbbb.. .bssssb. bobssbob bobssbob bobssbob .bboobb. ..boob.. {} ........'
SIDE = '........ ..bbbb.. .boooob. .boosss. .boobbb. .booaab. ..bbbb.. ..boob.. .bsoob.. .bsoosss .bsobaab ..boob.. ..boob.. {} ........'
LEGS = ['..b..b.. .bb..bb.', '..b..b.. .bb..b..', '..b..b.. .bb..bb.', '..b..b.. ..b..bb.']
STEP = ['..b.b... ..bbbb..', '..bbb... .bb.bb..', '..b.b... ..bbbb..', '.b...b.. .bb..bb.']
VANISH = ['........ ........ ..gggg.. .gssssg. gssssssg gsaaaasg gsaaaasg gsaaaasg gsaaaasg gsaaaasg gsaaaasg gssssssg .gssssg. ..gggg.. ........ ........',
          'g......g .g....g. ..gggg.. .g....g. g..ss..g g.saas.g g.saas.g g.saas.g g.saas.g g.saas.g g.saas.g g..ss..g .g....g. ..gggg.. .g....g. g......g',
          'g..g...g ...g..g. .g....g. ........ g..g...g ........ ..s..s.. ...ss... ...ss... ..s..s.. ........ g...g..g ........ .g....g. .g..g... g...g..g',
          'g......g ........ ........ ....g... ........ ........ ........ g......g ........ ........ ........ ...g.... ........ ........ ........ g......g']


def drafts():
    walk = lambda t, legs: [rows(t.format(l)) for l in legs]
    idle = walk(DOWN, LEGS[:1] * 4)
    for k, eyes in ((1, '.bobsob.'), (3, '.bosbob.')):
        idle[k] = idle[k][:4] + [eyes] + idle[k][5:]
    c = [[('sa'[(x + y) // 2 % 2] if (x in (3, 4) and v or y in (7, 8) and h) else '.') for x in range(8)] for v, h, y in [(v, h, y) for v, h in ((1, 0), (0, 1), (1, 1)) for y in range(16)]]
    c = [''.join(r) for r in c]
    return {
        'wall': [wall(m) for m in range(16)], 'wall_cable': [c[0:16], c[16:32], c[32:48]], 'floor': FLOOR,
        'cable': [cable(d) for d in ('ud', 'lr', 'ld', 'ul', 'ur', 'rd', 'udlr', 'lrd')], 'hole': [hole(n) for n in range(4)], 'hole_off': [hole(4)],
        'plate_a': [plate(1, 's', d) for d in (0, 1)], 'plate_b': [plate(2, 'a', d) for d in (0, 1)],
        'gate_a': [gate(1, 's', d) for d in (0, 1)], 'gate_b': [gate(2, 'a', d) for d in (0, 1)],
        'door': [rows('ssssssss saaaaaas sabbbbas sabssbas sabssbas sabssbas sabaabas sababaas sababaas sabaabas sabssbas sabssbas sabbbbas saaaaaas ssssssss bbbbbbbb')],
        'exit': [exit_(n) for n in range(4)], 'crate': [rows(CRATE)], 'key': [rows(k) for k in KEYS], 'enemy': [rows(e) for e in ENEMY],
        'enemy_run': [rows(e) for e in RUN], 'hero_down': walk(DOWN, LEGS), 'hero_up': walk(UP, LEGS), 'hero_side': walk(SIDE, STEP),
        'hero_idle': idle, 'vanish': [rows(v) for v in VANISH]}


if __name__ == '__main__':
    (ART / 'tiles').mkdir(exist_ok=True)
    for name, frames in drafts().items():
        path = ART / 'tiles' / (name + '.png')
        if path.exists():
            continue
        im = Image.new('RGBA', (len(frames) * W, H))
        for f, r in enumerate(frames):
            for y in range(H):
                for x in range(W):
                    if r[y][x] != '.':
                        im.putpixel((f * W + x, y), COLOURS[KEY[r[y][x]]] + (255,))
        im.save(path)
        print('draft', path.name)
