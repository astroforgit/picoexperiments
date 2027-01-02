#!/usr/bin/env python3
"""Checks things.png, people.png and creatures.png for the stock Atari and puts them into real rooms.

    python3 check_things.py                 (every sheet in things/; a missing one is taken from *-now.png)

Writes things/view.png (the rooms of all floors) and things/figures.png (every figure, large, in the
colours of two lairs).  Order and names of the cells: things/list.json.
"""
import json
import sys
from pathlib import Path
from PIL import Image, ImageDraw
import check_lair as CL

HERE = Path(__file__).resolve().parent
DIR = HERE / 'things'
KEYS = {(0, 0, 0): None, (96, 96, 96): 'dark', (255, 255, 255): 'light', (255, 128, 0): 'main'}
PLAN = json.loads((DIR / 'list.json').read_text())
MAY_BE_SMALL = {5, 6, 8, 10, 46, 47, 26, 28, 112, 114, 116, 186, 178, 91, 75, 88, 64, 80}


def parts(points):
    """Sizes of the pieces of a figure; corners do not join."""
    left, out = set(points), []
    while left:
        todo, n = [left.pop()], 0
        while todo:
            x, y = todo.pop()
            n += 1
            for q in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if q in left:
                    left.remove(q)
                    todo.append(q)
        out.append(n)
    return sorted(out)


