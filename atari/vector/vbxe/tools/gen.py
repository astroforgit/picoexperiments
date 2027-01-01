"""Everything the program gets from the PC: blitter chains, rule tables, palettes, sprites.

The chains are the vector engine.  A chain is one list of blitter blocks (BCB) that first copies the parameters which the
6502 wrote (arrays in PAR) into its own later blocks, then computes the lines of every shape with COPY and ADD blits from
the tables of circles and slopes, and then draws them.  See README.md, "The vector engine".
"""
import json
import math
import struct
import subprocess
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
GEN = ROOT / 'gen'
TAU = math.tau

# ---------------------------------------------------------------- video memory
FB = 0x00000            # two pictures of 256 x 200, one per 64 KB bank (lines 200-255: out of sight, for hidden things)
TM = 0x20000            # 256 pages: slope f/256 * i for i < 128, then k * i for i < 128
DX = 0x30000            # page r: -half width of the lines of a disc with radius r
DY = 0x50000            # page r: y of these lines
RAMP = 0x4ff00          # 0, 1, 2 ... 255
ROWS = 0xf000           # line arrays: left/right edges in bank 3, width in 4, y in 5, colour in 7
SPR = 0x60000           # sprites, 256 bytes a line: logo 0-47, panel 48-103, ships 104-151
HUD = 0x69800           # 256 x 16
CHAIN_A = 0x6a800
CHAIN_B2 = 0x40000
PAR = 0x7e000           # parameters; the 6502 sees this 4 KB bank all the time
XDL = 0x7e800
THEME_AT = 0x7d000        # 10 * 128 colours
FLASH_AT = 0x7df00

# ---------------------------------------------------------------- capacity
RINGS = 9               # discs: rim and inside of each ring
RING_CAP = [200, 160, 108, 82, 64, 54, 46, 40, 36]
LINES, LINE_ROWS = 56, 1024
BATCH_E = [48, 28, 20]  # edges, polygons, lines of the near obstacle and of the two behind it
BATCH_P = [12, 8, 8]
BATCH_R = [400, 240, 160]
# discs of chain B2 by slot: far 2 (body, 4 holes), far 1 (body, inside of its edge, 4 holes), near (body, light, 4 holes)
COMET = 8                   # discs of the explosion; the first four are also the marks at the way through
B2CAP = [64, 48, 22, 22, 22, 96, 96, 64, 32, 32, 32, 160, 114, 106, 54, 54, 54]
D_FAR2, D_FAR1, D_NEAR = 0, 5, 11
O, D, F, ABS = 0x40, 0x10, 0x20, 0x80
SPRITES = 6                 # ship, logo, panel, three strips of the title's pilot
BRICKS = [3, 3, 4, 6, 8, 9, 11, 13, 15, 17]    # their size by the radius of the tunnel / 8; on the sheet of the ships at x = 160
BRICKS_LARGE = [21, 21, 21, 25]        # for those that pass the eye, beside the tables of discs in bank 3
PILOT = ((DY + 0x100 + 200, 56), (DY + 0x100 + 200 + 76 * 256, 56), (DX + 0x100 + 200, 52))     # (beside the tables of discs)
COPY, TRANS, ADD, OR, AND, XOR = range(6)


class Chain:
    """Blocks in order.  parts: ('raw', bytes) or ('rep', bytes of one record, count)"""
    def __init__(self, base):
        self.base = self.at = base
        self.parts = []
        self.blocks = 0

    def put(self, blocks, count=1):
        rec = b''.join(blocks)
        at = self.at
        if count > 1:
            self.parts.append(['rep', rec, count])
        elif self.parts and self.parts[-1][0] == 'raw':
            self.parts[-1][1] += rec
        else:
            self.parts.append(['raw', rec])
        self.at += len(rec) * count
        self.blocks += len(blocks) * count
        return at

    def end(self):
        """The last block ends the chain: an invisible point."""
        b = bytearray(bcb(dst=FB + 0xfff8))
        b[20] &= ~8
        self.put([bytes(b)])


def bcb(src=0, ssy=0, ssx=0, dst=0, dsy=0, dsx=1, w=1, h=1, mask=0, xor=0, mode=COPY):
    assert 1 <= w <= 512 and 1 <= h <= 256 and -128 <= dsx <= 127 and -128 <= ssx <= 127 and -4096 <= dsy <= 4095
    return struct.pack('<HBhbHBhbHBBBBBBB', src & 0xffff, src >> 16, ssy, ssx, dst & 0xffff, dst >> 16, dsy, dsx,
                       w - 1, h - 1, mask, xor, 0, 0, 0, mode | 8)


SRC_LO, SRC_MID, SRC_HI, DST_LO, DST_MID, DST_HI, W_LO, H_, XOR_, CTRL = 0, 1, 2, 6, 7, 8, 12, 14, 16, 20


class Par:
    """Names and addresses of the parameter arrays."""
    def __init__(self):
        self.names, self.at = {}, PAR

    def __call__(self, name, n):
        """The same name is always the same address (chain A is built twice)."""
        if name in self.names:
            return self.names[name]
        # an array never crosses a page, so that abs,x takes 5 cycles for a store and 4 for a load
        if (self.at & 255) + n > 256:
            self.at = (self.at | 255) + 1
        self.names[name] = self.at
        self.at += n
        assert self.at <= XDL
        return self.names[name]


par = Par()


def scatter(ch, name, n, rec, field, stride, copies=1, step=21):
    """Parameter array name[0..n) -> byte 'field' of n records from rec (and of the next copies-1 blocks of each)."""
    src = par.names.get(name) or par(name, n)
    return bcb(src=src, ssx=1, dst=rec + field, dsx=stride, dsy=step, w=n, h=copies, mask=255)


def column(rec, n, field, src=None, ssx=1, mask=255, xor=0, mode=COPY):
    """One byte of each of n blocks from rec."""
    out = []
    while n:
        k = min(n, 512)
        out.append(bcb(src=src or 0, ssx=ssx, dst=rec + field, dsx=21, w=k, mask=mask, xor=xor, mode=mode))
        rec, n = rec + 21 * k, n - k
        if src and ssx:
            src += k
    return out


