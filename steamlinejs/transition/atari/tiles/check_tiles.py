#!/usr/bin/env python3
"""python3 atari/tiles/check_tiles.py: checks the tiles, writes preview.png (all frames) and board.png (three real
levels) in the real proportions: a pixel is 2 times as wide as high."""
import json, re, sys
from pathlib import Path
from PIL import Image
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from spec import COLOURS, TILES, W, H, allowed
NAME = {v: k for k, v in COLOURS.items()}
frames, failed = {}, 0
for name, n in TILES.items():
    p = HERE / (name + '.png')
    if not p.exists():
        print('%-16s missing' % name)
        continue
    im, bad = Image.open(p).convert('RGB'), []
    if im.size != (W * n, H):
        print('%-16s size %dx%d, wanted %dx%d' % ((name,) + im.size + (W * n, H)))
        failed = 1
        continue
    wrong = {c for c in set(im.getdata()) if NAME.get(c) not in allowed(name)}
    if wrong:
        bad.append('wrong colours: %s; allowed: %s' % (sorted(wrong)[:3], ', '.join(allowed(name))))
    for bx in range(0, W * n, 4):
        for by in (0, 8):
            c = {NAME.get(q) for q in im.crop((bx, by, bx + 4, by + 8)).getdata()}
            if 'dark' in c and c & {'blue', 'orange'}:
                bad.append('frame %d, block x%d y%d: dark together with blue or orange' % (bx // W, bx % W, by))
    frames[name] = [im.crop((i * W, 0, i * W + W, H)) for i in range(n)]
    failed |= bool(bad)
    print('%-16s %s' % (name, '; '.join(bad[:4]) or 'ok'))
if frames:
    out = Image.new('RGB', (16 * 26 * 2, len(frames) * 18), COLOURS['floor'])
    for y, f in enumerate(frames.values()):
        for i, t in enumerate(f):
            out.paste(t.resize((W * 2, H)), (i * (24 if len(f) == 16 else 26), y * 18 + 1))
    out.resize((out.width * 2, out.height * 2), 0).save(HERE / 'preview.png')
blank = Image.new('RGB', (W, H), COLOURS['floor'])
get = lambda name, i=0: frames[name][i % len(frames[name])] if name in frames else blank
THING = {'l': 'lock_yellow', 'x': 'lock_green', 'j': 'key_yellow', 'b': 'key_green', '*': 'crate_yellow', '$': 'crate_yellow',
         'h': 'crate_green', '3': 'body', '5': 'body_green', '0': 'crate_yellow_on', '9': 'crate_yellow_on',
         '&': 'crate_green_on', 'o': 'target', 'd': 'hazard', '%': 'flag_closed', 'a': 'flag_open'}
maps = re.findall(r'"([^"]{26})"', (HERE.parent.parent / 'levels.js').read_text())
sheet = Image.new('RGB', (3 * 13 * W + 8, 13 * H), COLOURS['dark'])
for k, (level, room) in enumerate(((10, 0), (11, 0), (19, 0))):
    m = maps[(level - 1) * 13:level * 13]
    solid = lambda x, y: not (0 <= x < 26 and 0 <= y < 13) or m[y][x] in '#zlx'
    for y in range(13):
        for x in range(13):
            wx = room * 13 + x
            c = m[y][wx]
            if c in '#z':
                t = get('wall1' if c == '#' else 'wall2', solid(wx, y - 1) + 2 * solid(wx - 1, y) + 4 * solid(wx + 1, y) + 8 * solid(wx, y + 1))
            elif c in THING:
                t = get(THING[c], x)
            else:
                t = get('gate' if wx in (12, 13) else 'floor', 0 if (3 * y + 7 * wx) % 32 > 2 else 1 + (x + y) % 3)
            sheet.paste(t, (k * (13 * W + 4) + x * W, y * H))
hero = HERE.parent / 'art/hero_idle.png'
sheet.resize((sheet.width * 4, sheet.height * 2), 0).save(HERE / 'board.png')
sys.exit(failed)