def load(name):
    """-> problems, hints, {(page, picture): RGBA cell}, delivered?"""
    plan, path, bad, hints, cells = PLAN[name], DIR / f'{name}.png', [], [], {}
    given = path.exists()
    im = Image.open(path if given else DIR / f'{name}-now.png')
    size = plan['columns'] * plan['frames'] * 8, -(-len(plan['cells']) // plan['columns']) * 16
    if im.size != size:
        return [f'{im.size}, {size} wanted'], [], {}, given
    im = im.convert('RGBA')
    if {p[3] for p in im.getdata()} - {0, 255}:
        bad.append('half transparent pixels')
    odd = {p[:3] for p in im.getdata() if p[3]} - set(KEYS)
    if odd:
        return bad + [f'colours {sorted(odd)[:3]}: only black, 606060, FFFFFF and FF8000'], [], {}, given
    for c in plan['cells']:
        col, row, seen = c['cell'] % plan['columns'], c['cell'] // plan['columns'], []
        for k in range(plan['frames']):
            x, y = (col * plan['frames'] + k) * 8, row * 16
            cell = im.crop((x, y, x + 8, y + 16))
            px = {(i % 8, i // 8): KEYS[p[:3]] for i, p in enumerate(cell.getdata()) if p[3]}
            shown = {q for q, v in px.items() if v}
            who = f"{c['name']}{f' frame {k + 1}' if plan['frames'] > 1 else ''}"
            if len(shown) < 20 and c['picture'] not in MAY_BE_SMALL:
                bad.append(f'{who}: almost empty')
            loose = [n for n in parts(shown) if n <= 2] if len(shown) > 2 else []
            if loose:
                hints.append(f'{who}: {len(loose)} loose bits of one or two points')
            if c['main'] == 'accent' and shown and sum(v == 'main' for v in px.values()) < .25 * len(shown):
                bad.append(f'{who}: less than a quarter main colour, hard to tell from furniture')
            seen.append(cell.tobytes())
            cells[c['page'], c['picture'] + k] = cell
        if plan['frames'] > 1 and len(set(seen)) < 2:
            bad.append(f"{c['name']}: all frames are the same")
    return bad, hints, cells, given


def colours(floor):
    folder = next((HERE / 'lairs').glob(f'{floor}-*'))
    return folder, {k: CL.CHART[v.upper()] for k, v in json.loads((folder / 'colours.json').read_text()).items()}


def painted(cell, col, main):
    out = cell.copy()
    role = {None: (0, 0, 0), 'dark': col['dark'], 'light': col['light'], 'main': col[main]}
    out.putdata([role[KEYS[p[:3]]] + (255,) if p[3] else (0, 0, 0, 0) for p in cell.getdata()])
    return out


def room(floor, cells, main):
    folder, col = colours(floor)
    tiles_, props = (Image.open(folder / n).convert('RGBA') for n in ('tiles.png', 'props.png'))
    tiles = {n: tiles_.crop((c * 8, r * 16, c * 8 + 8, r * 16 + 16)) for r, row in enumerate(CL.ROWS) for c, n in enumerate(row)}
    data = json.loads((HERE / f'rooms/{floor:02d}.json').read_text())
    im = Image.new('RGB', (160, 176))
    put = lambda src, x, y: im.paste(src, (x * 8, y * 16), src)
    tall = {15: 18, 14: 139, 65: 45, 72: 44}
    grid = [(x, y, data['tiles'][y][x]) for y in range(11) for x in range(20)]
    for x, y, n in grid:
        if n:
            put(tiles.get(n, tiles[1]), x, y)
    things = sorted([(y, x, 0, n) for x, y, n in grid if n not in tiles and n] +
                    [(t['y'], t['x'], t['page'], t['picture']) for t in data['things'] if t['name'] != 'dusiołek'])
    for y, x, page, n in things:
        if page == 0 and n in CL.PROPS:
            k = CL.PROPS[n] * 8
            im.paste(props.crop((k, 0, k + 8, 32)), (x * 8, y * 16 - 16), props.crop((k, 0, k + 8, 32)))
        elif (page, n) in cells:
            put(painted(cells[page, n], col, main[page, n]), x, y)
            if page == 0 and n in tall:
                put(painted(cells[0, tall[n]], col, main[0, tall[n]]), x, y - 1)
    for x, y, n in grid:
        if data['seen'][y][x]:
            box = (x * 8, y * 16, x * 8 + 8, y * 16 + 16)
            part = im.crop(box)
            part.putdata([col['dark'] if data['seen'][y][x] == 1 and p not in ((0, 0, 0), col['dark']) else (0, 0, 0) for p in part.getdata()])
            im.paste(part, box)
    hero, t = Image.open(HERE / 'hero.png'), next(t for t in data['things'] if t['name'] == 'dusiołek')
    put(hero, t['x'], t['y'])
    return im


if __name__ == '__main__':
    cells, failed = {}, 0
    main = {(c['page'], c['picture'] + k): c['main'] for p in PLAN.values() for c in p['cells'] for k in range(p['frames'])}
    for name in PLAN:
        bad, hints, got, given = load(name)
        cells.update(got)
        if not given:
            print('     ', name, '(not delivered yet)')
            continue
        failed += bool(bad)
        print('FAIL' if bad else 'PASS', name, *(f'\n     {b}' for b in bad), *(f'\n     hint: {h}' for h in hints))
    view = Image.new('RGB', (3 * 488 - 8, 4 * 272 - 8), (40, 40, 40))
    for f in range(1, 13):
        view.paste(room(f, cells, main).resize((480, 264), 0), ((f - 1) % 3 * 488, (f - 1) // 3 * 272))
    view.save(DIR / 'view.png')
    figures = Image.new('RGB', (1040, 1900))
    draw, x, y = ImageDraw.Draw(figures), 8, 4
    for name, p in PLAN.items():
        for c in p['cells']:
            wide = p['frames'] * 52 + 4
            if x + wide > 1036:
                x, y = 8, y + 74
            col = colours((1, 9)[c['cell'] % 2])[1]
            for k in range(p['frames']):
                if (c['page'], c['picture'] + k) in cells:
                    pic = painted(cells[c['page'], c['picture'] + k], col, c['main']).resize((48, 48), 0)
                    figures.paste(pic, (x + k * 52, y + 14), pic)
            draw.text((x, y), f"{c['cell']} {c['name']}"[:wide // 6].encode('ascii', 'replace').decode(), fill=(190, 190, 190))
            x += wide
        x, y = 8, y + 90
    figures.crop((0, 0, 1040, y)).save(DIR / 'figures.png')
    sys.exit(bool(failed))
