#!/usr/bin/env python3
"""Checks the pictures of one floor for the stock Atari and builds a real room from them.

    python3 check_lair.py 1-rdzokrata        (a folder in lairs/; no name: all of them)

Writes view.png into the folder: the room of rooms/NN.json as on the television, with the remembered
part, the hero, the decorations and the props.  The things in the room stay out.
"""
import json
import sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
ROWS = [range(48, 56), range(56, 64), [1, 2, 3, 32, 33, 34, 35, 36], range(37, 44), [16, 17]]
SIZES = {'tiles.png': (64, 80), 'decor.png': (16, 24), 'props.png': (32, 32)}
WALL_LEAST, FLOOR_LEAST = .36, .06
DARK_LEAST = 28         # brightness of the dark colour, 0..255: remembered rooms have no other
PROPS = {68: 0, 84: 0, 70: 1, 86: 1, 69: 2, 85: 2, 71: 3, 87: 3}
CHART = {k: tuple(v) for k, v in json.loads((HERE / 'colours.json').read_text()).items()}


def check(folder):
    bad, pics = [], {}
    col = json.loads((folder / 'colours.json').read_text())
    if sorted(col) != ['accent', 'dark', 'light', 'middle'] or any(str(v).upper() not in CHART for v in col.values()):
        return ['colours.json: dark, light, middle and accent with codes of colours.png wanted']
    col = {k: CHART[v.upper()] for k, v in col.items()}
    if len(set(col.values()) | {(0, 0, 0)}) < 5:
        bad.append('two of the colours look the same')
    glow = sum(a * b for a, b in zip((.3, .59, .11), col['dark']))
    if glow < DARK_LEAST:
        bad.append(f'dark: brightness {glow:.0f}, at least {DARK_LEAST} (remembered rooms are hard to see)')
    fine = {(0, 0, 0), col['dark'], col['light'], col['middle']}
    for name, size in SIZES.items():
        im = pics[name] = Image.open(folder / name).convert('RGBA')
        if im.size != size:
            return [f'{name}: {im.size}, {size} wanted']
        if {p[3] for p in im.getdata()} - {0, 255}:
            bad.append(f'{name}: half transparent pixels')
        odd = {p[:3] for p in im.getdata() if p[3]} - fine
        if odd:
            bad.append(f'{name}: {sorted(odd)[:3]} is not black, dark, light or middle')
    if any(p[3] == 0 for p in pics['tiles.png'].getdata()):
        bad.append('tiles.png: transparent pixels')
    if bad:
        return bad
    cut = lambda name, x, y: pics[name].crop((x * 8, y * 16, x * 8 + 8, y * 16 + 16))
    tiles = {n: cut('tiles.png', c, r) for r, row in enumerate(ROWS) for c, n in enumerate(row)}
    share = lambda n, *names: sum(p[:3] in [col[k] for k in names] for p in tiles[n].getdata()) / 128
    for n in range(48, 64):
        if share(n, 'light', 'middle') < WALL_LEAST:
            bad.append(f'wall {n}: only {share(n, "light", "middle"):.0%} light and middle, {WALL_LEAST:.0%} wanted (it falls apart when remembered)')
    for n in (1, 32, 33, 34, 36, 37, 38, 40, 41, 42):
        if share(n, 'light', 'middle') > .04:
            bad.append(f'floor {n}: {share(n, "light", "middle"):.0%} light and middle, too loud')
        if share(n, 'dark') < FLOOR_LEAST:
            bad.append(f'floor {n}: {share(n, "dark"):.0%} dark, at least {FLOOR_LEAST:.0%} (it looks like nothing at all)')
    data = json.loads((HERE / f'rooms/{int(folder.name.split("-")[0]):02d}.json').read_text())
    im = Image.new('RGB', (160, 176))
    put = lambda src, x, y, top=0: im.paste(src, (x * 8, y * 16 + top), src)
    at = {(x, y): data['tiles'][y][x] for y in range(11) for x in range(20)}
    for (x, y), n in at.items():
        if n:
            put(tiles.get(n, tiles[1]), x, y)
    for (x, y), n in at.items():                        # a decoration now and then
        if n in (54, 55) and at.get((x, y + 1)) in (2, 35, 39, 43) and (x + y) % 5 in (1, 3):
            k = (x + y) % 5 // 3
            put(pics['decor.png'].crop((k * 8, 0, k * 8 + 8, 24)), x, y)
    for (x, y), n in at.items():
        if n in PROPS:
            put(pics['props.png'].crop((PROPS[n] * 8, 0, PROPS[n] * 8 + 8, 32)), x, y, -16)
    for (x, y) in at:
        seen, box = data['seen'][y][x], (x * 8, y * 16, x * 8 + 8, y * 16 + 16)
        if seen:
            cell = im.crop(box)
            cell.putdata([col['dark'] if seen == 1 and p in (col['light'], col['middle']) else (0, 0, 0) for p in cell.getdata()])
            im.paste(cell, box)
    hero = Image.open(HERE / 'hero.png')
    t = next(t for t in data['things'] if t['name'] == 'dusiołek')
    put(hero, t['x'], t['y'])
    im.resize((960, 528), Image.NEAREST).save(folder / 'view.png')
    return bad


if __name__ == '__main__':
    folders = [HERE / 'lairs' / n for n in sys.argv[1:]] or sorted((p.parent for p in (HERE / 'lairs').glob('*/tiles.png')), key=lambda p: int(p.name.split('-')[0]))
    failed = 0
    for f in folders:
        bad = check(f)
        failed += bool(bad)
        print('FAIL' if bad else 'PASS', f.name, *(f'\n     {b}' for b in bad))
    sys.exit(bool(failed))