def span(xor=0, mode=COPY, mask=0):
    return bcb(mask=mask, xor=xor, mode=mode)


def disc_setup(caps, rows, colour):
    """Blocks that turn radius, cx, cy (and colour) of each disc into lines.  rows: first line block of every disc."""
    out = []
    for cap, at in zip(caps, rows):
        out += [bcb(src=DX, ssx=1, dst=at + DST_LO, dsx=21, w=cap, mask=255),
                bcb(src=DY, ssx=1, dst=at + DST_MID, dsx=21, w=cap, mask=255),
                bcb(src=DX, ssx=1, dst=at + W_LO, dsx=21, w=cap, mask=255, xor=255)]
        # the width (less one) of x = -h .. h-2 is 2h-2 = ~(-h) * 2
        out += [bcb(src=DX, ssx=1, dst=at + W_LO, dsx=21, w=cap, mask=255, xor=255, mode=ADD),
                bcb(dst=at + DST_LO, dsx=21, w=cap, mode=ADD), bcb(dst=at + DST_MID, dsx=21, w=cap, mode=ADD)]
        if colour:
            out.append(bcb(dst=at + XOR_, dsx=21, w=cap))
    return out


def size(n_blocks):
    return n_blocks * 21


def disc_scatter(ch_at, prefix, n, colour):
    """Blocks that bring the parameters of n discs into their setup blocks at ch_at."""
    per = 7 if colour else 6
    # the destination step is a signed byte, 7 blocks are 147 bytes: go through the records as picture lines instead
    def go(name, field, block, copies=1):
        src = par(name, n) if name not in par.names else par.names[name]
        return bcb(src=src, ssx=0, ssy=1, dst=ch_at + 21 * block + field, dsx=21, dsy=21 * per, w=copies, h=n, mask=255)
    out = [go(prefix + 'r', SRC_MID, 0, 4), go(prefix + 'x', XOR_, 4), go(prefix + 'y', XOR_, 5)]
    if colour:
        out.append(go(prefix + 'c', XOR_, 6))
    return out


LAYERS, LAYER = 4, 16      # stars: three layers that come closer, one that stays; 16 each
STARS = LAYERS * LAYER
SIGNS = 0x3ec00         # signs of X of all stars, then of Y
GLOW = 0x3c000          # page w: a piece of an outline w pixels wide in 6 kinds (every 32 bytes), then a transparent one
SKY = [(0x5a300, 0x5b600), (0x5c900, 0x5dc00), (0x3a300, 0x4e500)]     # pictures 128 x 76, two halves


def star_list():
    """X, Y of the stars (magnitude and sign).  Those that come closer end outside of the picture."""
    rnd = np.random.default_rng(7)
    out = []
    for layer in range(LAYERS):
        for i in range(LAYER):
            while True:
                x, y = rnd.integers(-127, 128, 2)
                r = math.hypot(x, y)
                sector = int((math.atan2(y, x) + math.pi) / TAU * LAYER) % LAYER
                if sector == i and (108 < r if layer < LAYERS - 1 else 30 < r):
                    break
            out.append((int(x), int(y)))
    return out


def chain_a(rec=0x70000):
    """Space (black, a galaxy, stars) and the outlines of the rings."""
    ch = Chain(CHAIN_A)
    fb = par('p_fb', 1)
    n, caps = RINGS, RING_CAP
    total = 2 * sum(caps)
    head_n = 44
    sky = ch.base + size(head_n)
    st = [sky + size(3 + STARS * i) for i in range(7)]      # columns of blocks: 3 for x, 3 for y, drawing
    setup = st[6] + size(STARS)
    first = setup + size(15 * n + 2)
    rows, at = [], first
    for c in caps:
        rows.append(at)
        at += size(2 * c)
    # the lines' parameters are read here too: then the 6502 may write those of the next picture very early
    head = line_scatter(ch, rec)

    def ring(name, field, block):
        return bcb(src=par(name, n), ssx=0, ssy=1, dst=setup + size(block) + field, dsx=21, dsy=size(15), h=n, mask=255)
    for name, field, blocks in (('pa_r', SRC_MID, (0, 2, 7)), ('pa_q', SRC_MID, (3, 5)), ('pa_l', SRC_LO, (3, 5)),
                                ('pa_x', XOR_, (1, 6)), ('pa_y', XOR_, (8,)), ('pa_c', XOR_, (13,)), ('pa_d', XOR_, (14,))):
        head += [ring(name, field, k) for k in blocks]
    for name, field in (('pg_sl', SRC_LO), ('pg_sm', SRC_MID), ('pg_sh', SRC_HI), ('pg_x', DST_LO), ('pg_y', DST_MID)):
        head.append(scatter(ch, name, 2, sky + size(1), field, 21))

    def layer(name, field, column):
        return bcb(src=par(name, LAYERS), ssx=0, ssy=1, dst=st[column] + field, dsx=21, dsy=size(LAYER), w=LAYER, h=LAYERS, mask=255)
    head += [layer('pt_c', SRC_MID, 0), layer('pt_s', SRC_MID, 1), layer('pt_s', SRC_MID, 3), layer('pt_c', SRC_MID, 4),
             layer('pt_col', XOR_, 6), layer('pt_w', W_LO, 6)]
    # the sign of a product: the star's own (V_SIGNS) and that of the sine or cosine, XORed
    head += [bcb(src=par('pt_x', 1), ssx=0, dst=st[2] + XOR_, dsx=21, w=STARS, mask=255),
             bcb(src=par('pt_y', 1), ssx=0, dst=st[5] + XOR_, dsx=21, w=STARS, mask=255)]
    head += [bcb(src=SIGNS, ssx=1, ssy=STARS, dst=st[0] + XOR_, dsx=21, dsy=size(STARS), w=STARS, h=2, mask=255),
             bcb(src=SIGNS, ssx=1, ssy=STARS, dst=st[3] + XOR_, dsx=21, dsy=size(STARS), w=STARS, h=2, mask=255)]
    head.append(bcb(src=par('pt_g', 4), ssx=0, ssy=1, dst=st[0] + XOR_, dsx=21, dsy=size(STARS), w=STARS, h=2, mask=255, mode=XOR))
    head += [bcb(src=par('pt_g', 4) + 2, ssx=0, ssy=1, dst=st[3] + XOR_, dsx=21, dsy=size(STARS), w=STARS, h=2, mask=255, mode=XOR)]
    head += column(sky, 3, DST_HI, src=fb, ssx=0) + column(st[6], STARS, DST_HI, src=fb, ssx=0)
    cover = first - size(2)
    head += column(cover, total + 2, DST_HI, src=fb, ssx=0)
    assert len(head) <= head_n, len(head)
    head += [bcb(dst=FB + 0xfff8)] * (head_n - len(head))
    ch.put(head)
    assert ch.at == sky
    ch.put([bcb(dsy=256, w=256, h=200)] + [bcb(ssy=128, ssx=1, dsy=256, w=128, h=38, mask=255)] * 2)
    stars = star_list()
    for col in range(6):
        y = col >= 3
        out = []
        for i, (sx, sy) in enumerate(stars):
            dst = st[6] + size(i) + (DST_MID if y else DST_LO)
            if col % 3 == 2:
                out.append(bcb(dst=dst, mode=ADD))
            else:
                out.append(bcb(src=TM + abs(sy if col % 3 else sx), dst=dst, mask=255, mode=ADD if col % 3 else COPY))
        assert ch.at == st[col]
        ch.put(out)
    ch.put([span()], STARS)
    assert ch.at == setup
    for cap, l in zip(caps, rows):
        r = l + size(cap)
        t = dict(ssx=1, dsx=21, w=cap, mask=255)
        v = dict(ssx=21, dsx=21, w=cap, mask=255)
        c = dict(dsx=21, w=cap, mode=ADD)
        ch.put([bcb(src=DX, dst=l + DST_LO, **t), bcb(dst=l + DST_LO, **c),         # left: x - h
                bcb(src=DX, dst=l + W_LO, xor=255, **t), bcb(src=DX, dst=l + W_LO, mode=ADD, **t),
                bcb(dst=l + W_LO, xor=1, **c),                                      # width: h - h of the inner disc
                bcb(src=DX, dst=r + DST_LO, xor=255, **t), bcb(dst=r + DST_LO, **c),
                bcb(src=DY, dst=l + DST_MID, **t), bcb(dst=l + DST_MID, **c),
                bcb(src=l + W_LO, dst=l + SRC_MID, xor=GLOW >> 8 & 255, **v), bcb(src=l + W_LO, dst=r + W_LO, **v),
                bcb(src=l + SRC_MID, dst=r + SRC_MID, **v), bcb(src=l + DST_MID, dst=r + DST_MID, **v),
                bcb(dst=l + SRC_LO, dsx=21, w=cap), bcb(dst=r + SRC_LO, dsx=21, w=cap)])
    # pieces that leave the picture on one side come in on the other: two black edges
    assert ch.at == cover
    edges = [bcb(dst=0, dsy=256, w=3, h=200), bcb(dst=253, dsy=256, w=3, h=200)]
    ch.put(edges)
    assert ch.put([bcb(src=GLOW, ssx=1, mask=255, mode=TRANS)], total) == first
    return ch


