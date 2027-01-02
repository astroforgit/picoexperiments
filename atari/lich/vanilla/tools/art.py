"""The pictures of the VBXE version in the colours of the stock Atari.

Everything starts from the same sources (../art-exchange, the sprite sheets in ../data):
  fields    8x16 points, 4 colours: black, the lair's dark, middle and light colour
  sprites   8x16 points with a mask; the middle colour is the lair's or the accent colour
  hero      two players, whose overlap is a third colour; the weapons likewise
  windows   32x64 points, 64 characters, two of five colours shared by the character
  screens   160x192 points, three colours of 128 for every line
"""
from functools import lru_cache
from pathlib import Path
import hashlib
import json
import os
import pickle
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parents[1]
LICH = HERE.parent
sys.path.insert(0, str(LICH / 'tools'))
import lichdata as LD
import lairs as LR

ART = LICH / 'art-exchange'
PALETTE = [tuple(int(w[i:i + 2], 16) for i in (0, 2, 4))
           for l in (HERE / 'tools/pal_colours.txt').read_text().splitlines()
           if l[:1] != '#' for w in l.split()]          # colour n * 2
PICO = [(0, 0, 0), (29, 43, 83), (126, 37, 83), (0, 135, 81), (171, 82, 54), (95, 87, 79), (194, 195, 199),
        (255, 241, 232), (255, 0, 77), (255, 163, 0), (255, 255, 39), (0, 231, 88), (41, 173, 255),
        (131, 118, 156), (255, 119, 168), (255, 204, 170)]


def lum(p):
    return .3 * p[0] + .59 * p[1] + .11 * p[2]


# ---------------------------------------------------------------- 8x8 -> 8x16
def doubled(cells):
    return [c for y in range(8) for _ in range(2) for c in cells[y * 8:y * 8 + 8]]


def tall(cells):
    """64 values -> 128: every row twice; a step of a diagonal gets its half-row corner."""
    g = [cells[y * 8:y * 8 + 8] for y in range(8)]
    at = lambda x, y: g[y][x] if 0 <= x < 8 and 0 <= y < 8 else None
    out = []
    for y in range(8):
        for half in (-1, 1):
            for x in range(8):
                p, v, o = g[y][x], at(x, y + half), at(x, y - half)
                l, r = at(x - 1, y), at(x + 1, y)
                if v is not None and v != p and v != o and (l == v) != (r == v):
                    p = v
                out.append(p)
    return out


def pack(points):
    """8x16 points of 0..3 -> 16 left and 16 right bytes."""
    def byte(x, y):
        p = points[y * 8 + x:y * 8 + x + 4]
        return p[0] << 6 | p[1] << 4 | p[2] << 2 | p[3]
    return bytes(byte(x, y) for x in (0, 4) for y in range(16))


# ---------------------------------------------------------------- the fields of a lair
#          floor  light  walls  accent
LAIR_COLOURS = [
    (0x92, 0x0c, 0x96, 0x28),   # 1 rdzokrata
    (0x50, 0x1c, 0x26, 0xc8),   # 2 grzybno
    (0x92, 0xac, 0xa6, 0x28),   # 3 topielnia
    (0x40, 0x1e, 0x16, 0x38),   # 4 kosciary
    (0x02, 0x0c, 0x06, 0x26),   # 5 zuzlowisko
    (0xc0, 0x2a, 0x24, 0xc8),   # 6 korzeniec
    (0x90, 0x9e, 0x86, 0x28),   # 7 mgliszcze
    (0xe2, 0xec, 0xe6, 0xa8),   # 8 zegarnia
    (0x50, 0x5e, 0x56, 0x1a),   # 9 zwierciadlisko
    (0x20, 0x1c, 0x34, 0xc8),   # 10 podszewka
    (0xc0, 0xdc, 0xd4, 0x28),   # 11 zapomnisko
    (0x70, 0x1c, 0x74, 0x36),   # 12 czarnodwor
]
LAIR_DIR = Path(os.environ.get('LAIRS', ART / 'vanilla/lairs'))   # floors drawn for this version; the others are converted


def drawn(floor):
    """The folder with the pictures drawn for this floor, if there is one."""
    return next(iter(p.parent for p in LAIR_DIR.glob(f'{floor}-*/tiles.png')), None)


