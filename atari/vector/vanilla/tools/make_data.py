#!/usr/bin/env python3
"""Everything that is calculated before the assembler runs: circle and clear code for the cartridge, tables, colours,
ship, rocks, title picture.  The course and the collisions come from the VBXE version (../vbxe/tools/gen.py)."""
import json
import math
import subprocess
import sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
GEN, VBXE = ROOT / 'gen', ROOT.parent / 'vbxe'
sys.path.insert(0, str(VBXE / 'tools'))
import gen as vg                                            # noqa: E402

dta, TAU = vg.dta, math.tau
W, H, MIDX, MIDY = 128, 96, 64, 48
R0 = 38                                                     # radius of the tunnel in the plane of the ship
RMAX = 45
CLEAR_R = 47.5
BANK = 8192
COL = 0xd800                                                # pixel -> byte of a row; then the masks, 128 bytes each
PT, PB = 0x80, 0x82                                         # zero page: upper and lower row of a circle
PAL = np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for line in
                (ROOT.parents[1] / 'lich/vanilla/tools/pal_colours.txt').read_text().splitlines() if line[:1] != '#' for c in line.split()])


# ------------------------------------------------------------ circles
def mask_address(colour, k, second):
    """Table of a run of k pixels that starts at pixel x: its first or its second byte."""
    return COL + 128 * (1 + (colour - 1) * 7 + (0 if k == 1 else 2 * k - 3 + second))


def mask_tables():
    out = bytearray(x >> 2 for x in range(128))
    for colour in (1, 2):
        for k in (1, 2, 3, 4):
            for second in ((0,) if k == 1 else (0, 1)):
                assert COL + len(out) == mask_address(colour, k, second)
                for x in range(128):
                    bits = sum(colour << (14 - 2 * ((x & 3) + i)) for i in range(k))
                    out.append(bits & 255 if second else bits >> 8)
    return bytes(out)


def circle(r, colour, fast=False):
    """X = centre, PT and PB = its row: a circle, four points at a time.
    fast: on an empty place, without reading what is there, except where two pieces share a byte"""
    c = bytearray()
    w = [round(math.sqrt(r * r - y * y)) for y in range(r + 1)] + [-1]
    ab = lambda op, a: c.extend((op, a & 255, a >> 8))

    def plot(a, k, both, fast):
        one, two = mask_address(colour, k, 0), mask_address(colour, k, 1)
        ab(0xbc, COL + a)                                   # ldy COL+a,x
        ab(0xbd, one + a)                                   # lda mask+a,x
        if fast:
            c.extend((0x91, PT, 0x91, PB))
            if k > 1:
                ab(0xbd, two + a)
                c.extend((0xf0, 5, 0xc8, 0x91, PT, 0x91, PB))
            return
        c.extend((0x11, PT, 0x91, PT))
        if both:
            ab(0xbd, one + a)
            c.extend((0x11, PB, 0x91, PB))
        if k > 1:
            ab(0xbd, two + a)
            c.extend((0xf0, 12 if both else 5, 0xc8, 0x11, PT, 0x91, PT))
            if both:
                ab(0xbd, two + a)
                c.extend((0x11, PB, 0x91, PB))
    for y in range(r + 1):
        lo, hi = min(w[y + 1] + 1, w[y]), w[y]
        spans = [(-hi, hi)] if y == r else [(-hi, -lo), (lo, hi)]
        for a, b in spans:
            while a <= b:
                k = min(4, b - a + 1)
                plot(a, k, y > 0, fast and lo >= 4 and hi - lo < 4 and y > 0)
                a += k
        if y < r:
            c.extend((0xc6, PT + 1, 0xe6, PB + 1))
    c.append(0x60)
    return bytes(c)


def circle_banks(first):
    banks, where = [], {}
    for colour in (1, 2, 3):                                # 3: colour 1, fast
        cur = bytearray()
        for r in range(2, RMAX + 1):
            code = circle(r, colour) if colour < 3 else circle(r, 1, True)
            if len(cur) + len(code) > BANK:
                banks.append(bytes(cur))
                cur = bytearray()
            where[colour, r] = first + len(banks), 0xa000 + len(cur)
            cur += code
        banks.append(bytes(cur))
    return banks, where


