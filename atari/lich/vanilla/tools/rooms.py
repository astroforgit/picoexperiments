#!/usr/bin/env python3
"""Examples for whoever draws for this version: one big room of every floor as the game shows it,
the same room with the pictures of the VBXE version, its tile numbers, and the tiles in use now.

    python3 tools/rooms.py OUTDIR
"""
import json
import sys
from multiprocessing import Pool
from pathlib import Path
from PIL import Image
import a8
import art

OUT = Path(sys.argv[1])
W, H = 20, 11
F_PROP = 2
DOORS = [i for i, m in enumerate(art.LD.load_game(None)['monsters'], 1) if (m.get('role') or '').split()[:1] in (['door'], ['gate'])]


def like_vbxe(tiles, things, lair, pages):
    """160x88 square points, lit, without the hero."""
    im = Image.new('RGB', (W * 8, H * 8))

    def put(cells, colours, x, y):
        for i, c in enumerate(cells):
            px, py = x * 8 + i % 8, y * 8 + i // 8
            if c and 0 <= py < H * 8:
                im.putpixel((px, py), colours[c])
    for y in range(H):
        for x in range(W):
            n = tiles[y][x]
            if n:
                if n in lair['tiles']:
                    put(lair['tiles'][n], lair['lit'], x, y)
                else:
                    put(lair['tiles'][1], lair['lit'], x, y)
                    if n < 256:
                        put(pages[0][n], art.PICO, x, y)
    bases = dict(zip(art.LR.BASES, art.LR.TOPS))
    for t in sorted(things, key=lambda t: t['y']):
        n, page = t['picture'], t['page']
        if page == 0 and n in lair['tiles']:
            put(lair['tiles'][n], lair['lit'], t['x'], t['y'])
            if n in bases:
                put(lair['tiles'][bases[n]], lair['lit'], t['x'], t['y'] - 1)
        else:
            put(pages[page][n], art.PICO, t['x'], t['y'])
    return im


