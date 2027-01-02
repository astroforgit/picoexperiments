#!/usr/bin/env python3
"""The list and the templates for whoever draws the things, creatures and people of this version.

    python3 tools/things.py OUTDIR          list.json, <sheet>-now.png and <sheet>-vbxe.png

tools/art.py reads the finished sheets by the same list.
"""
import json
import sys
from pathlib import Path
from PIL import Image
import art

KEYS = {'dark': (96, 96, 96), 'light': (255, 255, 255), 'main': (255, 128, 0)}
THINGS = [
    (13, 'chest, closed'), (12, 'chest, opened'), (15, 'bookcase, full: lower half'), (14, 'bookcase, searched: lower half'),
    (18, 'bookcase, full: upper half'), (139, 'bookcase, searched: upper half'), (65, 'oak cabinet: lower half'), (45, 'oak cabinet: upper half'),
    (29, 'clay pot'), (28, 'clay pot, broken'), (27, 'jug'), (26, 'jug, broken'),
    (113, 'barrel'), (112, 'barrel, broken'), (115, 'crate'), (114, 'crate, broken'),
    (117, 'basket'), (116, 'basket, torn'), (187, 'sack'), (186, 'sack, torn'),
    (179, 'demijohn in wicker'), (178, 'demijohn, broken'), (11, 'dead body'), (10, 'dead body, searched'),
    (4, 'door in a horizontal wall, closed'), (5, 'door in a vertical wall, closed (seen from its edge)'), (7, 'iron gate in a horizontal wall'), (9, 'iron gate in a vertical wall'),
    (6, 'door in a horizontal wall, open: the frame'), (8, 'door in a vertical wall, open: the frame'), (47, 'trap: holes in the floor, spikes still inside'), (46, 'trap: spikes out'),
    (25, 'altar'), (24, 'anvil'), (23, 'workbench beside the anvil'),
    (22, 'well, full'), (21, 'well, dry'), (31, 'lever, up'), (30, 'lever, down'),
    (154, 'gravestone'), (72, 'urn: lower half'), (44, 'urn: upper half'), (75, 'candles, burning'),
    (66, 'table'), (67, 'chair'), (73, 'bench'), (74, 'bench with things on it'),
    (82, 'table, worn'), (83, 'chair, worn'), (89, 'bench, worn'), (90, 'bench with things on it, worn'),
    (91, 'candles, burnt down'), (81, 'broken chair'), (88, 'rubble'), (64, 'flat grating'),
    (80, 'flat grating, worn')]


def creatures(game):
    """[(page, first picture, name, what it is like)] in the order of creatures.png."""
    out = []
    for i, m in enumerate(game['monsters'], 1):
        if m['prop'] or i == 1:
            continue
        page, n = (3, 4) if m.get('role') == 'thief' else divmod(m['anim'], 256)
        out.append((page, n, m['name'].replace('^', ''), f"level {m['depth']}" if m['depth'] < 90 else m.get('role') or 'special'))
    return sorted(out, key=lambda c: (c[3][:5] != 'level', c[3]))


def people(game):
    out = [(2, n, f"character of floor {game['npcs'][n if n < 7 else 8]['floor']}") for n in range(8)]
    out += [(3, n, f"visitor {n + 1}") for n in range(3)] + [(3, 3, f"character of floor {game['npcs'][11]['floor']}")]
    return out + [(0, 171, f"character of floor {game['npcs'][9]['floor']}"), (0, 176, 'visitor 4, a knight'), (0, 177, 'visitor 5, a moth woman')]


def layout():
    """{sheet: (columns, frames, [cells])}; a cell: page, picture, name, colour."""
    game = art.LD.load_game(None)
    return {'things': (8, 1, [dict(page=0, picture=n, name=w, main='accent' if n in (46, 47) else 'middle') for n, w in THINGS]),
            'people': (8, 1, [dict(page=p, picture=n, name=w, main='accent') for p, n, w in people(game)]),
            'creatures': (4, 4, [dict(page=p, picture=n, name=f'{w} ({d})', main='accent') for p, n, w, d in creatures(game)])}


def main(out):
    out.mkdir(parents=True, exist_ok=True)
    pages, plan = art.sheet(), layout()
    (out / 'list.json').write_text(json.dumps({k: dict(columns=c, frames=f, cells=[dict(cell=i, **x) for i, x in enumerate(cells)])
                                               for k, (c, f, cells) in plan.items()}, ensure_ascii=False, indent=1) + '\n')
    for name, (cols, frames, cells) in plan.items():
        size = cols * frames * 8, -(-len(cells) // cols) * 16
        now, vbxe = Image.new('RGBA', size), Image.new('RGBA', size)
        for i, c in enumerate(cells):
            four = [pages[c['page']][c['picture'] + k] for k in range(frames)]
            level = art.levels([v for f in four for v in f])
            for k, f in enumerate(four):
                x0, y0 = (i % cols * frames + k) * 8, i // cols * 16
                data = art.sprite(f, level)
                for p in range(128):
                    at = p % 8 // 4 * 16 + p // 8
                    v, m = (data[at + s] >> 6 - p % 4 * 2 & 3 for s in (0, 32))
                    if m:
                        now.putpixel((x0 + p % 8, y0 + p // 8), ((0, 0, 0), KEYS['dark'], KEYS['light'], KEYS['main'])[v] + (255,))
                    if f[p // 16 * 8 + p % 8]:
                        vbxe.putpixel((x0 + p % 8, y0 + p // 8), art.PICO[f[p // 16 * 8 + p % 8]] + (255,))
        now.save(out / f'{name}-now.png')
        vbxe.save(out / f'{name}-vbxe.png')


if __name__ == '__main__':
    main(Path(sys.argv[1]))
