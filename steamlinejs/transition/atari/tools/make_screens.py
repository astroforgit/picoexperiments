#!/usr/bin/env python3
"""Packs art/title.png, art/font_big.png and art/font_small.png into assets/title.bin and assets/font-*.bin.

title.bin is loaded under the operating system ROM: 24 pages picture (ANTIC mode E, 148 lines), then four pages of
colours, one byte per line: COLPF0, COLPF1, COLPF2, COLBK.  COLPF0 = 0 marks a line whose rainbow the program makes."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ART, OUT = ROOT / 'art', ROOT / 'assets'
W, H, LOGO_ROWS = 160, 148, 52
LOGO = (255, 0, 255)
PAL = [[tuple(bytes.fromhex(c)) for c in line.split()] for line in (ROOT / 'tools/pal_colours.txt').read_text().splitlines()[1:]]


def distance(a, b):
    r = (a[0] + b[0]) / 512
    return (2 + r) * (a[0] - b[0]) ** 2 + 4 * (a[1] - b[1]) ** 2 + (3 - r) * (a[2] - b[2]) ** 2


def atari(rgb, cache={}):
    if rgb not in cache:
        cache[rgb] = min((distance(rgb, PAL[h][l]), h * 16 + l * 2) for h in range(16) for l in range(8))[1]
        if cache[rgb] == 0:
            cache[rgb] = 0x100               # black; 0 is the mark for the rainbow
    return cache[rgb]


def title():
    im = Image.open(ART / 'title.png').convert('RGB')
    assert im.size == (W, H), im.size
    bitmap, tables, last = bytearray(), [bytearray(256) for _ in range(4)], [0x100] * 4
    rows = [[-1 if p == LOGO else atari(p) for p in (im.getpixel((x, y)) for x in range(W))] for y in range(H)]
    logo = [y for y in range(H) if -1 in rows[y]]
    for y, row in enumerate(rows):
        regs = [None] * 4                    # PF0 PF1 PF2 BK
        colours = set(row)
        inside = logo and logo[0] <= y <= logo[-1]
        assert len(colours) + (inside and -1 not in colours) <= 4, 'row %d: too many colours' % y
        if inside:
            regs[0] = -1
            colours.discard(-1)
        edge = max((row[0], row[-1]), key=row.count)
        if edge in colours:
            regs[3] = edge
            colours.discard(edge)
        for r in range(3):                   # the same register as in the line above, if possible
            if regs[r] is None and last[r] in colours:
                regs[r] = last[r]
                colours.discard(last[r])
        for c in sorted(colours, key=row.count, reverse=True):
            regs[regs.index(None)] = c
        regs = [last[r] if c is None else c for r, c in enumerate(regs)]
        if regs[0] == -1 and not inside:
            regs[0] = 0x100
        last = regs
        value = {}
        for r in (0, 1, 2, 3):
            value.setdefault(regs[r], (1, 2, 3, 0)[r])
        value[regs[3]] = 0 if edge == regs[3] else value[regs[3]]
        for x in range(0, W, 4):
            a, b, c, d = (value[v] for v in row[x:x + 4])
            bitmap.append(a << 6 | b << 4 | c << 2 | d)
        for r in range(4):
            tables[r][y] = max(regs[r], 0) & 0xff
        if regs[0] == 0x100:
            tables[0][y] = 1                 # black, but no rainbow (bit 0 is not wired)
    bitmap += bytes(24 * 256 - len(bitmap))
    (OUT / 'title.bin').write_bytes(bitmap + b''.join(map(bytes, tables)))


def font_big():
    im = Image.open(ART / 'font_big.png').convert('RGB')
    code = {(0, 0, 0): 0, (255, 0, 255): 1, (240, 240, 240): 2, (40, 60, 140): 3}
    out = bytearray()
    for g in range(im.width // 8):
        for y in range(16):
            v = [code[im.getpixel((g * 8 + x, y))] for x in range(8)]
            out += bytes((v[0] << 6 | v[1] << 4 | v[2] << 2 | v[3], v[4] << 6 | v[5] << 4 | v[6] << 2 | v[7]))
    assert len(out) == 42 * 32
    (OUT / 'font-big.bin').write_bytes(out)


def font_small():
    im = Image.open(ART / 'font_small.png').convert('L')
    out = bytes(sum((im.getpixel((g * 8 + x, y)) > 127) << 7 - x for x in range(8)) for g in range(64) for y in range(8))
    (OUT / 'font-small.bin').write_bytes(out)


title()
font_big()
font_small()