def glow_table():
    """Kinds of outlines: bright colour and its light for near rings (left and right halves), no light for far ones."""
    out = np.zeros((48, 256), np.uint8)
    for w in range(1, 48):
        m = min(w, 31)
        dim = 0 if w == 1 else max(1, round(m * .28))
        row = [(i < dim) or (2 < w < 8 and i >= m - dim) for i in range(m)]     # from the outside to the middle
        row += [False] * (w >= 8)       # the flat part at the top and bottom: both halves must meet
        for kind, (b, d) in enumerate(((5, 10), (6, 11), (7, 12))):
            for i, dark in enumerate(row):
                out[w, kind * 64 + i] = d if dark else b
                out[w, kind * 64 + 32 + len(row) - 1 - i] = d if dark else b
        for kind, c in ((6, 8), (7, 9)):
            out[w, kind * 32:kind * 32 + len(row)] = c
    return out


def sky_art():
    """Three pictures for the far distance in four shades (1-4): a spiral, a galaxy from the side, a striped sun."""
    out = [np.asarray(Image.open(ROOT / 'art' / f'sky-{i}.png'), dtype=np.uint8) for i in (1, 2, 3)]
    assert all(a.shape == (76, 128) and a.max() <= 4 for a in out)
    return out


def edge_blocks(l_bank):
    """An edge: n bytes x0 + slope * i.  Variable: slope (two table pages), x0, place, length."""
    return [bcb(src=TM, ssx=1, dst=l_bank, mask=255), bcb(src=TM + 128, ssx=1, dst=l_bank, mask=255, mode=ADD),
            bcb(dst=l_bank, mode=ADD)]


def line_scatter(ch, rec):
    n = LINES
    return [scatter(ch, 'pl_f', n, rec, SRC_MID, 126), scatter(ch, 'pl_k', n, rec + 21, SRC_MID, 126),
            scatter(ch, 'pl_x', n, rec + 42, XOR_, 126), scatter(ch, 'pl_dl', n, rec, DST_LO, 126, 6),
            scatter(ch, 'pl_dm', n, rec, DST_MID, 126, 6), scatter(ch, 'pl_h', n, rec, W_LO, 126, 6),
            scatter(ch, 'pl_w', n, rec + 63, XOR_, 126), scatter(ch, 'pl_y', n, rec + 84, SRC_LO, 126),
            scatter(ch, 'pl_c', n, rec + 105, XOR_, 126)]


def chain_b1(base):
    """Spokes and speed lines: a slope and a constant width."""
    ch = Chain(base)
    fb, n, cap = par.names['p_fb'], LINES, LINE_ROWS
    L, W, Y, C = (b << 16 | ROWS + 0x800 for b in (3, 4, 5, 7))
    cols = 3                            # lines of blocks per column: 1024 = 2 * 512
    head_n = 6
    rec = base + size(head_n)
    col = rec + 126 * n
    first = col + size(2 * 5)
    ch.rec = rec
    head = []
    # lines that are not used this time: y = 248, width 1
    head += [bcb(dst=Y, w=512, xor=248), bcb(dst=Y + 512, w=512, xor=248), bcb(dst=W, w=512), bcb(dst=W + 512, w=512)]
    head += column(first, cap, DST_HI, src=fb, ssx=0)
    assert len(head) == head_n, len(head)
    ch.put(head)
    assert ch.put(edge_blocks(L) + [bcb(dst=W), bcb(src=RAMP, ssx=1, dst=Y, mask=255), bcb(dst=C)], n) == rec
    assert ch.at == col
    ch.put(column(first, cap, DST_LO, L) + column(first, cap, W_LO, W) + column(first, cap, DST_MID, Y) +
           column(first, cap, XOR_, C) + column(first, 1, H_, mask=0) * 2)
    assert ch.put([span()], cap) == first
    ch.end()
    return ch


