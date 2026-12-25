#!/usr/bin/env python3
"""Build grapple.xex for a stock 64K Atari XL/XE from the browser game's files.

    python3 tools/build.py [world.json]

Writes gen/*.bin and gen/data.inc, assembles src/grapple.asm with MADS and
joins both into grapple.xex. Data that lives under the OS ROM is loaded low
and copied up by a small INIT routine.
"""
import subprocess
import sys
from pathlib import Path
import numpy as np
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parent))
import world as W
import sound

ROOT = Path(__file__).resolve().parents[1]
GEN = ROOT / 'gen'

ROWS, GLYPHS = 0xB000, 0xC800
SPRITES = 0xE800
FRAMES = [0, 1, 2, 3, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15, 17, 18]   # player.png
POSE = 5                                         # of the dance, for the title
LOGO_Y = 14                                      # its first line on the title
FONT = ['ABCDEFGHIJ', 'KLMNOPQRST', 'UVWXYZabcd', 'efghijklmn', 'opqrstuvwx',
        'yz01234567', '89!@#$%^&*', '()-_=+{}[]', '\\|;:\'",.<>', '/?`~']


def bits(a):
    return np.packbits(a, axis=1).tobytes()


def cell(sheet, i, columns):
    return sheet[i // columns * 16:i // columns * 16 + 16, i % columns * 16:i % columns * 16 + 16]


def hair(mask, white, phase):
    """Red pixels as player bits; a player pixel covers two hi-res pixels."""
    out = []
    for y in range(16):
        v = 0
        for x in range(16):
            cc = (x + phase) // 2
            if mask[y, x] and cc < 8:
                v |= 128 >> cc
        out.append(v)
    return bytes(out)


def runs(rects_by_line, first, last):
    """Collapse per-line player bytes into (biased Y, P1, P2, P3) runs."""
    out, previous = [], None
    for y in range(first, last + 1):
        value = rects_by_line(y)
        if value != previous:
            out.append((y, value))
            previous = value
    return out


def pack(data):
    """Smallest packing for unpack in src/picture.asm:
    0-127     so many bytes + 1 follow as they are
    128-159   the last byte again, 2-33 times
    160-191   2-33 bytes from the column to the left (192 back)
    192-255   3-66 bytes from (next byte) + 1 back"""
    n = len(data)
    cost, step = [0] * (n + 1), [None] * n
    for i in range(n - 1, -1, -1):
        cost[i], step[i] = min((k + 1 + cost[i + k], (k, 0)) for k in range(1, min(128, n - i) + 1))
        for back in range(1, min(256, i) + 1):
            k = 0
            while k < 66 and i + k < n and data[i + k] == data[i + k - back]:
                k += 1
                for least, most, price in ((2, 33, 1 if back in (1, 192) else 9), (3, 66, 2)):
                    if least <= k <= most and price + cost[i + k] < cost[i]:
                        cost[i], step[i] = price + cost[i + k], (k, back)
    out, i = bytearray(), 0
    while i < n:
        k, back = step[i]
        if not back:
            out += bytes([k - 1]) + data[i:i + k]
        elif k <= 33 and back in (1, 192):
            out.append((128 if back == 1 else 160) + k - 2)
        else:
            out += bytes([192 + k - 3, back - 1])
        i += k
    return bytes(out)


def main():
    GEN.mkdir(exist_ok=True)
    grid = W.seal(W.load(sys.argv[1] if len(sys.argv) > 1 else W.MAP))
    glyphs = W.Glyphs()
    names = glyphs.names(W.compose(grid))
    door = glyphs.names(W.compose(grid, True))
    inc = []
    equ = lambda k, v: inc.append(f'{k} = {v}')
    table = lambda k, v: inc.append(f'{k}\n' + '\n'.join(
        '        dta ' + ','.join(str(int(b)) for b in v[i:i + 16]) for i in range(0, len(v), 16)))

    # Things drawn as 2x2 cells while they stand still.
    flag, th = W.art('checkpoint'), W.art('thwomp')
    stamps = [np.zeros((16, 16), bool)]
    for rot in (0, 1):
        for f in (0, 1):
            stamps.append(W.turn(W.white(flag[:, f*16:f*16+16]), rot))
    stamps += [W.white(th[:, 16:32]), W.white(th[:, 0:16]),          # awake, sleep
               W.white(W.art('bat')[:, :16])]
    table('stamp_cells', sum((glyphs.block(s) for s in stamps), []))
    flags = W.objects(grid, W.FLAG)
    thwomps = W.objects(grid, W.THWOMP)
    bats = W.objects(grid, W.BAT)
    assert len(glyphs.index) <= 256, 'too many different 8x8 cells'

    # Rows of cells: a table of addresses, then each different row once. Rows
    # that change while playing (flags, thwomps at rest, the door) are private
    # and in order, so the row below is always 20 bytes on.
    private = {14 + 2 * r + i for i in (0, 1) for r in
               [f[4] for f in flags + bats] + list(range(27, 57)) + [223, 224]}
    at, shared, store = {}, {}, bytearray()
    base = ROWS + 2 * len(names)
    for r in sorted(private):
        at[r] = base + len(store)
        store += names[r].astype(np.uint8).tobytes()
    for r in range(len(names)):
        if r not in private:
            cells = names[r].astype(np.uint8).tobytes()
            if cells not in shared:
                shared[cells] = base + len(store)
                store += cells
            at[r] = shared[cells]
    world_rows = b''.join(at[r].to_bytes(2, 'little') for r in range(len(names))) + bytes(store)
    assert ROWS + len(world_rows) <= GLYPHS, hex(ROWS + len(world_rows))

    patches = np.argwhere(names != door)
    patches = [(r, c) for r, c in patches if 3550 + 128 <= r * 8 < 3600 + 128]
    equ('DOOR_COUNT', len(patches))
    table('door_lo', [(at[r] + c) & 255 for r, c in patches])
    table('door_hi', [(at[r] + c) >> 8 for r, c in patches])
    table('door_new', [door[r, c] for r, c in patches])
    table('door_old', [names[r, c] for r, c in patches])

    planes = bytearray(0x800)
    for data, i in glyphs.index.items():
        for k in range(8):
            planes[k * 256 + i] = data[k]

    # Collision bits by biased Y / 16. Column 0 is just left of the screen.
    def bitmap(test):
        lo, hi = bytearray(248), bytearray(248)
        for r in range(240):
            for c in range(12):
                if test(grid[r][c][0]):
                    (lo if c < 8 else hi)[r + 7] |= 1 << (c & 7)
        return bytes(lo), bytes(hi)
    wall = bitmap(lambda t: t in W.WALLS)
    hook = bitmap(lambda t: t in W.WALLS or t == W.SPIKES)
    kill = bitmap(lambda t: t in (W.SPIKES, W.CANNON))

    def solid(px, y):
        r, c = (y - 112) // 16, (px + 16) // 16
        return grid[r][c][0] in W.WALLS

    # Water and lava are three quad-width players: one bit is 8 pixels.
    def water(y):
        _, ty, _, th_ = W.WATER
        inside = ty * 16 + 128 <= y < (ty + th_) * 16 + 128
        v = [0, 0, 0]
        for i in range(20):
            if inside and not solid(i * 8 + 4, y):
                v[i // 8] |= 128 >> (i % 8)
        return tuple(v)

    def lava(y):
        v = [0, 0, 0]
        for tx, ty, tw, th_ in W.LAVA:
            if not ty * 16 + 128 <= y < (ty + th_) * 16 + 128:
                continue
            x0, x1 = tx * 16, (tx + tw) * 16
            left, right = x0 < 0, x0 > 100      # these two sit 4 pixels off grid
            for p in range(3):
                for b in range(8):
                    x = p * 64 + b * 8 + (-4 if left else 4 if right else 0)
                    if x0 <= x < x1 and not solid(max(0, x + 4), y):
                        v[p] |= 128 >> b
        return tuple(v)

    zone = runs(water, 984 + 127, 1608 + 129)
    split = len(zone)
    zone += runs(lava, 1988 + 127, 2468 + 129)
    equ('WATER_RUNS', split)
    equ('ZONE_RUNS', len(zone))
    table('zone_lo', [y & 255 for y, _ in zone])
    table('zone_hi', [y >> 8 for y, _ in zone])
    table('zone_top', [int(i in (0, split) or not any(zone[i - 1][1])) and int(any(v))
                       for i, (_, v) in enumerate(zone)])
    for p in range(3):
        table(f'zone_p{p + 1}', [v[p] for _, v in zone])

    def things(name, items):
        equ(f'{name}_COUNT', len(items))
        table(f'{name}_x', [i[0] for i in items])
        table(f'{name}_ylo', [i[1] & 255 for i in items])
        table(f'{name}_yhi', [i[1] >> 8 for i in items])
        table(f'{name}_rot', [i[2] for i in items])
    things('flag', flags)
    things('thw', thwomps)
    things('mover', W.objects(grid, W.MOVER))
    things('cannon', W.objects(grid, W.CANNON))
    things('bat', bats)
    boss = W.objects(grid, W.BOSS)[0]
    equ('BOSS_X', boss[0])
    equ('BOSS_Y', boss[1] + 0)

    # Sprites: 16x16, one bit per pixel, two bytes a line.
    blob = bytearray()
    gap = bytearray()                            # behind the rows of cells
    def put(label, data):
        if label in ('spr_thwomp', 'spr_ball', 'spr_hook', 'spr_puff'):
            equ(label, ROWS + len(world_rows) + len(gap))
            gap.extend(data)
            return
        equ(label, SPRITES + len(blob))
        blob.extend(data)
    sheet = W.art('player')
    hero, red = [], []
    for i in FRAMES:
        a = cell(sheet, i, 5)
        for f in (a, a[:, ::-1]):
            hero.append(bits(W.white(f)))
            red.append(hair(W.red(f), W.white(f), 0) + hair(W.red(f), W.white(f), 1))
    put('spr_hero', b''.join(hero))
    put('spr_hair', b''.join(red))
    bat = W.art('bat')
    put('spr_bat', b''.join(bits(W.white(f)) for i in range(1, 5)
                            for a in [bat[:, i*16:i*16+16]] for f in (a, a[:, ::-1])))
    saw = bits(W.white(W.art('mover')))
    table('mover_shapes', [b for k in range(8) for i in range(0, 32, 2)
                           for b in (int.from_bytes(saw[i:i+2], 'big') << 8 >> k).to_bytes(3, 'big')])
    put('spr_thwomp', bits(W.white(th[:, 32:48])))
    ball = np.zeros((16, 16), bool)
    ball[3:13, 3:13] = W.white(W.art('cannonball'))
    put('spr_ball', bits(ball))
    claw = np.zeros((16, 16), bool)
    claw[4:12, 2:14] = W.white(W.art('grapple'))
    put('spr_hook', b''.join(bits(W.turn(claw, r)) for r in (2, 0, 3, 1)))   # L R U D
    dots = []
    for size in (4, 4, 3, 2):
        d = np.zeros((4, 16), bool)
        d[(4-size)//2:(4-size)//2+size, (4-size)//2:(4-size)//2+size] = True
        if size == 4:
            d[0, 0] = d[0, 3] = d[3, 0] = d[3, 3] = False
        dots.append(d)
    ring = np.zeros((4, 16), bool)
    ring[:, :4] = W.white(W.art('bubble'))
    put('spr_puff', b''.join(bits(d) for d in dots + [ring]))
    for name, x0 in (('eye_awake', 16), ('eye_active', 32)):
        table(name, hair(W.red(th[:, x0:x0+16]), None, 0))
    font = W.art('deluxe16')
    glyph = bytearray()
    code = {' ': 0}
    glyph += bytes(15)
    for y, row in enumerate(FONT):
        for x, ch in enumerate(row):
            code[ch] = len(glyph) // 15
            glyph += bits(font[y*15:y*15+15, x*8:x*8+8][..., 3] > 127)
    put('font', glyph)
    # The title picture: 2048 bytes for src/picture.asm to hide, the rest here.
    frames = np.fromfile(ROOT / 'art' / 'title-frames.bin', np.uint8).reshape(6, 192, 32)
    logo = np.array(Image.open(ROOT / 'art' / 'logo.png'))
    assert logo.shape[1] == 64 and logo.max() <= 3, 'logo.png: 64 pixels wide, 4 colours'
    right = np.zeros((192, 64), np.uint8)
    right[LOGO_Y:LOGO_Y + len(logo)] = logo
    right = right[:, 0::4] << 6 | right[:, 1::4] << 4 | right[:, 2::4] << 2 | right[:, 3::4]
    pose = np.hstack([frames[POSE, :, 4:28], right]).T.tobytes()   # by columns: packs better
    packed = pack(pose)
    put('PICTURE_TAIL', packed[2048:])
    print(f'sprites and font {len(blob)}, gap {len(gap)}')
    while len(blob) & 255:
        blob.append(0)
    for label, data in zip(('wall_l', 'wall_h', 'hook_l', 'hook_h', 'kill_l', 'kill_h'),
                           wall + hook + kill):
        put(label, data)
    assert SPRITES + len(blob) <= 0xFFF0, hex(SPRITES + len(blob))

    # Texts; those of one letter (d1, d2...) are said one after another.
    words, talks = [], {}
    for line in (ROOT / 'src' / 'texts.txt').read_text().splitlines():
        if not line.strip() or line.startswith('#'):
            continue
        label, text = line.split('=', 1)
        out = []
        for part in text.split('\\n'):
            assert len(part) <= 18, f'too wide: {part}'
            out += [code[ch] for ch in part] + [254]
        most = 13 if label[0] in 'csh' else 5     # a full page or the box in the game
        assert out.count(254) <= most, f'more than {most} lines: {label}'
        out[-1] = 255
        words.append(f'txt_{label}\n        dta ' + ','.join(map(str, out)))
        if label[0] in 'dwcsh':
            talks.setdefault(label[0], []).append(label)
    lo, hi = [], []
    for who, labels in talks.items():
        words.append(f'TALK_{who} = {len(lo)}')
        lo += [f'<txt_{l}' for l in labels] + ['0']
        hi += [f'>txt_{l}' for l in labels] + ['0']
    words += ['talk_lo dta ' + ','.join(lo), 'talk_hi dta ' + ','.join(hi)]
    (GEN / 'texts.inc').write_text('\n'.join(words) + '\n')
    inc += sound.build()
    (GEN / 'data.inc').write_text('\n'.join(inc) + '\n')

    subprocess.run(['mads', 'src/grapple.asm', '-o:gen/code.xex', '-t:gen/grapple.lab',
                    '-l:gen/grapple.lst', '-i:gen'], cwd=ROOT, check=True)
    lab = {p[2].lower(): int(p[1], 16) for l in (GEN / 'grapple.lab').read_text().splitlines()
           if len(p := l.split()) == 3 and len(p[1]) == 4}

    def seg(at, data):
        return at.to_bytes(2, 'little') + (at + len(data) - 1).to_bytes(2, 'little') + bytes(data)
    high = bytearray(0x10000 - 0xC000)
    def place(at, data):
        high[at - 0xC000:at - 0xC000 + len(data)] = data
    rest = world_rows[0xC000 - ROWS:] + bytes(gap)
    assert 0xC000 + len(rest) <= GLYPHS
    place(0xC000, rest)
    place(GLYPHS, planes)
    place(SPRITES, blob)
    low = high[:0x1000]                          # C000-CFFF
    top = high[SPRITES - 0xC000:]                # E800-FFFF
    ini = lambda label: seg(0x2E2, lab[label].to_bytes(2, 'little'))
    code = (GEN / 'code.xex').read_bytes()
    xex = b'\xff\xff' + (code[2:] if code[:2] == b'\xff\xff' else code)
    xex += seg(ROWS, world_rows[:0xC000 - ROWS]) + seg(0x4000, low + top) + ini('ini_high')
    xex += seg(0x4000, packed[:2048])               # src/picture.asm hides it
    xex += seg(0x2E0, lab['start'].to_bytes(2, 'little'))
    (GEN / 'game.xex').write_bytes(xex)          # what most checks start
    subprocess.run(['mads', 'src/intro.asm', '-o:gen/intro.xex', '-i:art'], cwd=ROOT, check=True)
    xex = (GEN / 'intro.xex').read_bytes() + xex
    (ROOT / 'grapple.xex').write_bytes(xex)
    print(f"title picture {len(packed)} bytes, " f"cells {len(glyphs.index)}/256, zone runs {len(zone)}, sprites end ${SPRITES + len(blob):04X}, "
          f"code ends ${lab['code_end']:04X} of $4000, "
          f"data ${lab['data_end']:04X} of ${ROWS:04X}, rows ${ROWS + len(world_rows):04X} of $C800, xex {len(xex)} bytes")


if __name__ == '__main__':
    main()
