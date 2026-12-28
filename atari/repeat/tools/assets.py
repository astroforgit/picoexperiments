#!/usr/bin/env python3
"""Convert the original Repeat pictures and levels for the Atari:
gen/data.bin (VRAM upload stream) and gen/tables.asm."""
import json, struct
from collections import Counter
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
ORIG, GEN = ROOT / 'original', ROOT / 'gen'
W, H, CELL, GX, GY = 320, 224, 20, 14, 32
TEAL, LINE = (0x95, 0xCF, 0xC8), (0x74, 0x78, 0x57)
SIDE, TAG, INK = (0xA5, 0xD8, 0xE2), (0xBC, 0xF5, 0xF4), (0x33, 0x33, 0x33)
BLUE = (0x00, 0x72, 0xBC)
V_TEMPLATE, V_TITLE, V_SPR, V_PAL = 0x40000, 0x64000, 0x12000, 0x7E000
BTN = 30
MAX_MOVES = 8
RINGS = (4, 5, 6, 8)
# Level 22 cannot be solved with the original's 6 commands (tools/rules.py tries
# all 4096 plans); with 8 it can.  Its map is unchanged.
FIX_MOVES = {22: 8}
LZ = Image.LANCZOS


def text(im, xy, s, size, col=INK, anchor='mm'):
    ImageDraw.Draw(im).text(xy, s, col, ImageFont.truetype(str(ORIG / 'Montserrat-Medium.ttf'), size), anchor=anchor)


def smooth(size, bg, paint, k=8):
    """Paint at k times the size, then shrink (anti-aliased shapes)."""
    im = Image.new('RGB', (size[0] * k, size[1] * k), bg)
    paint(ImageDraw.Draw(im), k)
    return im.resize(size, LZ)


def rrect(d, box, r, col):
    x0, y0, x1, y1 = box
    d.rectangle((x0 + r, y0, x1 - r, y1), fill=col)
    d.rectangle((x0, y0 + r, x1, y1 - r), fill=col)
    for x in (x0, x1 - 2 * r):
        for y in (y0, y1 - 2 * r):
            d.ellipse((x, y, x + 2 * r, y + 2 * r), fill=col)


def cell_bg():
    t = Image.new('RGB', (CELL, CELL), TEAL)
    d = ImageDraw.Draw(t)
    d.line((0, 0, CELL - 1, 0), fill=LINE)
    d.line((0, 0, 0, CELL - 1), fill=LINE)
    return t


def art(name, size=None, turn=0):
    im = Image.open(ORIG / (name + '.png')).convert('RGBA')
    im = im.crop(im.getchannel('A').getbbox())
    if turn:
        im = im.rotate(turn, Image.BICUBIC, expand=True)
    return shrink(im, size) if size else im


def shrink(im, size):
    """Resize with premultiplied alpha (no dark or white edges)."""
    a = np.asarray(im.convert('RGBA')).astype(np.float32) / 255
    a = np.dstack([a[..., :3] * a[..., 3:], a[..., 3]])
    ch = [np.asarray(Image.fromarray(a[..., i], 'F').resize(size, Image.BOX if im.width > 4 * size[0] else LZ)) for i in range(4)]
    al = np.clip(ch[3], 0, 1)
    rgb = [np.clip(c / np.maximum(al, 1e-3), 0, 1) for c in ch[:3]]
    return Image.fromarray((np.dstack(rgb + [al]) * 255).round().astype(np.uint8), 'RGBA')


# colours of the plan's steps: the first six are the original's, 7 and 8 go on
SHADE = [(0x9A, 0xE7, 0xCB), (0x83, 0xDB, 0xBB), (0x74, 0xC8, 0xA9), (0x52, 0x9F, 0x83), (0x46, 0x8B, 0x72),
         (0x2E, 0x76, 0x5C), (0x22, 0x60, 0x50), (0x18, 0x48, 0x40)]
FACE = (0xBF, 0xF5, 0xE0)


