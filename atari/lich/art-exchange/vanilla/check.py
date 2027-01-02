#!/usr/bin/env python3
"""Does a room fit the stock Atari?  And how will it look on the television?

    python3 check.py 01 examples/01-a.png [--colours dark,light,middle,accent]

The picture has 160 x 176 pixels, one for each point of the machine, every field lit, no hero.  The
four colours are found by themselves (dark = the commonest, light = the brightest); name them, for
example --colours 92,0C,96,28, if that goes wrong.  Writes NAME-view.png beside it: the points in
their real shape, the remembered rooms dimmed by the game's rule, the hero in his place.
"""
import json
import sys
from collections import Counter
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
room, path = sys.argv[1], Path(sys.argv[2])
data = json.loads((HERE / f'rooms/{room}.json').read_text())
chart = {tuple(v): k for k, v in json.loads((HERE / 'colours.json').read_text()).items()}
im = Image.open(path).convert('RGB')
bad = []
if im.size != (160, 176):
    sys.exit(f'FAIL {path}: {im.size}, 160 x 176 pixels wanted')
count = Counter(im.getdata())
count.pop((0, 0, 0), None)
for c in count:
    if c not in chart:
        bad.append(f'colour {c} is not in colours.png')
if len(count) > 4:
    bad.append(f'{len(count)} colours besides black, at most 4')
name = {}
if '--colours' in sys.argv:
    for what, code in zip(('dark', 'light', 'middle', 'accent'), sys.argv[sys.argv.index('--colours') + 1].upper().split(',')):
        name[next(c for c, k in chart.items() if k == code)] = what
elif not bad:
    left = [c for c, _ in count.most_common()]
    name[left.pop(0)] = 'dark'
    if left:
        name[left.pop(max(range(len(left)), key=lambda i: sum(left[i])))] = 'light'
    name.update(zip(left, ('middle', 'accent')))
if bad:
    sys.exit('FAIL ' + '; '.join(bad))
name[(0, 0, 0)] = 'black'
dark = next((c for c, n in name.items() if n == 'dark'), (0, 0, 0))
looks, view = set(), im.copy()
for y in range(11):
    for x in range(20):
        box = (x * 8, y * 16, x * 8 + 8, y * 16 + 16)
        cell = im.crop(box)
        if {'middle', 'accent'} <= {name.get(c) for c in cell.getdata()}:
            bad.append(f'field {x},{y} has the middle colour and the accent')
        seen = data['seen'][y][x]
        if seen == 1:                       # remembered: what was dark is black, the rest is dark
            cell.putdata([dark if name.get(c) in ('light', 'middle', 'accent') else (0, 0, 0) for c in cell.getdata()])
        elif seen == 2:
            cell = Image.new('RGB', (8, 16))
        looks.add(cell.tobytes())
        view.paste(cell, box)
if len(looks) > 32:
    bad.append(f'{len(looks)} different fields on the screen, at most 32')
hero = Image.open(HERE / 'hero.png')
for t in data['things']:
    if t['name'] == 'dusiołek':
        view.paste(hero, (t['x'] * 8, t['y'] * 16), hero)
view.resize((960, 528), Image.NEAREST).save(path.with_name(path.stem + '-view.png'))
print('FAIL ' + '; '.join(bad[:12]) if bad else 'PASS', path.name, {n: chart.get(c, '00') for c, n in name.items()}, len(looks), 'different fields')
sys.exit(bool(bad))
