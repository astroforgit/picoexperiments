#!/usr/bin/env python3
"""Packs maps and pictures for duplicators.asm into gen/.   python3 tools/make_data.py

Field number in the program: (y + 1) * 19 + x + 1, so that every field has a neighbour.
"""
import sys
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
from board import *
GEN = ROOT / 'gen'
GEN.mkdir(exist_ok=True)
PF = {'floor': 0, 'steel': 1, 'amber': 2, 'black': 3, 'green': 3}
VALUE = {COLOURS[k] + (255,): v for k, v in PF.items()}
GREEN, ORANGE = COLOURS['green'] + (255,), COLOURS['orange'] + (255,)
sheets = tile_sheets()


def columns(im, f):
    """left 4 pixels of 16 lines, then right 4 pixels: 32 bytes"""
    return bytes(sum(f(im.getpixel((c * 4 + x, y))) << (6 - 2 * x) for x in range(4)) for c in (0, 1) for y in range(16))


def blocks(im, colour):
    return sum(1 << n for n in range(4) if any(im.getpixel((n // 2 * 4 + x, n % 2 * 8 + y)) == colour for x in range(4) for y in range(8)))


# ---- ground tiles: only those that occur; the states of a thing follow each other ----
ids, tiles, kinds = {}, [], []


def tile(base, x, y):
    b = base[y * lv.W + x]
    key = ground(base, x, y)
    if key not in ids:
        n = STATES.get(key[0], 1)
        ids[key] = len(tiles)
        for s in range(n):
            k = ground(base, x, y, s) if n > 1 else key
            tiles.append(picture(k, sheets))
            kinds.append(b)
    return ids[key]


maps, boards = lv.levels(), b''
OBJECT = {1: 1, 2: 2, 3: 3, 4: 4, 5: 5}
for base, obj in maps:
    cells = bytes(tile(base, x, y) for y in range(lv.H) for x in range(lv.W))
    side = []
    for x in (0, lv.W - 1):                         # what goes on beside the board
        wide = [base[y * lv.W + x] if 1 <= base[y * lv.W + x] <= 4 else 0 for y in range(lv.H) for _ in range(lv.W)]
        side.append(bytes(cells[y * lv.W + x] if wide[y * lv.W] else tile(wide, 8, y) for y in range(lv.H)))
    # pads A and B must keep their own kind although they look alike
    things = b''.join(bytes([(i // lv.W + 1) * 19 + i % lv.W + 1, o]) for i, o in enumerate(obj) if o)
    a, b = ([(i // 17 + 1) * 19 + i % 17 + 1 for i in range(187) if base[i] == n] or [0] for n in (5, 6))
    block = cells + side[0] + side[1] + bytes([a[0], b[0]]) + things + b'\0'
    assert len(block) < 250 and len(a) < 2 and len(b) < 2, len(block)
    boards += block.ljust(256, b'\0')
assert len(tiles) < 200, len(tiles)
(GEN / 'levels.bin').write_bytes(boards)
(GEN / 'tiles.bin').write_bytes(b''.join(columns(t, VALUE.__getitem__) for t in tiles))
(GEN / 'tileflags.bin').write_bytes(bytes(blocks(t, GREEN) | blocks(t, BLACK) << 4 for t in tiles))
(GEN / 'tilekinds.bin').write_bytes(bytes(kinds))

# ---- things: 32 bytes of pixels, 32 bytes of mask; a missing animation falls back to what there is ----
flip = lambda fr: [f.transpose(Image.FLIP_LEFT_RIGHT) for f in fr]


def pick(n, *names):
    for name in names:
        if name in sheets:
            return [sheets[name][i % len(sheets[name])] for i in range(n)]


empty = [Image.new('RGBA', (W, H))]
sheets.setdefault('cable_on', [sheets['cable'][i // 2] for i in range(16)])
sheets.setdefault('wall_cable_on', [sheets['wall_cable'][i // 2] for i in range(6)])
sheets.setdefault('beam', empty)
side, push = pick(4, 'hero_side'), pick(2, 'hero_push_side', 'hero_side')
run = pick(4, 'enemy_run_side', 'enemy_run')
order = [                                           # the first five groups are green
    ('enemy', pick(6, 'enemy_idle', 'enemy')), ('run', pick(4, 'enemy_run_up', 'enemy_run') + pick(4, 'enemy_run_down', 'enemy_run') + flip(run) + run),
    ('bite', pick(4, 'enemy_bite', 'enemy')), ('vanish', sheets['vanish']), ('beam', pick(4, 'beam')),
    ('crate', pick(4, 'crate_shine', 'crate')), ('key', pick(6, 'key_shine', 'key')), ('door', sheets['door']), ('dopen', pick(4, 'door_open', 'door')),
    ('gatea', pick(2, 'gate_a_move', 'gate_a')), ('gateb', pick(2, 'gate_b_move', 'gate_b')), ('cable', sheets['cable_on']), ('wcable', sheets['wall_cable_on']),
    ('hero', sheets['hero_up'] + sheets['hero_down'] + flip(side) + side),      # up down left right
    ('push', pick(2, 'hero_push_up', 'hero_up') + pick(2, 'hero_push_down', 'hero_down') + flip(push) + push),
    ('wait', pick(8, 'hero_wait', 'hero_idle')), ('caught', pick(4, 'hero_caught', 'hero_down')), ('win', pick(4, 'hero_win', 'hero_idle'))]
sprites, inc, pool, which, spool, swhich = [], [], [], [], [], []


def put(pool, data):                                # equal pictures only once
    if data not in pool:
        pool.append(data)
    return pool.index(data)


def thing(im, orange):
    data = columns(im, lambda p: VALUE.get(p, 0) if p != ORANGE else orange or 0)
    mask = columns(im, lambda p: 3 if p[3] and (p != ORANGE or orange) else 0)
    return data + mask


for name, frames in order:
    inc.append(f'FR_{name.upper()} = {len(which)}')
    for f in frames:
        which.append(put(pool, thing(f, None)))
        if name in ('hero', 'push', 'wait', 'caught', 'win'):
            swhich.append(put(spool, bytes(sum((f.getpixel((x, y)) == ORANGE) << (7 - x) for x in range(8)) for y in range(16))))
inc.append(f'FR_SPARE = {len(which)}         ; the spy without a hardware sprite: amber')
which.append(put(pool, thing(sheets['hero_down'][0], 2)))
# pictures lie behind the tiles, then in the gaps of the 11 character sets, then below the players
HOLE = 0x280
places = [0x4000 + 1024 * r + HOLE + 64 * i for r in range(11) for i in range(6)] + [0x7300 + 64 * i for i in range(4)]
main = len(pool) - len(places)
inc.append(f'MAIN_THINGS = {max(main, 0)}')
low = pool[max(main, 0):]
(GEN / 'things.bin').write_bytes(b''.join(pool[:max(main, 0)]))
gap = lambda r: b''.join(low[6 * r:6 * r + 6]).ljust(384, b'\0')
(GEN / 'gaps_low.bin').write_bytes(b''.join(gap(r) for r in range(6)))      # the title covers these: they wait under the ROM
for r in range(6, 11):
    (GEN / f'gap{r}.bin').write_bytes(gap(r))
(GEN / 'gap_pm.bin').write_bytes(b''.join(low[66:70]).ljust(256, b'\0'))
adr = lambda i: f'THINGS+{64 * i}' if i < main else '$%04x' % places[i - max(main, 0)]
for part, sign in (('lo', '<'), ('hi', '>')):
    inc.append(f'    .macro thing_{part}')
    inc += [f'    dta {sign}[{adr(i)}]' for i in which]
    inc.append('    .endm')
(GEN / 'sprites.bin').write_bytes(b''.join(spool))
(GEN / 'spritemap.bin').write_bytes(bytes(swhich))
things = pool

# ---- status panel ----
PANEL = [(0, 0, 0), (104, 56, 16), (232, 184, 96), (96, 208, 64)]
path = ROOT / 'art/panel.png'
if path.exists():
    im = Image.open(path).convert('RGB')
else:
    im = Image.new('RGB', (160, 24), PANEL[1])
    for x, y, w in ((44, 8, 24), (116, 8, 24)):
        im.paste(PANEL[0], (x, y, x + w, y + 8))
near = lambda p, pal: min(range(len(pal)), key=lambda i: sum((a - b) ** 2 for a, b in zip(p, pal[i])))
(GEN / 'panel.bin').write_bytes(bytes(sum(near(im.getpixel((x + i, y)), PANEL) << (6 - 2 * i) for i in range(4)) for y in range(24) for x in range(0, 160, 4)))

# ---- title: four colours for every line, the darkest one is the background ----
pal = [tuple(int(w[i:i + 2], 16) for i in (0, 2, 4)) for l in (ROOT / 'tools/pal_colours.txt').read_text().splitlines() if l[:1] != '#' for w in l.split()]
path = ROOT / 'art/title.png'
im = Image.open(path).convert('RGB') if path.exists() else Image.new('RGB', (160, 120))
bits, colours = b'', [[], [], [], []]
before = [0, 0, 0, 0]
for y in range(120):
    line = [near(im.getpixel((x, y)), pal[:120]) for x in range(160)]
    used = sorted(set(line), key=lambda c: (sum(pal[c]), c))
    assert len(used) <= 4, f'title line {y}: {len(used)} colours'
    regs = [None] * 4
    regs[0] = used.pop(0) if used else 0
    for c in list(used):
        if c in before[1:]:
            regs[before.index(c, 1)] = c
            used.remove(c)
    for c in used:
        regs[regs.index(None)] = c
    regs = [before[i] if r is None else r for i, r in enumerate(regs)]
    before = regs
    for i in range(4):
        colours[i].append(regs[i] // 8 * 16 + regs[i] % 8 * 2)
    row = bytes(sum(regs.index(line[x + i]) << (6 - 2 * i) for i in range(4)) for x in range(0, 160, 4))
    bits += row
    if y == 101:
        bits += bytes(16)                           # ANTIC cannot cross a 4 KB border inside a line
bits = bits.ljust(0x1300, b'\0') + b''.join(bytes(c) for c in colours)
bits = bits.ljust(0x1500, b'\0')
(GEN / 'title.bin').write_bytes(bits + (GEN / 'gaps_low.bin').read_bytes().ljust(0x900, b'\0'))
inc += [f'TILE_COUNT = {len(tiles)}', f'LEVEL_COUNT = {len(maps)}']
(GEN / 'data.inc').write_text('; made by tools/make_data.py\n' + '\n'.join(inc) + '\n')
print(f'{len(maps)} levels, {len(tiles)} ground tiles, {len(things)} pictures, {len(spool)} sprites')
