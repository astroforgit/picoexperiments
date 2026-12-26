#!/usr/bin/env python3
"""Export the tiles in use now, in the exact layout asked for in ART-CHANNEL.md.

    python3 art-exchange/make_reference.py
"""
import json
from pathlib import Path
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
OUT = HERE / 'reference'
g = json.loads((HERE.parent / 'data/game.json').read_text())
rows = g['sheet'] + g['sheet2']
PAL = [(0, 0, 0), (29, 43, 83), (126, 37, 83), (0, 135, 81), (171, 82, 54), (95, 87, 79),
       (194, 195, 199), (255, 241, 232), (255, 0, 77), (255, 163, 0), (255, 255, 39),
       (0, 231, 88), (41, 173, 255), (131, 118, 156), (255, 119, 168), (255, 204, 170)]
LAIR = [list(range(48, 56)), list(range(56, 64)), [1, 2, 3, 32, 33, 34, 35, 36],
        [37, 38, 39, 40, 41, 42, 43, None], [16, 17] + [None] * 6]
HERO = [[240, 241, 242, 243, 232, 233, 234, 235]]
MAGE = [[248, 249, 250, 251]]
PROPS = [[376, 378, 20, 19], [68, 70, 69, 71]]


def sheet(grid, transparent):
    im = Image.new('RGBA', (8 * len(grid[0]), 8 * len(grid)))
    for r, line in enumerate(grid):
        for c, n in enumerate(line):
            for i in range(64 if n is not None else 0):
                x, y = i % 8, i // 8
                v = int(rows[n // 16 * 8 + y][n % 16 * 8 + x], 16)
                im.putpixel((c * 8 + x, r * 8 + y), PAL[v] + (0 if transparent and v == 0 else 255,))
    return im


OUT.mkdir(exist_ok=True)
for name, grid, tr in (('tiles', LAIR, False), ('props', PROPS, True), ('hero', HERO, True), ('mage', MAGE, True)):
    im = sheet(grid, tr)
    im.save(OUT / f'{name}.png')
    if name == 'tiles':
        big = Image.new('RGB', (8 * 72, 5 * 88), (60, 0, 60))
        d = ImageDraw.Draw(big)
        for r, line in enumerate(grid):
            for c, n in enumerate(line):
                if n is None:
                    continue
                t = im.crop((c * 8, r * 8, c * 8 + 8, r * 8 + 8)).resize((64, 64), Image.NEAREST)
                big.paste(t.convert('RGB'), (c * 72 + 4, r * 88 + 18))
                d.text((c * 72 + 4, r * 88 + 4), str(n), fill=(255, 255, 255))
        big.save(OUT / 'tiles-labelled.png')
# all monsters, four per row, four frames each; the labelled copy names them
mobs = [m for m in g['monsters'][1:] if not m['prop'] and m.get('role') != 'npc' and m['anim'] != 248]
grid = [sum(([m['anim'] + k for k in range(4)] for m in mobs[i:i + 4]), []) for i in range(0, len(mobs), 4)]
grid[-1] += [None] * (16 - len(grid[-1]))
im = sheet(grid, True)
im.save(OUT / 'monsters.png')
big = Image.new('RGB', (4 * 200, len(grid) * 68), (20, 20, 30))
d = ImageDraw.Draw(big)
from PIL import ImageFont
font = ImageFont.truetype('DejaVuSans.ttf', 13)
for i, m in enumerate(mobs):
    x, y = i % 4, i // 4
    cut = im.crop((x * 32, y * 8, x * 32 + 32, y * 8 + 8)).resize((192, 48), Image.NEAREST)
    big.paste(cut, (x * 200 + 4, y * 68 + 18), cut)
    d.text((x * 200 + 4, y * 68 + 1), f"{i + 1}. {m['name']}", font=font, fill=(255, 255, 255))
big.save(OUT / 'monsters-labelled.png')
pal = Image.new('RGB', (16, 1))
pal.putdata(PAL)
pal.save(OUT / 'palette16.png')
