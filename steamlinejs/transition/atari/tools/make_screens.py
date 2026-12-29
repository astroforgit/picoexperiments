#!/usr/bin/env python3
"""Packs art/title.png into assets/title.bin; tiles/*.png, art/font_big.png and story.txt into assets/hidden.bin.

title.bin is loaded under the operating system ROM: 24 pages picture (ANTIC mode E, 148 lines), then four pages of
colours, one byte per line: COLPF0, COLPF1, COLPF2, COLBK.  COLPF0 = 0 marks a line whose rainbow the program makes."""
import sys
import textwrap
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
ART, OUT = ROOT / 'art', ROOT / 'assets'
W, H = 160, 148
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
    return out


POLISH = 'ąćęłńóśźżĄĆĘŁŃÓŚŹŻ'                   # characters 64-81 of the text font, made by TextFont in screens.asm


def code(c):
    return 64 + POLISH.index(c) if c in POLISH else ord(c) - 32 if ord(c) < 96 else ord(c)


def story():
    """Pages of at most 8 lines with 38 letters: screen codes, $FE = next line, $FF = end of the page."""
    pages = (ROOT / 'story.txt').read_text(encoding='utf-8').strip().split('\n\n')
    out, at = bytearray(), []
    for page in pages:
        lines = [l for part in page.split('\n') for l in textwrap.wrap(part, 38, break_on_hyphens=False)]
        assert len(lines) <= 8, (len(lines), page)
        at.append(len(out))
        out += b'\xfe'.join(bytes(map(code, l)) for l in lines) + b'\xff'
    return out, at


def tiles():
    """72 tiles: 48 bytes each, three strips of 16 lines; and a bit for each block of 4x8 that needs the fourth colour."""
    sys.path.insert(0, str(ROOT / 'tiles'))
    from spec import COLOURS, TILES
    value = {COLOURS[n]: v for n, v in (('floor', 0), ('yellow', 1), ('green', 2), ('dark', 3), ('blue', 3), ('orange', 3))}
    special = {COLOURS['blue'], COLOURS['orange']}
    data, attr, inc, n = bytearray(), [], [], 0
    for name, frames in TILES.items():
        inc.append('T_%s = %d' % (name.upper(), n))
        im = Image.open(ROOT / 'tiles' / (name + '.png')).convert('RGB')
        for f in range(frames):
            bits = 0
            for strip in range(3):
                for y in range(16):
                    p = [im.getpixel((f * 12 + strip * 4 + x, y)) for x in range(4)]
                    if special & set(p):
                        bits |= 1 << strip * 2 + y // 8
                    data.append(value[p[0]] << 6 | value[p[1]] << 4 | value[p[2]] << 2 | value[p[3]])
            attr.append(bits)
            n += 1
    assert n == 72, n
    return data, attr, inc


title()
font = font_big()
data, attr, inc = tiles()
text, pages = story()
assert len(font) + len(text) <= 0xbf0
# loaded to $4000, moved under the ROM: tiles to $C000, letters to $F400, the story behind them
(OUT / 'hidden.bin').write_bytes(bytes(data).ljust(0xe00, b'\0') + (font + text).ljust(0xc00, b'\0'))
with open(ROOT / 'screens.inc', 'w') as f:
    f.write('; made by tools/make_screens.py\n' + '\n'.join(inc) + '\nSTORY_PAGES = %d\n' % len(pages))
    f.write('tile_attr dta ' + ','.join(map(str, attr)) + '\n')
    for part, op in (('lo', 'l'), ('hi', 'h')):
        f.write('story_%s dta %s\n' % (part, ','.join('%s(STORY+%d)' % (op, a + len(font) - 0x500) for a in pages)))
print('%d tiles, story %d bytes' % (len(attr), len(text)))
