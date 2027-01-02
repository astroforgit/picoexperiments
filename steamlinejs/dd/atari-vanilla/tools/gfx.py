"""Pictures of the NES game as tables for the stock Atari.

A NES tile (8 x 8) becomes one byte by eight lines of ANTIC mode E. The NES
colours of a tile are black, light, middle, dark (0-3): they map to background,
PF0, PF1 and PF2. Sprites: 1 is black, 2 the clothes (a player of the PMG, or
PF1 where no player is free), 3 the light skin (PF0).
"""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
FULL = ROOT.parent / 'atari-full'
sys.path.insert(0, str(FULL / 'tools'))
from nesmodel import load_chr, nes_palette_rgb  # noqa: E402

CHR = load_chr()
ATARI = [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))
         for line in (ROOT / 'data/pal_colours.txt').read_text().splitlines() if line[:1] != '#' for c in line.split()]


def nearest():
    """NES colour -> Atari colour register value."""
    rgb = nes_palette_rgb()

    def lab(c):
        y = .299 * c[0] + .587 * c[1] + .114 * c[2]
        return y, (c[0] - y) * .9, (c[2] - y) * .8
    at = [lab(c) for c in ATARI]
    out = []
    for i in range(64):
        c = lab(rgb[3 * i:3 * i + 3])
        out.append(2 * min(range(128), key=lambda k: sum((a - b) ** 2 for a, b in zip(c, at[k]))))
    return out


RANK, INV = (0, 3, 2, 1), (0, 3, 2, 1)      # NES index <-> brightness


def bg_tile(t):
    """Two NES pixels -> one mode E pixel; halves are dithered."""
    out = []
    for y in range(8):
        v = 0
        for x in range(4):
            a, b = RANK[t[y * 8 + 2 * x]], RANK[t[y * 8 + 2 * x + 1]]
            s, odd = a + b, (x + y) & 1
            r = s // 2 if s % 2 == 0 else s // 2 + odd
            if {a, b} == {0, 3}:
                r = 3 if odd else 1
            v = v << 2 | INV[r]
        out.append(v)
    return out


def sprite_tile(t):
    out = []
    for y in range(8):
        v = 0
        for x in range(4):
            a, b = t[y * 8 + 2 * x], t[y * 8 + 2 * x + 1]
            odd = (x + y) & 1
            if a == b:
                r = a
            elif 0 in (a, b):
                r = max(a, b)
            elif 1 in (a, b):
                r = max(a, b) if odd or max(a, b) == 3 else 1
            else:
                r = 3
            v = v << 2 | r
        out.append(v)
    return out


def hflip(v):
    return (v & 3) << 6 | (v & 12) << 2 | (v & 48) >> 2 | v >> 6


def weight(t):
    n = sum(1 for p in t if p)
    return 0 if n < 6 else 1 if n < 24 else 2 if n < 48 else 3


def by_line(tiles):
    """256 tiles of 8 bytes -> line 0 of every tile, line 1 of every tile ..."""
    return bytes(tiles[t][k] for k in range(8) for t in range(256))


def charset(bank):
    """Tiles $C0-$FF as ANTIC 2 characters; $C0 (never text) is the blank."""
    out = bytearray()
    for t in range(0xC0, 0x100):
        for y in range(8):
            out.append(0 if t < 0xD0 else sum((CHR[bank][t][y * 8 + x] != 0) << (7 - x) for x in range(8)))
    return bytes(out)


def bg_set(bank):
    tiles = [bg_tile(t) for t in CHR[bank]]
    return by_line(tiles), charset(bank), bytes(weight(t) for t in CHR[bank])


def sprite_source(bank):
    tiles = [sprite_tile(t) for t in CHR[bank]]
    return by_line(tiles) + by_line([[hflip(v) for v in t] for t in tiles])


def sprite_tables(shift):
    """Masks and values of a source byte moved right by SHIFT pixels: left and right byte."""
    tabs = [bytearray(256) for _ in range(9)]
    for v in range(256):
        px = [v >> (6 - 2 * i) & 3 for i in range(4)]
        for k, colours in ((0, None), (2, {1: 0, 2: 0, 3: 1}), (4, {1: 0, 2: 2, 3: 1})):
            w = 0
            for i, p in enumerate(px):
                bits = (0 if p else 3) if colours is None else colours[p] if p else 0
                w |= bits << (14 - 2 * (i + shift))
            if colours is None:
                for i in range(8):
                    if not shift <= i < shift + 4:
                        w |= 3 << (14 - 2 * i)
            tabs[k][v], tabs[k + 1][v] = w >> 8, w & 255
        cloth = sum((p == 2) << (3 - i) for i, p in enumerate(px))
        both = sum((p >= 2) << (3 - i) for i, p in enumerate(px))
        tabs[6][v], tabs[7][v], tabs[8][v] = cloth << 4, cloth, both << 4
    return b''.join(tabs)