def chain_c(base):
    """The explosion: eight discs; or the four marks."""
    ch = Chain(base)
    caps = [40] * COMET
    setup = base + size(4)
    first = setup + size(6 * COMET)
    ch.put(disc_scatter(setup, 'pc_', COMET, False)[:3] + column(first, 40 * COMET, DST_HI, src=par.names['p_fb'], ssx=0))
    assert ch.put(disc_setup(caps, [first + size(40 * i) for i in range(COMET)], False)) == setup
    for c in [0, 0, 0, 0, 1, 1, 2, 3]:
        ch.put([span(ABS + c)], 40)
    ch.end()
    return ch


def chain_b2(base):
    """Obstacles and sprites."""
    ch = Chain(base)
    fb = par.names['p_fb']
    ne, np_, nd = sum(BATCH_E), sum(BATCH_P), len(B2CAP)
    nr = sum(BATCH_R)
    L, Y, C = (b << 16 | ROWS for b in (3, 5, 7))
    R = L + 0x400
    head_n = 3 + 6 + 5 + 4 + 6 + 2 * 3 + 2
    setup = ch.base + size(head_n)
    edges = setup + size(6 * nd)
    polys = edges + 63 * ne
    cols = polys + 42 * np_
    # in painter's order
    discs = lambda a, n: [('disc', a + i) for i in range(n)]
    order = (discs(D_FAR2, 1) + [('batch', 2)] + discs(D_FAR2 + 1, 4) + discs(D_FAR1, 2) + [('batch', 1)] + discs(D_FAR1 + 2, 4) +
             discs(D_NEAR, 1) + [('batch', 0)] + discs(D_NEAR + 1, 5))
    first = cols + size(5 * 3)
    drows, brows, at = [0] * nd, [0] * 3, first
    for kind, i in order:
        if kind == 'disc':
            drows[i] = at
            at += size(B2CAP[i])
        else:
            brows[i] = at
            at += size(BATCH_R[i])
    sprites = at
    total = (at - first) // 21
    head = disc_scatter(setup, 'pd_', nd, False)
    for name, block, field, copies in (('f', 0, SRC_MID, 1), ('k', 1, SRC_MID, 1), ('x', 2, XOR_, 1),
                                       ('dl', 0, DST_LO, 3), ('dm', 0, DST_MID, 3), ('h', 0, W_LO, 3)):
        head.append(scatter(ch, 'pe_' + name, ne, edges + 21 * block, field, 63, copies))
    for name, block, field, copies in (('y', 0, SRC_LO, 1), ('c', 1, XOR_, 1), ('dl', 0, DST_LO, 2),
                                       ('dm', 0, DST_MID, 2), ('h', 0, W_LO, 2)):
        head.append(scatter(ch, 'pp_' + name, np_, polys + 21 * block, field, 42, copies))
    # lines that are not used: y = 248, left = right = 0
    head += [bcb(dst=Y, w=512, xor=248), bcb(dst=Y + 512, w=nr - 512, xor=248), bcb(dst=L, w=512), bcb(dst=L + 512, w=nr - 512)]
    head += [bcb(dst=R, w=512, xor=1), bcb(dst=R + 512, w=nr - 512, xor=1)]
    fill = column(first, total + SPRITES, DST_HI, src=fb, ssx=0)
    fill += [bcb(dst=FB + 0xfff8)] * (5 - len(fill))
    head += fill
    for name, field in (('sl', SRC_LO), ('sm', SRC_MID), ('sh', SRC_HI), ('x', DST_LO), ('y', DST_MID), ('w', W_LO), ('h', H_)):
        head.append(scatter(ch, 'ps_' + name, SPRITES, sprites, field, 21))
    head += [bcb(dst=FB + 0xfff8)] * (head_n - len(head))
    assert len(head) == head_n, (len(head), head_n)
    ch.put(head)
    assert ch.put(disc_setup(B2CAP, drows, False)) == setup
    assert ch.put(edge_blocks(L), ne) == edges
    assert ch.put([bcb(src=RAMP, ssx=1, dst=Y, mask=255), bcb(dst=C)], np_) == polys
    assert ch.at == cols
    for b, r0 in zip(range(3), (0, BATCH_R[0], BATCH_R[0] + BATCH_R[1])):
        n, at = BATCH_R[b], brows[b]
        ch.put(column(at, n, DST_LO, L + r0) + column(at, n, W_LO, L + r0, xor=255) + column(at, n, W_LO, R + r0, mode=ADD) +
               column(at, n, DST_MID, Y + r0) + column(at, n, XOR_, C + r0))
    far, near = span(0xff ^ F ^ D, AND), span(0xff ^ O ^ D, AND)
    look = {D_FAR2: span(F, OR), D_FAR1: span(F | D, OR), D_FAR1 + 1: span(0xff ^ D, AND), D_NEAR: span(O, OR), D_NEAR + 1: span(D, OR)}
    for i in range(4):
        look.update({D_FAR2 + 1 + i: far, D_FAR1 + 2 + i: far, D_NEAR + 2 + i: near})
    for kind, i in order:
        if kind == 'disc':
            assert ch.put([look[i]], B2CAP[i]) == drows[i]
        else:
            assert ch.put([span(0, OR)], BATCH_R[i]) == brows[i]
    assert ch.at == sprites
    ch.put([bcb(src=s, ssy=256, ssx=1, dsy=256, mask=255, mode=TRANS) for s in [SPR] * 3 + [p for p, _ in PILOT]])
    ch.end()
    return ch


