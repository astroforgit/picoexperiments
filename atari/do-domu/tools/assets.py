#!/usr/bin/env python3
"""Pictures of art/ (missing ones: plain stand-ins), texts and levels for the
Atari: gen/groups.bin (picture groups for the cartridge) and gen/tables.asm."""
import json
import rules
import random
import sys
from collections import Counter
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
GEN, ART, OLD = ROOT / 'gen', ROOT / 'art', ROOT.parent / 'repeat' / 'original'
sys.path.insert(0, str(ART))
from spec import OBSTACLES, SPEC

V_SHARED, V_END = 0x3C000, 0x7F000     # video memory for figures, in 4K blocks
BLOCK = 4096
PANEL, PAPER, DIM = (24, 26, 44), (250, 240, 214), (150, 150, 170)
MAX_MOVES = 8
# district -> block of the yard, person on the pavement
DISTRICT = {1: ('trzepak', 'granny'), 2: ('stall', 'accordion'), 3: ('hedge', 'guard'), 4: ('crates', None)}
HALF = 12                       # right half of a parked car: nothing to draw
GROUND_COLOURS = 40
LIGHT = (.50, .57, .78), (.72, .72, .80), (.98, .90, .80), (1.25, 1.10, .82)   # night ... under a lamp
CHARS = ' !"\'(),-.0123456789:?ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyzĄĆĘŁŃÓŚŹŻąćęłńóśźż'

# texts: name -> alternatives; each one or two lines
TEXTS = {
    'menu': ['Etap: {level}     Tempo: x{speed}\nFIRE: idziemy do domu!'],
    'intro': ['Pan Zenek wraca do domu. Pamięta tylko parę\nkroków i w kółko je powtarza. Ułóż mu drogę!'],
    'hole': ['Studzienka! Znowu ktoś ukradł pokrywę.\nZenek próbuje jeszcze raz.',
             'Plusk! Na dole pachniało jak w pracy.\nJeszcze raz.', 'Kanałami też można do domu, ale dłużej.\nJeszcze raz.'],
    'fight': ['Poszło o krawat. Pan z kijem miał argument.\nJeszcze raz.',
              'Zenek prawie wygrał. Prawie.\nJeszcze raz.', 'Trzeba było powiedzieć dobry wieczór.\nJeszcze raz.'],
    'home': ['Klucz pasuje! Zenek zasnął w butach.\nEtap zaliczony.', 'Dom! Właściwe piętro, właściwe łóżko.\nEtap zaliczony.',
             'Kot nie jest zachwycony.\nEtap zaliczony.'],
    'jail': ['Po piwie się nie jeździ! Zenek śpi na dołku.\nEtap i tak zaliczony.', 'Pan władza odebrał kluczyki. I słusznie.\nEtap i tak zaliczony.',
             'Nocleg ze śniadaniem, za kratkami.\nEtap i tak zaliczony.'],
    'end': ['Dwadzieścia trzy noce i zawsze trafił!\nJutro Zenek pije tylko herbatę.'],
}
WORDS = {'w_plan': 'Ułóż', 'w_start': 'Start?', 'w_clear': 'Od nowa?', 'w_run': 'Idzie...', 'w_level': 'Etap'}


