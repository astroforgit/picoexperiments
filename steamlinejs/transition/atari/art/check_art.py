#!/usr/bin/env python3
"""python3 atari/art/check_art.py [names]: checks size and colours, writes preview.png in the real proportions."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
ART = Path(__file__).resolve().parent
sys.path.insert(0, str(ART))
from spec import COLOURS, HERO, SPEC
FLOOR = COLOURS['brown']


def check(name, a):
    w, h, n = SPEC[name]
    if a.shape[:2] != (h, w * n):
        return ['size %dx%d, wanted %dx%d' % (a.shape[1], a.shape[0], w * n, h)]
    allowed = HERO if name.startswith('hero_') else COLOURS
    bad, see = [], a[..., 3] > 0
    if set(np.unique(a[..., 3])) - {0, 255}:
        bad.append('alpha must be 0 or 255')
    wrong = {tuple(int(v) for v in p[:3]) for p in a[see]} - set(allowed.values())
    if wrong:
        bad.append('%d colours that are not in the list, for example %s' % (len(wrong), sorted(wrong)[0]))
    if name.startswith(('wall', 'floor')) and not see.all():
        bad.append('must be opaque')
    if name.startswith('hero_'):
        for i in range(n):
            for c, rgb in allowed.items():
                cols = np.where((see & (a[..., :3] == rgb).all(2))[:, i * w:i * w + w].any(0))[0]
                if len(cols) and cols.max() - cols.min() > 7:
                    bad.append('frame %d: %s is %d pixels wide, at most 8' % (i + 1, c, cols.max() - cols.min() + 1))
    for i in range(n - 1):
        if (a[:, i * w:i * w + w] == a[:, i * w + w:i * w + 2 * w]).all():
            bad.append('frames %d and %d are equal' % (i + 1, i + 2))
    return bad


failed, rows = 0, []
for name in sys.argv[1:] or SPEC:
    path = ART / (name + '.png')
    if not path.exists():
        print('%-16s missing' % name)
        continue
    im = Image.open(path).convert('RGBA')
    bad = check(name, np.asarray(im))
    failed += bool(bad)
    print('%-16s %s' % (name, ', '.join(bad) or 'ok'))
    w, h, n = SPEC[name]
    if im.size != (w * n, h):
        continue
    dot = 2 if name.startswith('hero_') else 4             # a pixel is 2 (hero) or 4 (tile) times as wide as high
    gap = 0 if name.startswith('wall') else 1
    row = Image.new('RGBA', (n * (w + gap) * dot, h + 2), FLOOR + (255,))
    for i in range(n):
        f = im.crop((i * w, 0, i * w + w, h)).resize((w * dot, h), Image.NEAREST)
        row.paste(f, (i * (w + gap) * dot, 1), f)
    rows.append(row)
if rows:
    out = Image.new('RGB', (max(r.width for r in rows), sum(r.height for r in rows)), FLOOR)
    y = 0
    for r in rows:
        out.paste(r, (0, y))
        y += r.height
    out.resize((out.width * 4, out.height * 4), Image.NEAREST).save(ART / 'preview.png')
sys.exit(bool(failed))