# ---------------------------------------------------------------- colours and sprites
def rgb(s):
    return np.array([int(s[i:i + 2], 16) for i in (1, 3, 5)], float)


# lines of the tunnel: near and far colour
THEMES = [('#22e8ff', '#7a3cff'), ('#a89cff', '#254cff'), ('#3d8bff', '#19ffe0'), ('#d9a6ff', '#4a38ff'),     # stages
          ('#ffa13d', '#355aff'), ('#d8fbff', '#1f7dff'), ('#4dffc3', '#7a4dff'), ('#fff27a', '#8a3cff'), ('#b4ff4a', '#1c7dff'), ('#ff9df5', '#2a6bff')]       # narrow part, descent, carousel, warp, wave, roller coaster
SHIP_COLS = [0x84 + i for i in range(12)] + [0x94 + i for i in range(12)]
TEXT_COLS = [0xa4 + i for i in range(12)]                   # panel: 0 frame, 1 background, 2.. text
LOGO_COLS = [0xb4 + i for i in range(12)] + [0xc4 + i for i in range(12)]
C_OUTLINE, C_FLAME = 0xd4, 0xd6                             # outline of the ship (changed by the program), 2 flames
C_RIM = 5


def line_colours(pair):
    near, far = map(rgb, pair)
    return [(near * (1 - t) + far * t) * k for t, k in ((0, 1), (.3, .9), (.6, .78), (.85, .62), (1, .46))]


def theme(pair):
    """16 colours of space and tunnel, and the same seen through far and near obstacles."""
    lines = line_colours(pair)
    base = [np.zeros(3)] + [np.array(c, float) for c in ((34, 30, 68), (80, 75, 130), (142, 136, 190), (232, 232, 252))]
    base += lines + [c * .36 for c in lines[:4]] + [np.array([245, 250, 255.]), lines[0]]
    out = []
    for bits in range(8):
        for b in base:
            d, f, o = bits & 1, bits & 2, bits & 4
            v = b
            if f:
                v = v * .35 + (np.array([235, 96, 170.]) if d else np.array([128, 20, 92.]))    # (d: its edge)
            if o:
                v = b * .1 + (np.array([255, 176, 206.]) if d else np.array([214, 24, 104.])) * .95
            out.append(v)
    return np.clip(np.array(out), 0, 255).astype(np.uint8)


def flash(pair):
    """The five line colours while a pulse of light runs through the tunnel."""
    return np.array([c * .45 + 255 * .55 for c in line_colours(pair)]).astype(np.uint8)


BRICK_COLS = [0x94 + i for i in range(4)]
BRICK_RGB = ['#3a0624', '#8f1038', '#f0305c', '#ff9ab0']    # outline, three sides of a brick by their light


def brick_art(look, n):
    """A tumbling brick, n x n pixels."""
    big = 16 * n
    im = Image.new('L', (big, big), 0)
    a, b = ((.5, .6), (1.25, .75), (2.15, .5))[look]
    def turn(p):
        x, y, z = p
        x, y = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
        y, z = y * math.cos(b) - z * math.sin(b), y * math.sin(b) + z * math.cos(b)
        return x, y, z
    size = (1, .68, .58)
    spread = max(max(map(abs, turn([s * q for s, q in zip(c, size)])[:2])) for c in np.ndindex(2, 2, 2) for c in [[2 * v - 1 for v in c]])
    faces = []
    for axis in range(3):
        for s in (-1, 1):
            normal = turn([s * (k == axis) for k in range(3)])
            if normal[2] <= 0:
                continue
            u, v = [k for k in range(3) if k != axis]
            pts = []
            for du, dv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = [0, 0, 0]
                p[axis], p[u], p[v] = s * size[axis], du * size[u], dv * size[v]
                x, y, _ = turn(p)
                pts.append((big / 2 + x / spread * big * .49, big / 2 + y / spread * big * .49))
            faces.append((normal[0] * -.5 - normal[1] * .8 + normal[2] * .3, pts))
    faces.sort(key=lambda f: f[0])
    shades = [2, 3, 4][-len(faces):]
    layers = np.zeros((5, n, n))
    d = ImageDraw.Draw(im)
    for shade, (_, pts) in zip(shades, faces):
        d.polygon(pts, fill=shade)
    px = np.asarray(im).reshape(n, 16, n, 16)
    for c in range(5):
        layers[c] = (px == c).sum((1, 3))
    out = layers[1:].argmax(0) + 1
    out[layers[0] > 140] = 0
    pic = np.where(out > 0, 0x94 - 1 + out, 0)
    if n >= 8:                                              # a dark line around the large ones
        full = np.pad(out > 0, 1)
        edge = (out > 0) & ~(full[:-2, 1:-1] & full[2:, 1:-1] & full[1:-1, :-2] & full[1:-1, 2:])
        low = edge & (np.add.outer(np.arange(n), np.arange(n)) > n * .9)
        pic[low] = 0x94
    return pic.astype(np.uint8)