def stand_in(name):
    """A plain figure with its name, until the picture is there."""
    w, h, n, kind = SPEC[name]
    rnd = random.Random(name)
    col = tuple(rnd.randrange(90, 240) for _ in range(3))
    im = Image.new('RGBA', (w * n, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    f = ImageFont.load_default()
    if kind in ('full', 'edge', 'ground', 'scene'):
        base = {'ground': (52, 56, 72), 'edge': (36, 38, 56)}.get(kind, (40, 36, 60))
        d.rectangle((0, 0, w * n, h), fill=base + (255,))
        if kind == 'ground':
            for i in range(n):
                x, road = i * w, i > 1
                c = ((118, 122, 140), (102, 106, 126), (70, 72, 84), (62, 64, 76))[i % 2 + 2 * road]
                d.rectangle((x, 0, x + w - 1, h - 1), fill=tuple(v - 34 for v in c) + (255,))
                d.rectangle((x + 1, 1, x + w - 2, h - 2), fill=c + (255,))
                if road:
                    up = i in (2, 3, 6)
                    d.rectangle((x, 0 if up else h - 3, x + w - 1, 2 if up else h - 1), fill=(150, 150, 160, 255))
                    if i < 6:
                        d.rectangle((x + 6, h - 2 if up else 0, x + 17, h - 1 if up else 1), fill=(210, 205, 180, 255))
                    else:
                        for k in range(3):
                            d.rectangle((x + 2 + 8 * k, 5 if up else 0, x + 5 + 8 * k, h - 1 if up else h - 6), fill=(200, 200, 200, 255))
        if kind == 'edge':
            im.paste((0, 0, 0, 0), (16, 16, 304, 208))
        if kind == 'scene':
            for i in range(n):
                d.rectangle((i * w + 40 + i * 4, 40, i * w + 60 + i * 4, 60), fill=col + (255,))
        if kind == 'full':
            d.text((10, 4), name, fill=(255, 255, 255, 255), font=f)
        return im
    if name == 'mark':                      # an arrow that hops
        for i in range(n):
            x, y = i * w, (0, 1, 2, 3, 3, 2, 1, 0)[i]
            d.polygon([(x + 5, y), (x + 10, y), (x + 10, y + 5), (x + 14, y + 5), (x + 8, y + 12), (x + 7, y + 12), (x + 1, y + 5), (x + 5, y + 5)],
                      fill=(255, 216, 60, 255), outline=(40, 20, 30, 255))
        return im
    for i in range(n):
        x, lean = i * w, (0, 1, 2, 1, 0, -1, -2, -1)[i % 8]
        if kind == 'cut':
            d.rectangle((0, 0, w - 1, h - 1), outline=col + (255,))
        else:
            top = 2 if h <= 24 else 12 + abs(lean)
            d.rectangle((x + w // 2 - w // 4 + lean, top, x + w // 2 + w // 4 + lean, h - 5), fill=col + (255,), outline=(0, 0, 0, 255))
        s = name.split('_')[-1][:4]
        d.text((x + 3, max(0, h // 2 - 6)), s, fill=(0, 0, 0, 255), font=f)
        d.text((x + 3, h - 12), str(i + 1), fill=(255, 255, 255, 255), font=f)
    a = np.asarray(im).copy()
    a[..., 3] = (a[..., 3] > 100) * 255
    return Image.fromarray(a, 'RGBA')


def load(name):
    p = ART / (name + '.png')
    w, h, n, kind = SPEC[name]
    if p.exists():
        im = Image.open(p).convert('RGBA')
        if kind == 'ground' and im.size == (192, 24):       # until the yard is drawn
            a = np.asarray(im.convert('RGB').crop((0, 0, 48, 24))) * np.array((.62, .95, .60))
            both = Image.new('RGBA', (240, 24))
            both.paste(im, (0, 0))
            both.paste(Image.fromarray(a.astype(np.uint8)), (192, 0))
            im = both
        if im.size == (w * n, h):
            return im, True
        print('!! %s has size %s: stand-in used' % (name, im.size))
    return stand_in(name), False


def title_page(im, logo):
    """The title picture with the logo and a line of text."""
    im = im.convert('RGBA')
    logo = logo.crop(logo.getbbox())
    im.alpha_composite(logo, (im.width - logo.width - 4, 3))
    d = ImageDraw.Draw(im)
    d.text((im.width - 14, im.height - 14), 'Naciśnij FIRE', fill=PAPER, anchor='rs', stroke_width=2, stroke_fill=PANEL,
           font=ImageFont.truetype(str(OLD / 'Montserrat-Medium.ttf'), 13))
    return im.convert('RGB')


def main():
    GEN.mkdir(exist_ok=True)
    missing, pics = [], {}                  # name -> list of (rgb, solid, frame width)
    raw = {}
    for name in SPEC:
        raw[name], real = load(name)
        if not real:
            missing.append(name)

    def cut(im, x0, y0, x1, y1):
        a = np.asarray(im.crop((x0, y0, x1, y1)))
        return a[..., :3], a[..., 3] > 127, x1 - x0
    for name, (w, h, n, kind) in SPEC.items():
        im = raw[name]
        if kind == 'edge':
            pics[name] = [cut(im, 0, 0, 160, 16), cut(im, 160, 0, 320, 16)]
            pics[name] += [cut(im, x, 16 + 24 * k, x + 16, 40 + 24 * k) for x in (0, 304) for k in range(8)]
        elif name == 'hud':
            pics[name] = [cut(im, 0, 0, 160, 24), cut(im, 160, 0, 320, 24)]
            # stone without places: behind the word, over the places that a level does not use
            pics[name] += [cut(im, 248, 4, 316, 20)] + [cut(im, x, 2, x + 22, 22) for x in (244, 266, 288)]
        elif kind == 'ground':              # every tile in four lights
            pics[name] = []
            for light in LIGHT:
                a = np.asarray(im.convert('RGB')) * np.array(light)
                lit = Image.fromarray(a.clip(0, 255).astype(np.uint8)).convert('RGBA')
                pics[name] += [cut(lit, i * w, 0, i * w + w, h) for i in range(n)]
        elif name != 'title':
            pics[name] = [cut(im, i * w, 0, i * w + w, h) for i in range(n)]
            if kind == 'scene':             # frames 2.. only where they differ
                first = pics[name][0]
                out = [first]
                for rgb, solid, fw in pics[name][1:]:
                    d = (rgb != first[0]).any(2)
                    if not d.any():
                        d[0, 0] = True
                    ys, xs = np.where(d)
                    keep = np.zeros_like(solid)
                    keep[ys.min():ys.max() + 1, xs.min():xs.max() + 1] = True
                    out.append((rgb, keep, fw))
                pics[name] = out
    # ---- letters with a fringe of the panel colour, 14 lines high
    font = ImageFont.truetype(str(OLD / 'Montserrat-Medium.ttf'), 11)
    glyphs = []
    for ch in CHARS:
        w = max(3, round(font.getlength(ch)))
        g = Image.new('RGB', (w, 14), PANEL)
        ImageDraw.Draw(g).text((0, 11), ch, fill=PAPER, font=font, anchor='ls')
        a = np.asarray(g)
        glyphs.append((a, (a != PANEL).any(2), w))
    pics['glyph'] = glyphs

    # ---- palette: 0 transparent, 1-254
    count = Counter()
    for name, fr in pics.items():
        if name.startswith('ground'):       # colours 1-40: the ground of the district
            continue
        for rgb, solid, _ in fr:
            count.update(map(tuple, (rgb[solid] & 0xFE)))
    title = np.asarray(raw['title'].convert('RGB'))
    count.update(map(tuple, (title & 0xFE).reshape(-1, 3)))
    if len(count) <= 212:
        pal = list(count)
    else:                                   # frequent colours first, then an even spread
        pal = [c for c, _ in count.most_common(60)]
        left = np.array([c for c in count if c not in set(pal)], np.uint8)
        weight = np.array([min(24, 1 + int(count[tuple(c)] ** .5 / 3)) for c in left])
        q = Image.fromarray(np.repeat(left, weight, 0)[None], 'RGB').quantize(150, Image.MEDIANCUT)
        pal += [tuple(x) for x in np.array(q.getpalette()[:450]).reshape(-1, 3)]
    for c in (PANEL, PAPER):
        if tuple(v & 0xFE for v in c) not in pal:
            pal.append(tuple(v & 0xFE for v in c))
    pal = np.array(pal[:254 - GROUND_COLOURS]).astype(int)

    def index(a):
        f = (a & 0xFE).reshape(-1, 3).astype(int)
        u, inv = np.unique(f, axis=0, return_inverse=True)
        near = np.array([(((pal - c) ** 2) * (3, 5, 2)).sum(1).argmin() + 1 + GROUND_COLOURS for c in u], np.uint8)
        return near[inv.ravel()].reshape(a.shape[:2])

    tones, ground_pal = GROUND_COLOURS // len(LIGHT), {}

    def index_ground(d, light, frames):
        """The tiles of one light in ten colours of their own."""
        im = Image.fromarray(np.concatenate([f[0] for f in frames], 1) & 0xFE)
        q = im.quantize(tones, Image.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE)
        part = np.zeros((tones, 3), np.uint8)
        c = np.array(q.getpalette()[:tones * 3], np.uint8).reshape(-1, 3)
        part[:len(c)] = c
        ground_pal.setdefault(d, []).append(part)
        return np.split(np.asarray(q).astype(np.uint8) + 1 + light * tones, len(frames), 1)
    ground_index = {}
    for d in DISTRICT:
        fr, k = pics['ground%d' % d], SPEC['ground%d' % d][2]
        ground_index['ground%d' % d] = [x for li in range(len(LIGHT)) for x in index_ground(d, li, fr[li * k:li * k + k])]

    # ---- crop, pack, frame table: address, w, h, ox, oy, frame width
    # Groups: shared (always loaded), one per district, one per scene.  The
    # districts share one region of video memory, the scenes another one.
    def group(name):
        for d, obs in DISTRICT.items():
            if name in ('ground%d' % d, 'edge%d' % d) or name.startswith('ob_') and name[3:] in obs:
                return 'district%d' % d
        return name if name.startswith('scene') else 'shared'
    packs = {g: bytearray() for g in ['shared'] + ['district%d' % d for d in DISTRICT] + ['scene_home', 'scene_jail']}
    for g, p in packs.items():
        if g[0] in 'sd' and not g.startswith('scene'):
            p += bytes(768)                 # the palette comes first
    table, first, seen, sizes = [], {}, {}, Counter()
    for name, fr in pics.items():
        g = group(name)
        first[name] = len(table)
        for i, (rgb, solid, fw) in enumerate(fr):
            empty = not solid.any()
            if empty:
                solid = solid.copy()
                solid[0, 0] = True
                rgb = np.zeros_like(rgb)
            ys, xs = np.where(solid)
            y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
            a = (ground_index[name][i] if name in ground_index else index(rgb[y0:y1, x0:x1])).copy()
            a[~solid[y0:y1, x0:x1]] = 0
            if empty:
                a[:] = 0
            key = g, a.tobytes(), a.shape
            if key not in seen:
                seen[key] = len(packs[g])
                packs[g] += a.tobytes()
                sizes[name] += a.size
            table.append((g, seen[key], x1 - x0, y1 - y0, x0, y0, fw))
    pb = np.zeros((256, 3), np.uint8)
    pb[1 + GROUND_COLOURS:1 + GROUND_COLOURS + len(pal)] = pal
    blocks = lambda n: -(-n // BLOCK)
    packs['shared'][:768] = pb.tobytes()
    for d in DISTRICT:
        pb[1:1 + GROUND_COLOURS] = np.concatenate(ground_pal[d])
        packs['district%d' % d][:768] = pb.tobytes()
    base = {'shared': V_SHARED}
    base.update({g: V_SHARED + blocks(len(packs['shared'])) * BLOCK for g in packs if g.startswith('d')})
    top = base['district1'] + max(blocks(len(p)) for g, p in packs.items() if g.startswith('d')) * BLOCK
    base.update({g: top for g in packs if g.startswith('scene')})
    used = top + max(blocks(len(p)) for g, p in packs.items() if g.startswith('scene')) * BLOCK
    print({g: len(p) for g, p in packs.items()}, 'free video memory:', V_END - used)
    assert used <= V_END, 'pictures need %d bytes too many: %s' % (used - V_END, sizes.most_common(12))
    # the title picture has a palette of its own, behind the picture
    ti = Image.fromarray(np.asarray(title_page(raw['title'], raw['logo'])) & 0xFE).quantize(255, Image.MEDIANCUT)
    tp = np.zeros((256, 3), np.uint8)
    q = np.array(ti.getpalette()[:765], np.uint8).reshape(-1, 3)
    tp[1:1 + len(q)] = q
    packs['title'] = bytearray((np.asarray(ti).astype(np.uint8) + 1).tobytes() + tp.tobytes())
    base['title'] = 0
    out, dirs = bytearray(), []
    for g, p in packs.items():
        dirs.append((g, len(out) // BLOCK, base[g] // BLOCK, blocks(len(p))))
        out += p + bytes(-len(p) % BLOCK)
    (GEN / 'groups.bin').write_bytes(out)

    # ---- tables
    L = ['; generated by tools/assets.py']
    for name in pics:
        L.append('F_%s = %d' % (name.upper(), first[name]))
    L.append('V_PAL = $%x' % base['shared'])
    L.append('V_DPAL = $%x' % base['district1'])
    for i, d in enumerate(dirs):
        L.append('G_%s = %d' % (d[0].upper(), i))
    for k, lab in enumerate(('grp_src', 'grp_dst', 'grp_cnt'), 1):   # in 4K blocks
        L.append(lab + ' dta ' + ','.join(str(d[k]) for d in dirs))
    c = 1 + GROUND_COLOURS + int((((pal - np.array(PANEL)) ** 2).sum(1)).argmin())
    p = 1 + GROUND_COLOURS + int((((pal - np.array(PAPER)) ** 2).sum(1)).argmin())
    L += ['C_PANEL = %d' % c, 'C_PAPER = %d' % p, 'ftable']
    for g, a, w, h, ox, oy, fw in table:
        a += base[g]
        L.append(' dta %d,%d,%d,%d,%d,%d,%d,%d' % (a & 255, a >> 8 & 255, a >> 16, w, h, ox, oy, fw))
    for b in range(3):
        L.append('mul320_%d' % b)
        for r in range(0, 256, 16):
            L.append(' dta ' + ','.join(str((y * 320 >> 8 * b) & 255) for y in range(r, r + 16)))

    def enc(s):
        out = []
        for part in s.replace('{level}', '\1').replace('{speed}', '\2').replace('\n', '\3'):
            out.append({'\1': 253, '\2': 252, '\3': 254}.get(part) or CHARS.index(part))
        return out + [255]
    for name, s in WORDS.items():
        L.append('%s dta %s' % (name, ','.join(map(str, enc(s)))))
    ids = {}
    names = []
    for name, alts in TEXTS.items():
        ids[name] = len(names)
        L.append('T_%s = %d' % (name.upper(), len(names)))
        L.append('TN_%s = %d' % (name.upper(), len(alts)))
        for i, s in enumerate(alts):
            for line in s.split('\n'):
                width = sum(glyphs[CHARS.index(ch)][2] for ch in line if ch not in '{}')
                assert width <= 272, 'text too wide: ' + line
            names.append('txt_%s%d' % (name, i))
            L.append('%s dta %s' % (names[-1], ','.join(map(str, enc(s)))))
    L.append('text_lo dta ' + ','.join('<' + n for n in names))
    L.append('text_hi dta ' + ','.join('>' + n for n in names))
    L.append('CH_0 = %d' % CHARS.index('0'))
    levels(L, first)
    (GEN / 'tables.asm').write_text('\n'.join(L) + '\n')
    print('%d frames, %d colours, %d KB for the cartridge' % (len(table), len(pal), len(out) // 1024))
    if missing:
        print('stand-ins for %d pictures: %s' % (len(missing), ' '.join(missing)))


def district(n):
    """1-4, a quarter of the levels each"""
    return min(4, (n - 1) * 4 // len(rules.LEVELS) + 1)


def street(m, n, car):
    """Where things belong.  m: the 96 cells of Repeat, n: number of the level,
    car: whether the goal should be on the road.  Returns the row of the upper
    lane, the things and the ground tile (+ 10 * light) of every cell.

    From top to bottom: yard, one row of pavement, two lanes, pavement, yard.
    The road goes where it fits best: manholes belong on it, blocks beside it."""
    dist = district(n)
    block, person = DISTRICT[dist]
    rnd = random.Random(n)
    walls = [i for i, ch in enumerate(m) if ch == '#']
    saws = [i for i, ch in enumerate(m) if ch == '*']
    start, goal = m.index('R'), m.index('F')
    beside = lambda i: [k for k in (i - 12, i + 12, i - 1 if i % 12 else -1, i + 1 if i % 12 < 11 else -1) if 0 <= k < 96]

    def pairs(lanes):                       # parked cars: two blocks side by side
        out, used = [], set()
        for i in walls:
            if i // 12 in lanes and i % 12 < 11 and i + 1 in walls and i not in used:
                out.append(i)
                used |= {i, i + 1}
        return out, used

    def fit(road):
        lanes, kerb = (road, road + 1), (road - 1, road + 2)
        _, used = pairs(lanes)
        v = 4 if (goal // 12 in lanes) == car else 0
        v += sum(1.0 for i in saws if i // 12 in lanes)
        v += sum(1.2 for i in walls if i // 12 in kerb) + .8 * len(used)
        v -= sum(.7 for i in walls if i // 12 in lanes and i not in used)
        v -= 3 * (start // 12 in lanes)
        if goal // 12 not in lanes:         # a house faces the street from above
            v += {road - 1: 2, road - 2: 2.5}.get(goal // 12, 1 if goal // 12 < road else 0)
        return v - (road in (0, 6))
    road = max(range(7), key=fit)
    lanes, kerb = (road, road + 1), (road - 1, road + 2)

    cells = [0] * 96
    kind = lambda name: OBSTACLES.index(name) + 1
    cars, used = pairs(lanes)
    for i in walls:
        row = i // 12
        cells[i] = kind('roadworks' if row in lanes else 'planter' if row in kerb else block)
    for i in cars:
        cells[i], cells[i + 1] = kind('parked'), HALF
    # lamps: along the kerb, far from each other, never in front of anything
    # but plain ground (they cover the cell above); in the yard only if needed
    lamps = []
    far = lambda i, others: min((abs(i % 12 - o % 12) + abs(i // 12 - o // 12) for o in others), default=9)
    clear = lambda i: i < 12 or m[i - 12] == '.'
    for zone, most in ((lambda i: i // 12 in kerb, 3), (lambda i: i // 12 not in lanes, 1)):
        while len(lamps) < most:
            c = [i for i in walls if zone(i) and clear(i) and far(i, lamps) >= 3]
            if not c:
                break
            lamps.append(max(c, key=lambda i: (far(i, lamps), -i)))
            cells[lamps[-1]] = kind('lamp')
    people = [i for i in walls if cells[i] == kind('planter')]
    if person and len(people) > 1:
        cells[rnd.choice(people)] = kind(person)
    # one hooligan, on the pavement if he can, near the light; all others are holes
    for i in saws:
        cells[i] = 13
    # his head covers the cell above, the house and the car half of the cells beside them
    hides = lambda i: (i > 11 and m[i - 12] in 'DFR') + (i // 12 == goal // 12 and abs(i - goal) == 1)
    where = lambda i: (hides(i), 0 if i // 12 in kerb else 1 if i // 12 not in lanes else 2, far(i, lamps), i)
    cells[min(saws, key=where)] = 14

    # ground: the zebra leads to the house, or crosses where the road is free
    free = [c for c in range(1, 11) if all(m[r * 12 + c] == '.' for r in lanes)]
    house = goal // 12 not in lanes
    zebra = min(free, key=lambda c: abs(c - (goal % 12 if house else 5.5)), default=None)
    ground = []
    glow = [(o, 0) for o in lamps] + [(goal, 1 if house else 0)]
    for i in range(96):
        r, c = divmod(i, 12)
        t = (r + c) % 2
        path = house and c == goal % 12 and min(goal // 12, road) <= r <= max(goal // 12, road)
        if r in lanes:
            t = 6 + (r == lanes[1]) if c == zebra else t + 2 + 2 * (r == lanes[1])
        elif r not in kerb and not path and m[i] != '*':    # holes have a paved edge
            t += 8
        d = min([(c - o % 12) ** 2 + (r - o // 12) ** 2 + dim for o, dim in glow] + [9])
        ground.append(t + 10 * (3 if d == 0 else 2 if d <= 2 else 1 if d <= 5 else 0))
    return road, cells, ground


def levels(L, first):
    """The boards of tools/rules.py (levels.json) as streets.  Crates become blocks, saws manholes and
    a hooligan, the die the keys, the flag the car (on the road) or the house."""
    data = rules.LEVELS
    L.append('NLEVELS = %d' % len(data))
    L.append('level_lo dta ' + ','.join('<level%d' % i for i in range(len(data))))
    L.append('level_hi dta ' + ','.join('>level%d' % i for i in range(len(data))))
    kinds = ''
    for n, lv in enumerate(data, 1):
        m = ''.join(lv['map'])
        road, cells, ground = street(m, n, n % 4 in (2, 3))
        home = int(m.index('F') // 12 not in (road, road + 1))
        kinds += 'CH'[home]
        L.append('level%d dta %d,%d,%d,%d,%d,%d' % (
            n - 1, lv['moves'], m.index('R'), m.index('D'), m.index('F'), home, district(n) - 1))
        for part in (cells, ground):
            for r in range(8):
                L.append(' dta ' + ','.join(map(str, part[r * 12:r * 12 + 12])))
        # pieces of the border: the road runs out of the picture
        L.append(' dta ' + ','.join(str(3 if r == road else 4 if r == road + 1 else r if r not in (3, 4) else r - 3) for r in range(8)))
    print('goals (house, car):', kinds)
    L.append('ob_lo dta 0,' + ','.join('<F_OB_%s' % o.upper() for o in OBSTACLES) + ',0' * (12 - len(OBSTACLES)) + ',<F_MANHOLE,<F_THUG_IDLE')
    L.append('ob_hi dta 0,' + ','.join('>F_OB_%s' % o.upper() for o in OBSTACLES) + ',0' * (12 - len(OBSTACLES)) + ',>F_MANHOLE,>F_THUG_IDLE')
    for what in ('ground', 'edge'):
        for b, ch in (('lo', '<'), ('hi', '>')):
            L.append('%s_%s dta ' % (what, b) + ','.join('%sF_%s%d' % (ch, what.upper(), i) for i in range(1, 5)))


if __name__ == '__main__':
    main()