def room(floor):
    a = a8.Atari()
    a.start(floor * 7 + 1)
    a['pl_depth'], a['next_btn'] = floor, 255
    a.call('MAKE_NEW_LEVEL')
    a.run(40)
    a.close()
    p, e = a['pl'], lambda k, i: a['e_' + k, i]
    tile = lambda x, y: a.mem[0x800 + y * 128 + x] if 0 <= x < 128 and 0 <= y < 32 else 0
    wall = lambda x, y: not tile(x, y) or 48 <= tile(x, y) < 64
    doors = {(x, y) for _, i, x, y in a.entities() if i in DOORS}
    taken = {(x, y) for i, _, x, y in a.entities() if i != p}

    def worth(x, y):            # open floor with things around him
        if wall(x, y) or (x, y) in taken or not 8 <= x < 118 or not 5 <= y < 27:
            return -1
        near = [(u, w) for u, w in taken if abs(u - x) < 6 and abs(w - y) < 4]
        open_ = sum(not wall(x + i, y + j) for i in range(-5, 6) for j in range(-3, 4))
        return open_ + 4 * min(len(near), 9)
    x, y = max(((x, y) for y in range(32) for x in range(128)), key=lambda c: worth(*c))
    a.call('DELHASH', p)
    a['e_tx', p], a['e_ty', p], a['st_x'] = x, y, 255
    a.call('ADDHASH', p)
    a.call('SORT_ENTITIES')
    a.call('UPDATE_FOG')
    a['view_dirty'] = 1
    still, last = 0, None                               # until the camera has come to rest
    while still < 30:
        a.run(5)
        now = a['cx'], a['cy'], a['fx'], a['fy']
        still, last = still + 1 if now == last else 0, now
    assert not a['fx'] and not a['fy'], last
    cx, cy = a['cx'], a['cy']
    room_, todo = {(x, y)}, [(x, y)]                    # the whole room in sight, the rest remembered
    while todo:
        u, w = todo.pop()
        for c in ((u + 1, w), (u - 1, w), (u, w + 1), (u, w - 1)):
            if c not in room_ and not wall(*c) and c not in doors and cx <= c[0] < cx + W and cy <= c[1] < cy + H:
                room_.add(c)
                todo.append(c)
    for w in range(cy, cy + H + 1):
        for u in range(cx, min(128, cx + W + 1)):
            lit = any((u + i, w + j) in room_ for i in (-1, 0, 1) for j in (-1, 0, 1))
            a.mem[0xd800 + w * 128 + u] = 0 if lit else 1
    a['view_dirty'] = 1
    a['fl_on'] = 0
    a.run(200)
    assert (a['cx'], a['cy']) == (cx, cy) and a['hero_x'] - 48 == (x - cx) * 8 and a['hero_y'] - 24 == (y - cy) * 16, (x - cx, y - cy, a['hero_x'], a['hero_y'])
    shot = a.shot().crop((8, 16, 328, 192))
    shot.resize((640, 352), 0).save(OUT / f'rooms/{floor:02d}-now.png')
    tiles = [[tile(cx + i, cy + j) for i in range(W)] for j in range(H)]
    seen = [[a.mem[0xd800 + (cy + j) * 128 + cx + i] if tiles[j][i] else 2 for i in range(W)] for j in range(H)]
    game = art.LD.load_game(None)
    things = [dict(x=u - cx, y=w - cy, name=game['monsters'][i - 1]['name'].replace('^', ''), page=e('pg', k), picture=e('fbase', k) + e('frame', k),
                   thing=bool(e('fl', k) & F_PROP)) for k, i, u, w in a.entities() if cx <= u < cx + W and cy <= w < cy + H]
    rows = lambda g: '[\n' + ',\n'.join('  ' + json.dumps(r) for r in g) + ']'
    (OUT / f'rooms/{floor:02d}.json').write_text(
        '{"floor": %d,\n"tiles": %s,\n"seen": %s,\n"things": %s}\n' % (floor, rows(tiles), rows(seen), '[\n' + ',\n'.join('  ' + json.dumps(t, ensure_ascii=False) for t in things) + ']'))
    lair, pages = art.LR.drawn()[floor], art.sheet()
    like_vbxe(tiles, things, lair, pages).resize((640, 352), 0).save(OUT / f'rooms/{floor:02d}-vbxe.png')
    # the tiles of now, in the order of tiles.png
    bank = art.lair_bank(lair, pages, floor)
    colours = [(0, 0, 0)] + [art.PALETTE[art.LAIR_COLOURS[floor - 1][k] // 2] for k in (0, 1, 2)]
    flat = Image.new('RGB', (160, 176))                 # the bare room, all in sight, a pixel for a point
    for y in range(H):
        for x in range(W):
            n = tiles[y][x]
            for k in range(128 if n else 0):
                b = bank[n * 32 + k % 8 // 4 * 16 + k // 8]
                flat.putpixel((x * 8 + k % 8, y * 16 + k // 8), colours[b >> 6 - k % 4 * 2 & 3])
    flat.save(OUT / f'rooms/{floor:02d}-canvas.png')
    im = Image.new('RGB', (64, 80))
    for r, row in enumerate(art.LR.ROWS):
        for c, n in enumerate(row):
            for side in (0, 1):
                for v in range(16):
                    b = bank[n * 32 + side * 16 + v]
                    for k in range(4):
                        im.putpixel((c * 8 + side * 4 + k, r * 16 + v), colours[b >> 6 - 2 * k & 3])
    im.save(OUT / f'tiles-now/{floor:02d}.png')
    return floor, len(things), len({n for r in tiles for n in r})


if __name__ == '__main__':
    for d in ('rooms', 'tiles-now'):
        (OUT / d).mkdir(parents=True, exist_ok=True)
    with Pool(8, maxtasksperchild=1) as pool:
        print(pool.map(room, range(1, 13), 1))
    hero = art.players(art.hero_cells(art.sheet()[0][232 + 8], 8), {3, 11, 13}, {4, 2, 8, 9, 1, 5})
    im = Image.new('RGBA', (8, 16))
    for k in range(128):
        n = sum((hero[i * 16 + k // 8] >> 7 - k % 8 & 1) << i for i in (0, 1))
        if n:
            im.putpixel((k % 8, k // 8), art.PALETTE[(0xca, 0x24, 0xca | 0x24)[n - 1] // 2] + (255,))
    im.save(OUT / 'hero.png')
    chart = Image.new('RGB', (8 * 40 + 24, 16 * 20 + 14))
    from PIL import ImageDraw
    d = ImageDraw.Draw(chart)
    for n in range(128):
        x, y = 24 + n % 8 * 40, 14 + n // 8 * 20
        d.rectangle((x, y, x + 38, y + 18), fill=art.PALETTE[n])
        d.text((2, y + 4), f'{n // 8:X}x', fill=(255, 255, 255))
        d.text((24 + n % 8 * 40 + 14, 1), f'x{n % 8 * 2:X}', fill=(255, 255, 255))
    chart.save(OUT / 'colours.png')
    (OUT / 'colours.json').write_text(json.dumps({f'{n * 2:02X}': art.PALETTE[n] for n in range(128)}) + '\n')
    (OUT / 'lair-colours.json').write_text(json.dumps({str(n): dict(zip(('dark', 'light', 'middle', 'accent'), (f'{v:02X}' for v in c)))
                                                       for n, c in enumerate(art.LAIR_COLOURS, 1)}, indent=1) + '\n')
    for kind in ('now', 'vbxe'):
        a8.sheet([Image.open(OUT / f'rooms/{n:02d}-{kind}.png').resize((480, 264), 0) for n in range(1, 13)], 3, OUT / f'rooms-{kind}.png')