def sprite_art():
    """Logo and ships in colours of their own.  Returns bank image (256 wide) and the absolute colours 128-255."""
    pal = np.zeros((128, 3), np.uint8)
    img = np.zeros((228 + 3, 256), np.uint8)

    def place(name, y, x, cols, keys):
        im = np.array(Image.open(ROOT / 'art' / name).convert('RGBA'))
        for yy in range(im.shape[0]):
            for xx in range(im.shape[1]):
                r, g, b, a = im[yy, xx]
                if a:
                    key = (r, g, b)
                    if key not in keys:
                        keys[key] = cols[len(keys)]
                        pal[keys[key] - 128] = key
                    img[y + yy, x + xx] = keys[key]
        return im
    keys = {}                                               # logo and pilot of the title share 24 colours
    place('title-logo.png', 0, 0, LOGO_COLS, keys)
    place('title-pilot.png', 155, 0, LOGO_COLS, keys)
    place('ship.png', 104, 0, SHIP_COLS, {})
    ships = img[104:128, :160].copy()
    solid = ships > 0
    for f in range(5):
        s = solid[:, f * 32:f * 32 + 32]
        grow = np.zeros_like(s)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
            grow |= np.roll(np.roll(s, dy, 0), dx, 1)
        cell = ships[:, f * 32:f * 32 + 32]
        cell[grow & ~s] = C_OUTLINE
    for k in (0, 1):                                        # two lengths of the engine flames
        pic = ships.copy()
        for f in range(5):
            for px in (12, 20):
                y = 17 + round((f - 2) * .21 * (px - 16))
                for i in range(2 + 2 * k):
                    w = 1 if i < 1 + k else 0
                    for dx in range(-w, w + 1):
                        if y + 1 + i < 24:
                            pic[y + 1 + i, f * 32 + px + dx] = C_FLAME + (dx == 0 and i < 2 + k)
        img[104 + 24 * k:128 + 24 * k, :160] = pic
    for c, v in ((C_OUTLINE, '#07091e'), (C_FLAME, '#1266ff'), (C_FLAME + 1, '#a8ffff'),
                 (TEXT_COLS[0], '#35eaff'), (TEXT_COLS[1], '#05081c'), (TEXT_COLS[2], '#ffffff'), (TEXT_COLS[3], '#8fdcf0'),
                 (TEXT_COLS[4], '#ffd24a')):
        pal[c - 128] = rgb(v)
    for look in range(3):
        for i, n in enumerate(BRICKS):
            x = 160 + sum(BRICKS[:i])
            img[104 + 17 * look:104 + 17 * look + n, x:x + n] = brick_art(look, n)
    for i, h in enumerate(BRICK_RGB):
        pal[BRICK_COLS[i] - 128] = rgb(h)
    comet = ['#ff6234', '#ffb326', '#fff39c', '#ffffff']
    for bits in range(8):
        for i, h in enumerate(comet):
            v = rgb(h)
            if bits & 4:
                v = v * .15 + (np.array([255, 158, 146.]) if bits & 1 else np.array([236, 30, 56.])) * .85
            elif bits & 2:
                v = v * .5 + np.array([150, 18, 44.]) * .6
            pal[bits * 16 + i] = np.clip(v, 0, 255)
    return img, pal


# ---------------------------------------------------------------- rules
U = 24 / 256                # metres in a length unit: the distance of two rings is 256 units
TICK = .02
A16 = 65536 / TAU
KINDS = ['fan', 'rim', 'wall', 'swing', 'iris', 'teeth', 'split', 'slalom', 'maze', 'pulse', 'wide', 'arch', 'debris', 'hole', 'claw', 'trio', 'duo']
BLADE, WALL, TOOTH, ROCK, GATE = range(5)
R0 = 79                     # radius of the tunnel in the plane of the ship
ROUTE_END, ROUTE_BACK = 242, 142


def dta(name, values, word=False):
    values = [int(v) for v in values]
    lo = [f'${v & 255:02x}' for v in values]
    def block(label, vals):
        return f'{label}\n' + ''.join('        dta ' + ','.join(vals[i:i + 24]) + '\n' for i in range(0, len(vals), 24))
    if not word:
        assert all(-128 <= v <= 255 for v in values), (name, min(values), max(values))
        return block(name, lo)
    assert all(-32768 <= v <= 65535 for v in values), name
    return block(name + '_l', lo) + block(name + '_h', [f'${v >> 8 & 255:02x}' for v in values])


SWITCH = 30                 # ticks
BOOST = .55                 # faster than the calm speed by this part: everything of a dive is there