def clear_code(buffer):
    """Everything inside of the porthole = 0."""
    c = bytearray((0xa9, 0))
    for y in range(H):
        w = math.sqrt(max(0, CLEAR_R ** 2 - (y - MIDY) ** 2))
        for x in range(int(MIDX - w) >> 2, int(MIDX + w) // 4 + 1):
            a = 0x4000 + 256 * y + 32 * buffer + x
            c.extend((0x8d, a & 255, a >> 8))
    c.append(0x60)
    assert len(c) <= BANK, len(c)
    return bytes(c)


# ------------------------------------------------------------ colours
def nearest(rgb, lums=range(0, 16, 2)):
    c = [int(rgb[i:i + 2], 16) for i in (1, 3, 5)] if isinstance(rgb, str) else rgb
    best = min((h * 16 + l for h in range(16) for l in lums), key=lambda v: (((PAL[v // 2] - c) * (.55, .8, .45)) ** 2).sum())
    return best


def themes():
    """tunnel line, neon edge, glass for every theme, and the tunnel line in a flash"""
    rows = []
    for t, w in zip(vg.THEMES, vg.WIRES):
        near = np.array([int(t[0][i:i + 2], 16) for i in (1, 3, 5)], float)
        line = nearest(near * min(3, 255 / near.max()), range(6, 10, 2))
        edge = nearest(w.split()[0], range(8, 12, 2))
        rows.append((line, edge, edge & 0xf0 | 2, line & 0xf0 | 14))
    return rows


# ------------------------------------------------------------ pictures
def ship_art():
    """5 ships of 16 x 24: two pairs of players; bits: 1 blue, 2 grey, both: light; orange for the missiles"""
    sheet = np.asarray(Image.open(VBXE / 'art' / 'ship.png').convert('RGBA'), dtype=int)
    out = []
    for n in range(5):
        pic = sheet[:24, 32 * n:32 * n + 32]
        rows = [[], [], [], []]
        for y in range(24):
            bits = [0, 0]
            for x in range(16):
                px = [p for p in pic[y, 2 * x:2 * x + 2] if p[3] > 0 and p[:3].sum() > 60]
                if not px:
                    continue
                r, g, b = np.mean([p[:3] for p in px], axis=0)
                v = 3 if min(r, g, b) > 150 or g > 190 else 2 if r > b else 1 if r + g + b > 250 else 1
                for i in (0, 1):
                    bits[i] |= (v >> i & 1) << (15 - x)
            rows[0].append(bits[0] >> 8), rows[1].append(bits[1] >> 8), rows[2].append(bits[0] & 255), rows[3].append(bits[1] & 255)
        out.append(rows)
    return out


ROCKS = [2, 3, 4, 5, 6, 7, 8, 10, 12, 14]                   # sizes in pixels


def rock_art():
    """Wire polyhedra, two turns of every size, shifted by 0 to 3 pixels: edge and dark inside."""
    data, index = bytearray(), []
    for n in ROCKS:
        for turn in (0, 1):
            big = np.zeros((n, n), int)
            c = (n - 1) / 2
            pts = [(c + c * math.cos(TAU * (i + turn / 2) / 6), c + c * math.sin(TAU * (i + turn / 2) / 6)) for i in range(6)]
            def line(a, b, v):
                for s in range(2 * n + 1):
                    x, y = (round(a[i] + (b[i] - a[i]) * s / (2 * n)) for i in (0, 1))
                    big[y, x] = v
            if n < 5:
                big[:] = 2
                if n > 2:
                    for y, x in ((0, 0), (0, -1), (-1, 0), (-1, -1)):
                        big[y, x] = 0
            else:
                for y in range(n):
                    for x in range(n):
                        if all((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0]) >= -.3 * n for a, b in zip(pts, pts[1:] + pts[:1])):
                            big[y, x] = 3
                for a, b in zip(pts, pts[1:] + pts[:1]):
                    line(a, b, 2)
                if n > 7:
                    for i in (0, 2, 4):
                        line((c, c), pts[i], 2)
            for shift in range(4):
                width = (n + shift + 3) // 4
                index.append((len(data), width))
                for y in range(n):
                    v = 0
                    for x in range(n):
                        v |= int(big[y, x]) << (2 * (4 * width - 1 - shift - x))
                    data += v.to_bytes(width, 'big')
    return bytes(data), index


PILOT = 112                                                 # lines of the pilot; the menu needs the rest


def title_art():
    """160 x 154 pixels; black and three colours of its own in every line."""
    im = Image.open(VBXE / 'art' / 'title-source-art.png').convert('RGB')
    parts = [im.crop((0, 88, 1536, 290)).resize((160, 42), Image.LANCZOS), im.crop((0, 345, 1536, 1004)).resize((160, 136), Image.LANCZOS).crop((0, 0, 160, PILOT))]
    pic = np.vstack([np.asarray(p, dtype=float) for p in parts])
    cost = lambda a, b: (((a[:, None] - b[None]) * (.55, .8, .45)) ** 2).sum(2)
    every = cost(pic.reshape(-1, 3), PAL.astype(float)).reshape(len(pic), 160, 128)
    black = every[:, :, 0]
    out, cols, last = bytearray(), [], ()
    for y in range(len(pic)):
        rows = every[max(0, y - 1):y + 2].reshape(-1, 128)
        best, chosen = rows[:, 0].copy(), []
        for _ in range(3):
            gain = np.minimum(best[:, None], rows).sum(0)
            for c in last:
                gain[c] *= .93                              # steady from line to line
            c = int(gain.argmin())
            chosen.append(c)
            best = np.minimum(best, rows[:, c])
        # the same colour stays in the same register
        slots = [None] * 3
        for c in chosen:
            if c in last and slots[last.index(c)] is None:
                slots[last.index(c)] = c
        rest = [c for c in chosen if c not in slots]
        slots = [s if s is not None else rest.pop() if rest else 0 for s in slots]
        last = tuple(slots)
        cols.append([2 * c for c in slots])
        choice = np.stack([black[y]] + [every[y][:, c] for c in slots], 1).argmin(1)
        for x in range(0, 160, 4):
            out.append(int(choice[x] << 6 | choice[x + 1] << 4 | choice[x + 2] << 2 | choice[x + 3]))
    return bytes(out), cols


def in_gaps(text):
    """Small tables go behind the picture rows: bytes $60-$ff of the pages $40-$9f."""
    rest, tables, size = '', [], 0
    for line in text.splitlines():
        word = line.split()
        if line[:1] not in ' ' and '=' not in word[:2]:
            tables.append([word[0], '', 0])
        elif line[:1] != ' ':
            rest += line + '\n'
            continue
        body = line if line[:1] == ' ' else ' '.join(word[1:])
        if body.strip():
            tables[-1][1] += '        ' + body.strip() + '\n'
            tables[-1][2] += body.count(',') + 1
    used = {}
    for name, body, n in sorted(tables, key=lambda t: -t[2]):
        assert n <= 160, (name, n)
        page = next(q for q in range(0x40, 0xa0) if used.get(q, 0) + n <= 160)
        rest += f'        org ${page:02x}00+{96 + used.get(page, 0)}\n{name}\n{body}'
        used[page] = used.get(page, 0) + n
    return rest + f'GAP_PAGES = {max(used) - 0x3f}\n'


def main():
    GEN.mkdir(exist_ok=True)
    ref, easy = vg.references()
    route, _, level = vg.route_tables(ref, easy)
    # half widths of discs: only bank 1 (course) needs them, so they lie behind the course
    widths = [[round(math.sqrt(max(0, r * r - y * y))) for y in range(r + 1)] for r in range(RMAX + 1)]
    route += ''.join(dta(f'dw{r}', row) for r, row in enumerate(widths))
    (GEN / 'route.asm').write_text(route)
    (GEN / 'easy.asm').write_text('        org $a000\n' + level)              # bank EASY_BANK: bank 1 with this in front

    banks = {}                                              # number -> bytes
    circles, where = circle_banks(8)
    for i, b in enumerate(circles):
        banks[8 + i] = b
    at = 8 + len(circles)
    banks[at], banks[at + 1], banks[at + 4] = map(clear_code, range(3))
    rocks, index = rock_art()
    banks[at + 2] = rocks
    title, cols = title_art()
    banks[at + 3] = bytes(16) + title + bytes(c[i] for i in range(3) for c in cols)                        # (one line starts exactly at 4 KB)
    shift = lambda c: c if c < 16 else 16 + (c & 15) if c >= 240 else c + 16       # NTSC: the next hue, as in theme_step
    banks[at + 5] = bytes(16) + title + bytes(shift(c[i]) for i in range(3) for c in cols)
    s = '; made by tools/make_data.py\n'
    for k, v in dict(CLEAR_BANK=at, CLEAR_BANK2=at + 4, ROCK_BANK=at + 2, TITLE_BANK=at + 3, TITLE_BANK2=at + 5, TITLE_LINES=len(cols), COL=COL, pt=PT, pb=PB, RMAX=RMAX, RADIUS0=R0,
                     STEPS=ref['steps'], MIDX=MIDX, MIDY=MIDY, NROCKS=len(ROCKS)).items():
        s += f'{k} = {v}\n'
    sec = [ref['sectors'].get(k) for k in vg.KINDS[14:]]
    s += '.macro waves_count\n        dta ' + ','.join(str(w['count']) if w else '0' for w in sec) + '\n.endm\n'
    (GEN / 'equ.asm').write_text(s)

    t = vg.collision_tables(ref)
    t += dta('shipy', [round(R0 * .92 * k / ref['steps'] * 2) for k in range(ref['steps'] + 1)])     # in lines of the screen
    for colour in (1, 2, 3):
        rows = [where[colour, max(2, r)] for r in range(RMAX + 1)]
        t += dta(f'ci{colour}_b', [b for b, _ in rows]) + dta(f'ci{colour}_l', [a & 255 for _, a in rows]) + dta(f'ci{colour}_h', [a >> 8 for _, a in rows])
    t += 'dw_l dta ' + ','.join(f'l(dw{r})' for r in range(RMAX + 1)) + '\ndw_h dta ' + ','.join(f'h(dw{r})' for r in range(RMAX + 1)) + '\n'
    t += dta('ro_l', [a & 255 for a, _ in index]) + dta('ro_h', [0xa0 + (a >> 8) for a, _ in index]) + dta('ro_w', [w for _, w in index])
    t += dta('ro_n', ROCKS)
    th = themes()
    for i, n in enumerate(('th_line', 'th_edge', 'th_glass', 'th_flash')):
        t += dta(n, [r[i] for r in th])
    rng, stars = np.random.RandomState(7), []               # outside of the porthole, where nothing is ever cleared
    while len(stars) < 44:
        x, y = rng.randint(0, 128), rng.randint(0, H)
        if math.hypot(x - MIDX, y - MIDY) > CLEAR_R + 5 and all(abs(x - a) + abs(y - b) > 6 for a, b, _ in stars):
            stars.append((x, y, int(rng.choice([1, 1, 2, 3]))))
    t += dta('star_y', [0x40 + y for _, y, _ in stars]) + dta('star_x', [x >> 2 for x, _, _ in stars])
    t += dta('star_b', [c << (6 - 2 * (x & 3)) for x, _, c in stars]) + f'NSTARS = {len(stars)}\n'
    art = ship_art()
    for p in range(4):
        t += dta(f'ship{p}', [v for look in art for v in look[p]])
    (GEN / 'rules.asm').write_text(in_gaps(t))

    t = '        .align $100\n'
    t += dta('sintab', [min(255, round(256 * math.sin(i / 1024 * TAU))) for i in range(256)])
    t += dta('costab', [min(255, round(256 * math.cos(i / 1024 * TAU))) for i in range(256)])
    t += dta('smooth', vg.SMOOTH) + dta('sin8', [round(127 * math.sin(i / 256 * TAU)) for i in range(256 + 64)])
    rcp = [0, 65535] + [round(65536 / i) for i in range(2, 128)]
    t += dta('rcp_l', [v & 255 for v in rcp]) + dta('rcp_h', [v >> 8 for v in rcp])
    q = [48 / (48 + i * 4 * vg.U) for i in range(512)]
    t += dta('zrad', [round(R0 * x) for x in q]) + dta('zbend', [min(255, round(256 * (1 - x) ** 2)) for x in q])
    t += dta('zneg', [min(255, round(R0 * 48 / (48 - i * 4 * vg.U))) for i in range(64)])
    (GEN / 'tables.asm').write_text(t)
    (GEN / 'masks.bin').write_bytes(mask_tables())
    print('colours', ' '.join('%02x/%02x/%02x' % r[:3] for r in th))
    print('circles: %d banks, clear %d bytes, rocks %d, title %d' % (len(circles), len(clear_code(0)), len(rocks), len(title)))
    return banks


if __name__ == '__main__':
    main()