def _drawn_colours():
    for floor in range(1, 13):
        if drawn(floor):
            col = json.loads((drawn(floor) / 'colours.json').read_text())
            LAIR_COLOURS[floor - 1] = tuple(int(col[k], 16) for k in ('dark', 'light', 'middle', 'accent'))


_drawn_colours()
FLOORS = [1, 2, 3, *range(32, 37), *range(37, 44)]
WALLS = range(48, 64)
UNDERLAY = {*range(4, 16), *range(21, 32), 46, 47, *range(64, 76), *range(80, 92)}
DECOR_CODE, DECOR_OF = 108, (54, 55, 2, 35, 39, 43)


def sheet():
    """[page][sprite] -> 64 PICO colours (0 = transparent), as in the memory of the VBXE version."""
    def cut(data, count):
        out = []
        for n in range(count):
            out.append([data[(n // 16 * 8 + y) * 64 + (n % 16 * 8 + x) // 2] >> (x & 1) * 4 & 15
                        for y in range(8) for x in range(8)])
        return out
    game = LD.load_game(None)
    of = lambda rows: [int(c, 16) for r in rows for c in r]
    empty = [0] * 64
    npcs, visitors = game['npcs'], game['visitors']
    thief = next(m for m in game['monsters'] if m.get('role') == 'thief')
    people = [of(c['sprite']) for c in npcs[:7]] + [of(npcs[8]['sprite'])]
    later = [of(c['sprite']) for c in visitors[:3]] + [of(npcs[11]['sprite'])] + [of(f) for f in thief['sprites']]
    pages = [cut((LICH / 'data/gfx.bin').read_bytes(), 256), cut((LICH / 'data/gfx2.bin').read_bytes(), 128), people, later]
    return [p + [empty] * (256 - len(p)) for p in pages]


def levels(colours, light=.25, dark=.4):
    """{colour: 0 black, 1 light, 2 middle} for the points of one thing (0 = transparent)."""
    used = [c for c in colours if c]
    if not used:
        return {}
    count = {c: used.count(c) for c in set(used)}
    order = sorted(count, key=lambda c: lum(PICO[c]))
    out = {c: 0 if lum(PICO[c]) < 75 else 1 if lum(PICO[c]) > 185 else 2 for c in order}
    share = lambda v: sum(count[c] for c in order if out[c] == v) / len(used)
    while share(0) > dark:                  # a dark thing: its lightest shadows become the middle
        out[max((c for c in order if out[c] == 0), key=lambda c: lum(PICO[c]))] = 2
    while share(2) < light:                 # a pale thing: its darker light becomes the middle
        pale = [c for c in order if out[c] == 1]
        if len(pale) < 2:
            break
        out[pale[0]] = 2
    if not share(1):
        mid = [c for c in order if out[c] == 2]
        if len(mid) > 1:
            out[mid[-1]] = 1
    return out


def sprite(cells, level):
    """64 bytes: picture and mask; a dark line above and below keeps it off the floor."""
    big = tall(cells)
    points = [(0 if not c else (0, 1, 2)[level[c]]) for c in big]
    points = [{0: 0, 1: 2, 2: 3}[p] for p in points]        # %01 dark, %10 light, %11 middle
    mask = [3 if c else 0 for c in big]
    for y in range(16):
        for x in range(8):
            if not big[y * 8 + x] and any(0 <= v < 16 and big[v * 8 + x] for v in (y - 1, y + 1)):
                mask[y * 8 + x] = 3
    return pack(points) + pack(mask)


def hero_ground(field):
    """64 bytes: a field of plain floor behind the players of the hero.  It hides what he stands on,
    which would show through the gaps of the figure; a black edge would be cut off at the field."""
    return field + pack([3] * 128)


def mirrored(data):
    def flip(b):
        return (b & 3) << 6 | (b & 12) << 2 | (b & 48) >> 2 | b >> 6
    out = bytearray()
    for at in (0, 32):
        out += bytes(map(flip, data[at + 16:at + 32])) + bytes(map(flip, data[at:at + 16]))
    return bytes(out)


def over(field, thing):
    return bytes(f & ~m & 255 | p for f, p, m in zip(field, thing[:32], thing[32:]))


def drawn_pictures(floor):
    """The pictures of a floor drawn for this version: {tile: 32 bytes}, two decorations of an upper and
    a lower sprite, {number of a tall thing's half: sprite}.  The points are used as they are."""
    colours = [(0, 0, 0)] + [PALETTE[c // 2] for c in LAIR_COLOURS[floor - 1][:3]]
    file = lambda name: Image.open(drawn(floor) / name).convert('RGBA')

    def field(im, x, y):
        return pack([colours.index(p[:3]) if p[3] else 0 for p in im.crop((x, y, x + 8, y + 16)).getdata()])

    def thing(im, x, y):
        return field(im, x, y) + pack([3 if p[3] else 0 for p in im.crop((x, y, x + 8, y + 16)).getdata()])
    tiles, decor, props = file('tiles.png'), file('decor.png'), file('props.png')
    halves = {}
    for i, (top, base) in enumerate(zip(LR.TOPS, LR.BASES)):
        halves[top], halves[base] = thing(props, i * 8, 0), thing(props, i * 8, 16)
    return ({n: field(tiles, c * 8, r * 16) for r, row in enumerate(LR.ROWS) for c, n in enumerate(row)},
            [(thing(decor, k * 8, 0), thing(decor, k * 8, 16)) for k in (0, 1)], halves)


def lair_bank(lair, pages, depth):
    """A bank: 128 fields of 32 bytes, then sprites of 64 bytes (64..67: the tops of the tall things,
    68: the floor behind the hero)."""
    lit, tiles = lair['lit'], lair['tiles']
    value = lambda n: [lum(lit[c]) if c else 0 for c in tiles[n]]
    walls = sorted(v for n in WALLS for v in value(n))
    cut = [walls[int(len(walls) * q)] for q in (.07, .26, .88)]

    def wall(n):
        return pack([(0, 1, 3, 2)[sum(v > c for c in cut)] for v in doubled(value(n))])
    ground = sorted(v for n in FLOORS for v in value(n))
    middle = ground[len(ground) // 2]
    wallish = cut[1]

    def floor(n):
        # the floor is one calm colour; only the foot of a wall and dark specks break it
        return pack([0 if v < middle * .6 else 1 if v < max(wallish, middle * 2.2) else 3 if v < cut[2] else 2 for v in doubled(value(n))])
    out = [bytes(32)] * 128
    for n in WALLS:
        out[n] = wall(n)
    for n in FLOORS:
        out[n] = floor(n)
    for n in (16, 17):
        out[n] = pack([(0, 1, 3, 2)[sum(v > c for c in cut)] for v in doubled(value(n))])
    base = pack([1] * 128)
    fields, decor, halves = drawn_pictures(depth) if drawn(depth) else ({}, [], {})
    if fields:
        out[:64] = [fields.get(n, bytes(32)) for n in range(64)]
        base = fields[1]

    def own(n):                             # colours of this lair: levels by brightness
        cells = tiles[n]
        vals = sorted(lum(lit[c]) for c in cells if c)
        if not vals:
            return bytes(64)
        a, b = vals[int(len(vals) * .25)], vals[int(len(vals) * .8)]
        kind = {c: 0 if lum(lit[c]) < a else 2 if lum(lit[c]) <= b else 1 for c in set(cells) if c}
        return sprite(cells, kind)
    same = {v: k for k, v in LR.SAME.items()}
    for n in range(128):
        if n in UNDERLAY:
            src = same.get(n, n)
            if src in LR.BASES:
                thing = halves.get(src) or own(src)
            else:
                cells = pages[0][n]
                thing = sprite(cells, levels(cells))
            out[n] = over(base, thing)
    for i, n in enumerate(DECOR_OF):
        for kind in (0, 1):
            out[DECOR_CODE + 2 * i + kind] = over(out[n], decor[kind][i > 1] if decor else own(LR.DECOR[kind * 2 + (i > 1)]))
    data = b''.join(out)
    tops = b''.join(halves.get(n) or own(n) for n in LR.TOPS)
    return (data + tops + hero_ground(base)).ljust(8192, b'\0')


# ---------------------------------------------------------------- the hero and the weapons
HERO_MENDS = {0: {(1, 1): 0, (0, 6): 3}, 1: {(0, 6): 3}, 8: {(1, 1): 0, (0, 6): 3}, 9: {(1, 1): 0},
              10: {(1, 1): 0, (0, 4): 3}, 11: {(1, 1): 0}}


def hero_cells(cells, n):
    """Frame n of the hero.  A spike on his back and the tip of his tail touch him by a corner only,
    which looks loose where points are twice as high: the spike goes, the tail is closed."""
    out = list(cells)
    for (x, y), c in HERO_MENDS.get(n, {}).items():
        out[y * 8 + x] = c
    return out


def players(cells, first, second):
    """Two players: the colours of the first, of the second, the rest in both."""
    big = tall(cells)
    out = []
    for on in (lambda c: c and c not in second, lambda c: c and c not in first):
        out.append(bytes(sum(128 >> x for x in range(8) if on(big[y * 8 + x])) for y in range(16)))
    return b''.join(out)


def players_mirrored(data):
    return bytes(int(f'{b:08b}'[::-1], 2) for b in data)


# ---------------------------------------------------------------- letters as sprites
def letters(font):
    """font: [(key, 18 points, width)] -> 128 pictures of 64 bytes, light and accent."""
    banks = []
    for ink in (2, 3):
        out = b''
        for n in range(128):
            px = font[n][1] if n < len(font) else [0] * 18
            if n == 120:                    # "..."
                px = [0] * 12 + [1, 0, 1] + [0] * 3
            points, mask = [0] * 128, [0] * 128
            for y in range(12):
                for x in range(3):
                    if px[y // 2 * 3 + x]:
                        points[(y + 1) * 8 + x] = ink
                        for dx, dy in ((0, 0), (1, 0), (0, 1), (0, -1)):
                            if 0 <= x + dx < 4:
                                mask[(y + 1 + dy) * 8 + x + dx] = 3
            out += pack(points) + pack(mask)
        banks.append(out)
    return banks


# ---------------------------------------------------------------- colour reduction
def lab(rgb):
    """Something near to how different colours look (Oklab)."""
    c = np.asarray(rgb, float) / 255
    c = np.where(c > .04045, ((c + .055) / 1.055) ** 2.4, c / 12.92)
    lms = np.cbrt(c @ np.array([[.4122, .2119, .0883], [.5363, .6807, .2817], [.0514, .1074, .6300]]))
    return lms @ np.array([[.2105, 1.9780, .0259], [.7936, -2.4286, .7828], [-.0041, .4506, -.8087]])


PAL_LAB = lab(PALETTE[:120])
WEIGHT = np.array([1.0, 1.15, 1.15])


def dist(a, b):
    d = (a[..., None, :] - b) * WEIGHT
    return (d * d).sum(-1)


def choose(points, k, fixed, weights=None, start=None):
    """k colours of the Atari for the points (Oklab) beside the fixed ones: pick, then improve."""
    weights = np.ones(len(points)) if weights is None else weights
    table = dist(points, PAL_LAB) * weights[:, None]        # points x 120
    base = np.full(len(points), np.inf)
    for f in fixed:
        base = np.minimum(base, table[:, f])
    chosen = list(start) if start else []
    while len(chosen) < k:
        now = np.minimum.reduce([base] + [table[:, c] for c in chosen])
        chosen.append(int(np.minimum(now[:, None], table).sum(0).argmin()))
    for _ in range(6):
        before = list(chosen)
        for i in range(k):
            now = np.minimum.reduce([base] + [table[:, c] for j, c in enumerate(chosen) if j != i])
            chosen[i] = int(np.minimum(now[:, None], table).sum(0).argmin())
        if chosen == before:
            break
    return chosen


# ---------------------------------------------------------------- pictures in windows
def window_picture(im):
    """32x32 -> 512 bytes of characters, 64 codes, 4 colours."""
    rgb = np.asarray(im.convert('RGB').resize((32, 64), Image.BICUBIC), float)
    rgb = np.clip((rgb - 18) * 1.12, 0, 255)               # the dark ground becomes black
    want = lab(rgb)
    pts = want.reshape(-1, 3)
    five = choose(pts, 4, [0])
    table = dist(pts, PAL_LAB).reshape(64, 32, 120)
    best = None
    for a in range(4):
        for b in range(a + 1, 4):
            rest = [c for i, c in enumerate(five) if i not in (a, b)]
            base = np.minimum.reduce([table[..., c] for c in [0] + rest])
            ea, eb = (np.minimum(base, table[..., five[i]]).reshape(8, 8, 8, 4).sum((1, 3)) for i in (a, b))
            err = np.minimum(ea, eb).sum()
            if best is None or err < best[0]:
                best = err, rest + [five[a], five[b]], eb < ea
    _, cols, flip = best
    chars, codes = bytearray(), bytearray()
    for cy in range(8):
        for cx in range(8):
            own = [0, cols[0], cols[1], cols[3] if flip[cy, cx] else cols[2]]
            cell = table[cy * 8:cy * 8 + 8, cx * 4:cx * 4 + 4][..., own].argmin(-1)
            chars += bytes(int(r[0] << 6 | r[1] << 4 | r[2] << 2 | r[3]) for r in cell)
            codes.append(cy * 8 + cx | (128 if flip[cy, cx] else 0))
    return bytes(chars) + bytes(codes) + bytes(c * 2 for c in cols)


def window_shown(data):
    im = Image.new('RGB', (32, 64))
    cols = [0] + [c // 2 for c in data[576:580]]
    for n in range(64):
        code = data[512 + n]
        for y in range(8):
            b = data[(code & 63) * 8 + y]
            for x in range(4):
                v = b >> 6 - 2 * x & 3
                im.putpixel((n % 8 * 4 + x, n // 8 * 8 + y), PALETTE[cols[4 if v == 3 and code & 128 else v]])
    return im


# ---------------------------------------------------------------- pictures on the whole screen
def screen_picture(im, strong=None):
    """160xN -> (N lines of 40 bytes, N x 3 colours); strong: points whose colour matters more."""
    rgb = np.asarray(im.convert('RGB'), float)
    h = len(rgb)
    want = lab(rgb)
    w = np.ones((h, 160)) if strong is None else 1 + 3 * (np.asarray(strong, float) / 255)
    bits, cols = bytearray(), []
    work, last = want.copy(), None
    for y in range(h):
        near = slice(max(0, y - 1), y + 2)                  # the neighbours steady the choice
        pts = np.concatenate([want[y], want[near].reshape(-1, 3)])
        wts = np.concatenate([w[y] * 2, w[near].reshape(-1) * .5])
        three = choose(pts, 3, [0], wts, last)
        if last:                                            # a colour stays in its register
            left, order = list(three), [None] * 3
            for i, c in enumerate(last):
                if c in left:
                    order[i] = c
                    left.remove(c)
            three = [left.pop(0) if c is None else c for c in order]
        last = three
        own = PAL_LAB[[0] + three]
        row = np.zeros(160, int)
        for x in (range(160) if y % 2 == 0 else range(159, -1, -1)):
            p = work[y, x]
            d = (((own - p) * WEIGHT) ** 2).sum(1)
            v = int(d.argmin())
            row[x] = v
            e = (p - own[v]) * .62
            step = 1 if y % 2 == 0 else -1
            if 0 <= x + step < 160:
                work[y, x + step] += e * 7 / 16
            if y + 1 < h:
                work[y + 1, x] += e * 5 / 16
                if 0 <= x - step < 160:
                    work[y + 1, x - step] += e * 3 / 16
                if 0 <= x + step < 160:
                    work[y + 1, x + step] += e / 16
        bits += bytes(int(row[x] << 6 | row[x + 1] << 4 | row[x + 2] << 2 | row[x + 3]) for x in range(0, 160, 4))
        cols.append([c * 2 for c in three])
    return bytes(bits), cols


def screen_shown(bits, cols):
    im = Image.new('RGB', (160, len(cols)))
    for y, c in enumerate(cols):
        regs = [(0, 0, 0)] + [PALETTE[v // 2] for v in c]
        for x in range(160):
            im.putpixel((x, y), regs[bits[y * 40 + x // 4] >> 6 - x % 4 * 2 & 3])
    return im


NAMES = ['Rdzokrata', 'Grzybno', 'Topielnia', 'Kościary', 'Żużlowisko', 'Korzeniec', 'Mgliszcze',
         'Zegarnia', 'Zwierciadlisko', 'Podszewka', 'Zapomnisko', 'Czarnodwór']
TITLE_LINES = 136


def lettered(im, words, y, size=30):
    """Words in the blackletter of the manual, on a dark strip; im is 320 points wide."""
    w, h = im.size
    strip = Image.new('L', (w, h))
    strip.putdata([min(215, max(0, (n // w - (y - 16)) * 11)) for n in range(w * h)])
    im.paste((0, 0, 0), (0, 0), strip)
    font = ImageFont.truetype(str(HERE / 'fonts/GrenzeGotisch.ttf'), size)
    font.set_variation_by_axes([700])
    ink = Image.new('L', (w, h))
    ImageDraw.Draw(ink).text((w // 2, y), words, 255, font, 'mt')
    im.paste((255, 228, 160), (0, 0), ink)
    return ink


def screens():
    """[(name, picture 160xN, strong points)]: title, floors 1-12, death, the four of the epilogue."""
    out = []
    im = Image.open(ART / 'title/background.png').convert('RGB')
    im = im.crop((0, 10, 1024, 10 + 1024 * 1.1 * TITLE_LINES // 320)).resize((320, TITLE_LINES), Image.LANCZOS)
    logo = Image.open(ART / 'title/logo.png').convert('RGBA')
    at = Image.new('L', im.size)
    at.putdata([min(235, max(0, (n // 320 - 84) * 11)) for n in range(320 * TITLE_LINES)])
    im.paste((0, 0, 0), (0, 0), at)
    logo = logo.resize((256, 39), Image.NEAREST)
    im.paste(logo, (34, TITLE_LINES - 41), logo)
    strong = Image.new('L', im.size)
    strong.paste(255, (34, TITLE_LINES - 41), logo)
    out.append(('title', im.resize((160, TITLE_LINES), Image.BOX), strong.resize((160, TITLE_LINES))))

    def add(name, src, box, words=None):
        im = src.convert('RGB').crop(box).resize((320, 192), Image.LANCZOS)
        ink = lettered(im, words, 156) if words else None
        out.append((name, im.resize((160, 192), Image.BOX), ink and ink.resize((160, 192), Image.BOX)))
    for n, words in enumerate(NAMES, 1):
        src = Image.open(next((ART / 'entries').glob(f'{n}-*.png')))
        top = {9: 100, 11: 20, 10: 20}.get(n, 24)
        add(f'floor{n}', src, (0, top, 512, top + 338), words)
    add('death', Image.open(ART / 'endings/defeat.png'), (20, 0, 626, 400), 'Rozwiał się')
    sheet_ = Image.open(ART / 'endings/epilog/Dusiolek-epilog.png')
    for n in range(4):
        x, y = n % 2 * 768 + 3, n // 2 * 512 + 3
        add(f'epilogue{n}', sheet_, (x, y, x + 762, y + 503))
    return out


def cached(name, func, *parts):
    """The slow conversions are kept in gen/cache until their source or this file changes."""
    text = Path(__file__).read_text()
    own = text[text.index('# ---------------------------------------------------------------- colour reduction'):text.index('def screen_shown')]
    key = hashlib.sha1(pickle.dumps([p if not hasattr(p, 'tobytes') else p.tobytes() for p in parts]) + own.encode()).hexdigest()
    path = HERE / f'gen/cache/{name}.pickle'
    if path.exists():
        old, value = pickle.loads(path.read_bytes())
        if old == key:
            return value
    value = func(*parts)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(pickle.dumps((key, value)))
    return value


def _screen(job):
    name, im, strong = job
    return cached('screen-' + name, screen_picture, im, strong)


def _window(job):
    n, im = job
    return cached(f'window-{n}', window_picture, im)


def small_pictures():
    """{number of face_pic (src/vwin.asm): 32x32 picture}"""
    out = {}
    game = LD.load_game(None)
    ground = (10, 6, 18)

    def put(n, cell, at=0):
        im = Image.new('RGB', (32, 32), ground)
        im.paste(cell.convert('RGB'), (at, at), cell.getchannel('A'))
        out[n] = im
    sheet_ = Image.open(ART / 'monsters/monsters.png').convert('RGBA')
    wild = [i for i, m in enumerate(game['monsters'], 1) if not m['prop'] and i > 1]
    for n, i in enumerate(wild[:41]):
        put(i, sheet_.crop((n % 8 * 32, n // 8 * 32, n % 8 * 32 + 32, n // 8 * 32 + 32)))
    put(63, Image.open(ART / 'monsters/thief.png').convert('RGBA'))
    sheet_ = Image.open(ART / 'items/items.png').convert('RGBA')
    for n in range(30):
        put(65 + n, sheet_.crop((n % 8 * 24, n // 8 * 24, n % 8 * 24 + 24, n // 8 * 24 + 24)), 4)
    for path, first, count in (('portraits/portraits3.png', 96, 6), ('portraits/portraits.png', 102, 8),
                               ('events/events.png', 110, 8), ('portraits/portraits2.png', 118, 3)):
        row = Image.open(ART / path).convert('RGB')
        for n in range(count):
            out[first + n] = row.crop((n * 32, 0, n * 32 + 32, 32))
    return out