def speed_profile(v0, v1, ticks, quick, until=None):
    """Distances of the ticks, exactly as the 6502 adds them up (src/rules.asm, advance)."""
    inv = (65536 + quick // 2) // quick
    acc, total = 0, 0
    d = v1 - v0
    for _ in range(ticks if until is None else until):
        acc = min(65535, acc + inv)
        total += v0 + ((abs(d) * SMOOTH[acc >> 8]) >> 8) * (1 if d >= 0 else -1)
    return total


SMOOTH = [min(255, round(255.99 * (u := i / 255) * u * (3 - 2 * u))) for i in range(256)]


def route_tables(ref):
    r = ref['route']
    n = len(r) - 4
    ticks = [math.ceil(g['t'] * 50 - 1e-6) for g in r]
    dl = [ticks[0]] + [b - a for a, b in zip(ticks, ticks[1:])]
    v = [round(g['speed'] * TICK / U * 256) for g in r]
    out = ''
    # bricks: ticks and way from them to the wall, pattern, angle from the goal
    br = [g.get('brick') for g in r]
    flags = [(1 if g['fall'] else 0) | (2 if g['ride'] else 0) | (8 if g['hole'] else 0) |
             (128 if g['sign'] < 0 else 0) for g in r]
    # a new speed is reached after half a second, not only at the next obstacle
    # (but the roller coaster changes it all the way)
    quick = [min(d, d if v[i] == v[max(0, i - 1)] or r[i]['coaster'] else SWITCH) for i, d in enumerate(dl)]
    length = [speed_profile(v[max(0, i - 1)], v[i], dl[i], quick[i]) for i in range(n)]
    near = [(length[i] - speed_profile(v[i - 1], v[i], dl[i], quick[i], dl[i] - b['before']) + 128) >> 8 if b else 0 for i, b in enumerate(br[:n])]
    start = [speed_profile(v[i], v[i], 120, 120) for i in range(0, 30, 5)]
    n = ROUTE_END + 3
    out += dta('rt_kind', [KINDS.index(g['kind']) for g in r[:n]])
    out += dta('rt_ticks', dl[:n])
    out += dta('rt_bt', [b['before'] if b else 0 for b in br[:n]]) + dta('rt_bl', near[:n], True)
    out += dta('rt_bp', [b['pattern'] * 3 if b else 255 for b in br[:n]])
    out += dta('rt_ba', [round(b['offset'] * 128 / math.pi) & 255 if b else 0 for b in br[:n]])
    out += dta('rt_inv', [(65536 + d // 2) // d for d in quick[:n]], True)
    out += dta('rt_v', v[:n], True)
    out += dta('rt_len', [(x + 128) >> 8 for x in length[:n]], True)
    out += dta('rt_goal', [round(g['goal'] * A16) & 0xffff for g in r[:n]], True)
    out += dta('rt_flags', flags[:n])
    out += dta('rt_slot', [g['slot'] for g in r[:n]])
    for k in ('bx', 'by'):                                  # (one more in front: the obstacle before the first)
        out += dta(f'rt_{k}0', [0]) + dta(f'rt_{k}', [round(g[k]) & 255 for g in r[:n]])
    out += dta('rt_gate', [g['gate'] for g in r[:n]])
    out += dta('rt_lv', [g['lv'] for g in r[:n]])
    out += dta('rt_theme', [7 if g['warp'] else 8 if g['wave'] else 9 if g['coaster'] else 4 if g['core'] else 5 if g['fall'] else 6 if g['ride'] else i // 5 % 4 for i, g in enumerate(r[:n])])
    bases = [round(g['base'] * TICK / U * 256) for g in r]
    out += dta('rt_base', bases[:n], True)
    out += dta('rt_ib', [min(255, round(255 * 64 / ((BOOST * b) / 32))) for b in bases[:n]])
    out += dta('start_len', [(x + 128) >> 8 for x in start], True)
    # the loop: obstacle 242 is 142 again, turned by the difference of the goals
    jump = round((r[ROUTE_END - 1]['goal'] - r[ROUTE_BACK - 1]['goal']) * A16) & 0xffff
    out += f'ROUTE_END = {ROUTE_END}\nROUTE_BACK = {ROUTE_BACK}\nROUTE_TURN = {jump}\n'
    return out, dict(ticks=dl[:n], v=v[:n], length=[(x + 128) >> 8 for x in length[:n]], jump=jump)


def collision_tables(ref):
    steps = ref['steps']
    u10 = lambda a: round(a / TAU * 1024)
    def margin(rows, halves, pick):
        row = rows[pick]
        return [255 if m == 512 else 0 if m < 0 else m - u10(halves[pick]) for m in row]
    out = dta('hit_blade', margin(ref['blade'], ref['bladeHalves'], 1))
    out += dta('hit_wall', margin(ref['wall'], ref['wallHalves'], 1))
    out += dta('hit_solid', margin([ref['solid']], [ref['solidHalf']], 0))
    # bricks: three places of every pattern (255 = none), and how near in angle the ship may come by its own radius
    flat = [b for p in ref['bricks'] for b in p + [[0, 255]] * (3 - len(p))]
    out += dta('bp_a', [a & 255 for a, _ in flat]) + dta('bp_k', [k for _, k in flat])
    out += dta('bp_r', [round(k * .92 / steps * 256) if k < 255 else 0 for _, k in flat])
    out += dta('hit_brick', [min(127, round(w * 128 / math.pi)) for w in ref['brickWidth']])
    out += dta('br_size', BRICKS + BRICKS_LARGE)
    out += dta('br_x', [160 + sum(BRICKS[:i]) for i in range(len(BRICKS))] + [200 if n == 21 else 221 for n in BRICKS_LARGE])
    out += dta('br_bank', [SPR >> 16] * len(BRICKS) + [DX >> 16] * len(BRICKS_LARGE))
    out += f'BRICK_LARGE = {len(BRICKS)}\nBRICK_SIZES = {len(BRICKS + BRICKS_LARGE)}\n'
    # teeth: the angle itself for ten half widths, 0 = never
    out += dta('hit_tooth_w', [u10(h) for h in ref['toothHalves']])
    for i, row in enumerate(ref['tooth']):
        out += dta(f'hit_tooth{i}', [max(0, m) for m in row])
    out += 'hit_tooth_l dta ' + ','.join(f'l(hit_tooth{i})' for i in range(10)) + '\n'
    out += 'hit_tooth_h dta ' + ','.join(f'h(hit_tooth{i})' for i in range(10)) + '\n'
    # walls with holes, by type (tools/balance.cjs)
    gates = ref['gates']
    n = len(gates)
    out += dta('gdepth', [round(g['depth'] * 256) for g in gates]) + dta('gsize', [round(g.get('size', 0) * 256) for g in gates])
    out += dta('gweb', [g.get('web', 0) for g in gates])
    out += dta('gcount', [g['count'] for g in gates]) + dta('gturn', [g.get('turn', 0) for g in gates])
    out += dta('gk', [round(g['depth'] / .92 * steps) for g in gates])
    out += dta('gstep', [round(65536 / g['count']) & 0xffff for g in gates], True)
    out += dta('ghalf', [round(32768 / g['count']) for g in gates], True)
    for i in range(n):
        half = 512 // gates[i]['count']
        out += dta(f'gate_ok{i}', [255 if m == 512 or m >= half else max(0, m) for m in ref['gate'][str(i)]])
    out += 'gate_ok_l dta ' + ','.join(f'l(gate_ok{i})' for i in range(n)) + '\n'
    out += 'gate_ok_h dta ' + ','.join(f'h(gate_ok{i})' for i in range(n)) + '\n'
    return out


def tables(ref):
    out = ''
    out += '        .align $100\n'
    # sin of 1/1024 turns in a quarter; cos = the same backwards from 256 (its own page)
    out += dta('sintab', [min(255, round(256 * math.sin(i / 1024 * TAU))) for i in range(256)])
    out += dta('costab', [min(255, round(256 * math.cos(i / 1024 * TAU))) for i in range(256)])
    out += dta('smooth', SMOOTH)
    out += dta('sin8', [round(127 * math.sin(i / 256 * TAU)) for i in range(256 + 64)])
    rcp = [0, 65535] + [round(65536 / i) for i in range(2, 256)]
    out += dta('rcp_l', [v & 255 for v in rcp]) + dta('rcp_h', [v >> 8 for v in rcp])
    # depth z (in 4 units) -> radius of the tunnel, and (1 - q)^2 for the bends
    q = [48 / (48 + i * 4 * U) for i in range(512)]
    out += dta('zrad', [round(R0 * x) for x in q]) + dta('zbend', [min(255, round(256 * (1 - x) ** 2)) for x in q])
    out += dta('zneg', [round(R0 * 48 / (48 - i * 4 * U)) for i in range(64)])
    # spokes end at the edge of the picture: largest radius for an angle (0 = straight down), in both halves of a quarter
    def clip(i):
        s, c = math.sin(i / 1024 * TAU), math.cos(i / 1024 * TAU)
        return min(160, 126 / max(s, .001), 98 / max(c, .001))
    # stars that come closer: size of their picture by the way (a cycle is 8 rings)
    out += dta('starz', [round(255 / (1 + 5 * (1 - i / 255))) for i in range(256)])
    out += dta('rclip', [int(clip(i)) for i in range(256)])
    return out


def main():
    GEN.mkdir(exist_ok=True)
    (ROOT / 'shots').mkdir(exist_ok=True)
    ref_file = GEN / 'reference.json'
    tool = ROOT / 'tools' / 'reference.cjs'
    newest = max(p.stat().st_mtime for p in (tool, tool.with_name('balance.cjs')))
    if not ref_file.exists() or ref_file.stat().st_mtime < newest:
        subprocess.run(['node', str(tool)], check=True)
    ref = json.loads(ref_file.read_text())
    a = chain_a()
    b1 = chain_b1(a.at)
    a = chain_a(b1.rec)
    assert a.at == b1.base
    assert b1.at <= THEME_AT, hex(b1.at)
    c = chain_c(CHAIN_B2)
    b2 = chain_b2(c.at)
    assert b2.at <= SKY[2][1], hex(b2.at)
    img, pal = sprite_art()
    route, info = route_tables(ref)
    (GEN / 'route.json').write_text(json.dumps(info))
    s = '; made by tools/gen.py\n'
    for k, v in par.names.items():
        s += f'{k} = ${0x9000 + v - PAR:04x}\n'
    for k, v in dict(CHAIN_A=a.base, CHAIN_B1=b1.base, CHAIN_B2=b2.base, CHAIN_C=c.base, V_TM=TM, V_DX=DX, V_DY=DY, V_RAMP=RAMP, V_SPR=SPR,
                     V_HUD=HUD, V_PAR=PAR, V_XDL=XDL, V_THEMES=THEME_AT, V_FLASH=FLASH_AT, NLAYERS=LAYERS, NRINGS=RINGS, MAXLINES=LINES, NCOMET=COMET,
                     NDISCS=len(B2CAP), D_FAR2=D_FAR2, D_FAR1=D_FAR1, D_NEAR=D_NEAR, RADIUS0=R0, STEPS=ref['steps'], C_OUTLINE=C_OUTLINE, TXT_FRAME=TEXT_COLS[0],
                     TXT_BACK=TEXT_COLS[1], TXT_WHITE=TEXT_COLS[2], TXT_BLUE=TEXT_COLS[3], TXT_GOLD=TEXT_COLS[4]).items():
        s += f'{k} = ${v:x}\n'
    for name, k in (('sky_l', 0), ('sky_m', 8), ('sky_h', 16)):
        s += f'.macro {name}\n        dta ' + ','.join(f'${a >> k & 255:02x}' for pair in SKY for a in pair) + '\n.endm\n'
    first = lambda c: [sum(c[:i]) for i in range(3)]
    s += f'EDGES = {sum(BATCH_E)}\nPOLYS = {sum(BATCH_P)}\n'
    s += f'LINE_PAGES = {LINE_ROWS // 256}\n'
    (GEN / 'equ.asm').write_text(s)
    (GEN / 'tables.asm').write_text(tables(ref))
    t = route + collision_tables(ref)
    t += dta('bt_e', first(BATCH_E)) + dta('bt_eend', [a + b for a, b in zip(first(BATCH_E), BATCH_E)])
    t += dta('bt_p', first(BATCH_P)) + dta('bt_pend', [a + b for a, b in zip(first(BATCH_P), BATCH_P)])
    t += dta('bt_r', [ROWS + a for a in first(BATCH_R)], True) + dta('bt_rend', [ROWS + a + b for a, b in zip(first(BATCH_R), BATCH_R)], True)
    t += dta('shipy', [100 + round(R0 * .92 * k / ref['steps']) for k in range(ref['steps'] + 1)])
    (GEN / 'rules.asm').write_text(t)
    themes = [theme(c) for c in THEMES]
    # load-time stream: see src/load.asm
    stream = []
    def raw(addr, data):
        for i in range(0, len(data), 2048):
            stream.append(struct.pack('<BHBH', 1, addr + i & 0xffff, addr + i >> 16, len(data[i:i + 2048])) + data[i:i + 2048])
    for ch in (a, b1, c, b2):
        at = ch.base
        for p in ch.parts:
            raw(at, bytes(p[1]))
            if p[0] == 'rep':
                n = len(p[1])
                left, here = p[2] - 1, at
                while left:
                    k = min(left, 256)
                    stream.append(struct.pack('<BHBHBH', 2, here & 0xffff, here >> 16, n, k - 1, here + n & 0xffff) +
                                  bytes([here + n >> 16]))
                    here += n * k
                    left -= k
                at += n * p[2]
            else:
                at += len(p[1])
    for y in range(155):
        raw(SPR + y * 256, img[y].tobytes())
    left = 0
    for at, w in PILOT:
        for y in range(76):
            raw(at + y * 256, img[155 + y, left:left + w].tobytes())
        left += w
    for look in range(3):
        for n, x in ((21, 200), (25, 221)):
            for y, row in enumerate(brick_art(look, n)):
                raw(DX + (77 + 25 * look + y) * 256 + x, row.tobytes())
    raw(THEME_AT, b''.join(t.tobytes() for t in themes))
    raw(FLASH_AT, b''.join(flash(c).tobytes() for c in THEMES))            # (inside one page)
    raw(GLOW, glow_table().tobytes())
    stars = star_list()
    raw(SIGNS, bytes(255 if v[k] < 0 else 0 for k in (0, 1) for v in stars))
    for (top, bottom), pic in zip(SKY, sky_art()):
        for y in range(38):
            raw(top + 128 * y, pic[y].tobytes())
            raw(bottom + 128 * y, pic[38 + y].tobytes())
    (GEN / 'abs.bin').write_bytes(pal.tobytes())
    (GEN / 'stream.bin').write_bytes(b''.join(stream))
    print('chains: A %d blocks, B1 %d, B2 %d; end $%05x $%05x; stream %d bytes' %
          (a.blocks, b1.blocks, b2.blocks, b1.at, b2.at, sum(map(len, stream))))
    return a, b1, b2


if __name__ == '__main__':
    main()