def ring_piece(n, i):
    """Angles of piece i of an n-piece ring, clockwise as in the original."""
    mid = (225 if n == 4 else 90) + 360 / n * i
    half = 180 / n - (0 if n == 4 else 4)
    return mid - half, mid + half


def ring(size, n, pieces, face=None, bg=None):
    """RGBA picture of ring pieces {index: colour} (drawn 8 times as large)."""
    k = 8
    im = Image.new('RGBA', (size * k, size * k), (0, 0, 0, 0) if bg is None else bg + (255,))
    d = ImageDraw.Draw(im)
    t = size * .1
    for i, col in pieces.items():
        lo, hi = ring_piece(n, i)
        d.pieslice((0, 0, size * k - 1, size * k - 1), lo, hi, fill=col + (255,))
    hole = (t * k, t * k, (size - t) * k, (size - t) * k)
    d.ellipse(hole, fill=(0, 0, 0, 0) if face is None else face + (255,))
    return shrink(im, (size, size))


def main():
    GEN.mkdir(exist_ok=True)
    full, cut = {}, {}                      # opaque / transparent sprites

    # ---- cells (sizes: the original's sprite scales, 20 pixels per cell)
    big = art('GameJam-02_23').resize((240, 240), LZ)
    for f in range(4):                      # 24 teeth: 15 degrees per tooth
        r = shrink(big.rotate(-f * 15 / 4, Image.BICUBIC), (20, 20))
        t = cell_bg()
        t.paste(r, (0, 0), r)
        full['saw%d' % f] = t
    t = cell_bg()
    w = art('Wall_Plan_de_travail_1', (18, 18))
    t.paste(w, (1, 1), w)
    full['crate'] = t
    t = cell_bg()
    w = art('GameJam-02_25', (11, 20))
    t.paste(w, (5, 0), w)
    full['flag'] = t
    cut['die'] = art('GameJam-02_24', (13, 12))
    cut['robot'] = art('GameJam-02_22', (17, 21))

    # ---- arrow buttons with a ring of 4, 5, 6 or 8 pieces; coloured pieces
    turns = (0, -90, 180, 90)               # up right down left
    for n in RINGS:
        for a in range(4):
            r = ring(BTN, n, {i: (255, 255, 255) for i in range(n)}, FACE)
            t = Image.new('RGB', (BTN, BTN), SIDE)
            t.paste(r, (0, 0), r)
            w = art('GameJam-02_0', (7, 15) if a % 2 == 0 else (15, 7), turns[a])
            t.paste(w, ((BTN - w.width) // 2, (BTN - w.height) // 2), w)
            full['btn%d_%d' % (n, a)] = t
        for i in range(n):
            cut['ring%d_%d' % (n, i)] = ring(BTN, n, {i: SHADE[i]})
    # ---- the plan under the board: slot = colour of the step, live = running
    for i in range(MAX_MOVES + 1):
        live = i == MAX_MOVES
        face = (0xFF, 0xC8, 0x3C) if live else SHADE[i]
        t = smooth((20, 20), TEAL, lambda d, k: (
            d.ellipse((k, k, 19 * k, 19 * k), fill=(255, 255, 255)),
            d.ellipse((2.6 * k, 2.6 * k, 17.4 * k, 17.4 * k), fill=face)))
        full['live' if live else 'slot%d' % i] = t
    for a in range(4):
        cut['arrow%d' % a] = art('GameJam-02_0', (5, 11) if a % 2 == 0 else (11, 5), turns[a])
    full['empty'] = smooth((20, 20), TEAL, lambda d, k: (
        d.ellipse((k, k, 19 * k, 19 * k), fill=TAG), d.ellipse((2.6 * k, 2.6 * k, 17.4 * k, 17.4 * k), fill=TEAL)))
    for n in range(10):
        t = Image.new('RGB', (7, 11), TAG)
        text(t, (3.5, 5.5), str(n), 11)
        full['digit%d' % n] = t
    full['blank'] = Image.new('RGB', (7, 11), TAG)

    # ---- panels
    def panel(size, lines, bg=TEAL, face=TAG, edge=INK):
        p = smooth(size, bg, lambda d, k: (
            rrect(d, (0, 0, size[0] * k - 1, size[1] * k - 1), 7 * k, edge),
            rrect(d, (k, k, (size[0] - 1) * k - 1, (size[1] - 1) * k - 1), 6 * k, face)), 4)
        for y, s, n, col in lines:
            text(p, (size[0] / 2, y), s, n, col)
        return p
    full['p_intro'] = panel((232, 102), [
        (15, 'Welcome, in this game your goal is to take the', 9, INK), (28, 'dice and to bring it to the flag.', 9, INK),
        (43, 'For that, you can choose a few actions that will', 9, INK), (56, 'be played indefinitely until you win or restart', 9, INK),
        (69, 'the level. Good Luck!', 9, INK), (87, 'Press fire', 10, BLUE)])
    full['p_next'] = panel((130, 36), [(17, 'Next level !', 17, INK)])
    full['p_try'] = panel((130, 36), [(17, 'Try Again', 17, INK)])
    full['p_end'] = panel((130, 36), [(17, 'End !', 17, INK)])
    # the box under the arrows: counter, Start + Reset program, Reset level
    lit = (0xFF, 0xE4, 0x8A)
    full['b_count'] = panel((48, 54), [(38, 'Moves', 10, INK)], SIDE, TAG, TAG)
    for sel in range(2):
        t = Image.new('RGB', (48, 54), SIDE)
        t.paste(panel((48, 22), [(10.5, 'Start', 11, INK)], SIDE, TAG if sel else lit, TAG if sel else INK), (0, 0))
        t.paste(panel((48, 29), [(9, 'Reset', 9, INK), (19, 'program', 9, INK)], SIDE, lit if sel else TAG, INK if sel else TAG), (0, 25))
        full['b_start%d' % sel] = t
    full['b_reset'] = panel((48, 54), [(20, 'Reset', 11, INK), (34, 'level', 11, INK)], SIDE, lit, INK)

    # ---- the play screen without a level
    tpl = Image.new('RGB', (W, H), TEAL)
    d = ImageDraw.Draw(tpl)
    d.rectangle((268, 0, W, H), fill=SIDE)
    for c in range(13):
        d.line((GX + c * CELL, GY, GX + c * CELL, GY + 8 * CELL), fill=LINE)
    for r in range(9):
        d.line((GX, GY + r * CELL, GX + 12 * CELL, GY + r * CELL), fill=LINE)

    def tag(im, x, y, w, h, bg):
        im.paste(smooth((w, h), bg, lambda d, k: rrect(d, (0, 0, w * k - 1, h * k - 1), 7 * k, TAG)), (x, y))
    tag(tpl, 94, 4, 80, 23, TEAL)
    text(tpl, (103, 15), 'Levels :', 11, anchor='lm')
    tag(tpl, 270, -8, 48, 36, SIDE)
    for name, x in (('GameJam-02_20', 274), ('GameJam-02_19', 297)):
        w = art(name, (18, 17))
        tpl.paste(w, (x, 5), w)

    # ---- title
    ti = Image.new('RGB', (W, H), TEAL)
    tag(ti, 40, 4, 240, 142, TEAL)
    logo = art('RoBot_Plan_de_travail_2')
    w = shrink(logo, (round(logo.width * 134 / logo.height), 134))
    ti.paste(w, (160 - w.width // 2, 8), w)
    for y in (151, 172):
        tag(ti, 105, y, 110, 19, TEAL)
    text(ti, (125, 160), 'Level', 11, anchor='lm')
    text(ti, (125, 181), 'Speed x', 11, anchor='lm')
    d = ImageDraw.Draw(ti)
    d.polygon([(111, 160), (117, 155), (117, 165)], fill=INK)
    d.polygon([(209, 160), (203, 155), (203, 165)], fill=INK)
    d.polygon([(114, 176), (110, 180), (118, 180)], fill=INK)
    d.polygon([(114, 187), (110, 183), (118, 183)], fill=INK)
    text(ti, (160, 198), 'By CoalStudio: Xantos, Teminal, Wirare, Narwhal', 9)
    text(ti, (160, 213), 'VBXE VERSION BY ASTROFOR', 9, (0x00, 0x50, 0x9C))

    # ---- one palette for everything; index 0 = transparent
    flat = {}
    for n, im in cut.items():
        a = np.asarray(im).astype(float)
        al = a[..., 3:] / 255
        flat[n] = ((a[..., :3] * al + np.array(TEAL) * (1 - al)).round().astype(np.uint8), a[..., 3] > 100)
    pics = {'template': np.asarray(tpl), 'title': np.asarray(ti)}
    pics.update({n: np.asarray(i.convert('RGB')) for n, i in full.items()})
    cnt = Counter()
    for a in list(pics.values()) + [f[0] for f in flat.values()]:
        cnt.update(map(tuple, (a & 0xFE).reshape(-1, 3)))
    keep = [tuple(v & 0xFE for v in c) for c in ((0xC4, 0x28, 0x2D), (0x55, 0xF0, 0xFF), (0x42, 0x21, 0x0B))]   # saw, flag, pole
    common = keep + [c for c, _ in cnt.most_common(107) if c not in keep]
    rest = np.array([c for c in cnt if c not in set(common)], np.uint8)
    pal = common[:]
    if len(rest):
        q = Image.fromarray(rest[None], 'RGB').quantize(140, Image.MEDIANCUT)
        p = np.array(q.getpalette()[:140 * 3]).reshape(-1, 3)
        pal += [tuple(x) for x in p[:140]]
    pal = np.array(pal[:255]).astype(int)

    def index(a):
        f = (a & 0xFE).reshape(-1, 3).astype(int)
        u, inv = np.unique(f, axis=0, return_inverse=True)
        near = np.array([np.abs(pal - c).sum(1).argmin() + 1 for c in u], np.uint8)
        return near[inv.ravel()].reshape(a.shape[:2])
    out = []                                # (address, bytes)
    out.append((V_TEMPLATE, index(pics['template']).tobytes()))
    out.append((V_TITLE, index(pics['title']).tobytes()))
    order = ['saw0', 'saw1', 'saw2', 'saw3', 'crate', 'flag', 'die', 'robot', 'empty', 'live'] + \
        ['slot%d' % i for i in range(MAX_MOVES)] + ['arrow%d' % i for i in range(4)] + \
        ['digit%d' % i for i in range(10)] + ['blank'] + \
        ['btn%d_%d' % (n, i) for n in RINGS for i in range(4)] + ['ring%d_%d' % (n, i) for n in RINGS for i in range(n)] + \
        ['b_count', 'b_start0', 'b_start1', 'b_reset', 'p_next', 'p_try', 'p_end', 'p_intro']
    assert set(order) == set(full) | set(cut)
    p, sheet, info = V_SPR, bytearray(), []
    for n in order:
        if n in flat:
            a = index(flat[n][0])
            a[~flat[n][1]] = 0
        else:
            a = index(pics[n])
        info.append((n, p, a.shape[1], a.shape[0], int(n in flat)))
        sheet += a.tobytes()
        p += a.size
    assert p <= V_TEMPLATE, hex(p)
    out.append((V_SPR, bytes(sheet)))
    pb = np.zeros((256, 3), np.uint8)
    pb[1:1 + len(pal)] = pal
    out.append((V_PAL, pb.tobytes()))

    # ---- upload stream: commands of vbxe.asm UPLOAD, split into segments
    segs = []
    for addr, data in out:
        q = 0
        while q < len(data):
            n = min(len(data) - q, 0x8000)
            while True:
                enc = rle(data[q:q + n])
                if len(enc) <= 0xF00:
                    break
                n = max(1, min(n - 1, int(n * 0xE00 / len(enc))))
            segs.append(bytes([1]) + struct.pack('<I', addr + q)[:3] + bytes([3]) + struct.pack('<H', n) + enc + b'\0')
            q += n
    (GEN / 'data.bin').write_bytes(b''.join(struct.pack('<H', len(s)) + s for s in segs))

    # ---- tables
    levels = json.loads((ORIG / 'levels.json').read_text())['levels']
    L = ['; generated by tools/assets.py', 'NLEVELS = %d' % len(levels)] + \
        ['BACK_%s = %d' % (c, v) for c, v in zip('RGB', TEAL)]
    for i, (n, *_r) in enumerate(info):
        L.append('SP_%s = %d' % (n.upper(), i))
    for lab, f in (('spr_0', lambda s: s[1] & 255), ('spr_1', lambda s: s[1] >> 8 & 255), ('spr_2', lambda s: s[1] >> 16),
                   ('spr_w', lambda s: s[2]), ('spr_h', lambda s: s[3]), ('spr_m', lambda s: s[4])):
        L.append(lab + ' dta ' + ','.join(str(f(s)) for s in info))
    # first button / ring sprite for a number of moves
    for lab, pre in (('ringbtn', 'btn'), ('ringseg', 'ring')):
        L.append(lab + ' dta ' + ','.join(('SP_%s%d_0' % (pre.upper(), n)) if n in RINGS else '0' for n in range(9)))
    for b in range(3):
        L.append('mul320_%d' % b)
        for r in range(0, 224, 16):
            L.append(' dta ' + ','.join(str((y * 320 >> 8 * b) & 255) for y in range(r, r + 16)))
    # level: moves, robot, die, flag (cell numbers), 96 cells
    L.append('level_lo dta ' + ','.join('<level%d' % i for i in range(len(levels))))
    L.append('level_hi dta ' + ','.join('>level%d' % i for i in range(len(levels))))
    for i, lv in enumerate(levels):
        m = ''.join(lv['map'])
        moves = FIX_MOVES.get(i + 1, lv['moves'])
        assert len(lv['map']) == 8 and all(len(r) == 12 for r in lv['map']), 'level %d size' % (i + 1)
        assert moves in RINGS and all(m.count(c) == 1 for c in 'RDF'), 'level %d' % (i + 1)
        L.append('level%d dta %d,%d,%d,%d' % (i, moves, m.index('R'), m.index('D'), m.index('F')))
        for r in lv['map']:
            L.append(' dta ' + ','.join({'#': '1', '*': '2'}.get(c, '0') for c in r))
    (GEN / 'tables.asm').write_text('\n'.join(L) + '\n')
    print('%d levels, %d sprites, %d colours, %d bytes packed' % (len(levels), len(info), len(pal), sum(map(len, segs))))
    show = Image.new('RGB', (640, 224))
    pr = Image.fromarray(pb[index(pics['template'])]); show.paste(pr, (0, 0))
    show.paste(Image.fromarray(pb[index(pics['title'])]), (320, 0))
    sh = Image.new('RGB', (640, 300), (200, 120, 160))
    x = y = hh = 0
    for n, im in list(full.items()) + list(cut.items()):
        if x + im.width > 640:
            x, y, hh = 0, y + hh + 2, 0
        sh.paste(im, (x, y), im if im.mode == 'RGBA' else None)
        x, hh = x + im.width + 2, max(hh, im.height)
    sh.resize((1280, 600), Image.NEAREST).save(GEN / 'sprites.png')
    show.resize((1280, 448), Image.NEAREST).save(GEN / 'preview.png')


def rle(b):
    """marker, then literals; marker n v = run, marker 0 = the marker itself"""
    c = Counter(b)
    mk = min(range(256), key=lambda v: c.get(v, 0))
    o, i = bytearray([mk]), 0
    while i < len(b):
        j = i
        while j < len(b) and b[j] == b[i] and j - i < 255:
            j += 1
        if j - i >= 4:
            o += bytes([mk, j - i, b[i]])
        else:
            for v in b[i:j]:
                o += bytes([mk, 0]) if v == mk else bytes([v])
        i = j
    return bytes(o)


if __name__ == '__main__':
    main()
