#!/usr/bin/env python3
"""Check the delivered pictures: python3 art/check_art.py [names]
Writes art/preview.png (all sheets on the floor colour) and art/preview/NAME.gif."""
import colorsys, sys
from pathlib import Path
import numpy as np
from PIL import Image
ART = Path(__file__).resolve().parent
sys.path.insert(0, str(ART))
from spec import SPEC, FAMILY
FLOOR = (74, 47, 29)
HUES = {'yellow': (38, 62), 'green': (95, 175), 'blue': (195, 260), 'orange': (12, 40), 'red': (345, 15), 'brown': (10, 50)}


def share_of(family, a):
    """Which part of the coloured (not dark, not grey) pixels lies in the hue range of the family."""
    px = a[a[..., 3] > 0][:, :3][::7] / 255.0
    hsv = np.array([colorsys.rgb_to_hsv(*p) for p in px])
    if family == 'grey':
        return (hsv[:, 1] < .25).mean()
    hsv = hsv[(hsv[:, 1] > .25) & (hsv[:, 2] > .3)]
    if not len(hsv):
        return 0
    lo, hi = HUES[family]
    h = hsv[:, 0] * 360
    return ((h >= lo) & (h <= hi) if lo < hi else (h >= lo) | (h <= hi)).mean()


def check(name, im):
    w, h, n, kind = SPEC[name]
    if im.size != (w * n, h):
        return ['size %dx%d, wanted %dx%d' % (*im.size, w * n, h)]
    a, bad = np.asarray(im), []
    if set(np.unique(a[..., 3])) - {0, 255}:
        bad.append('alpha must be 0 or 255')
    solid = a[..., 3] > 0
    if (kind == 'full' or name[:5] in ('floor', 'wall1', 'wall2')) and not solid.all():
        bad.append('must be opaque')
    fr = [a[:, i * w:i * w + w] for i in range(n)]
    for i, f in enumerate(fr):
        if not (f[..., 3] > 0).any() and not (kind == 'once' and i == n - 1):
            bad.append('frame %d is empty' % (i + 1))
    if kind in ('loop', 'once'):
        for i in range(n if kind == 'loop' else n - 1):
            f, g = fr[i].astype(int), fr[(i + 1) % n].astype(int)
            if not (np.abs(f - g).sum(2)[(f[..., 3] > 0) | (g[..., 3] > 0)] > 24).any():
                bad.append('frames %d and %d are equal' % (i + 1, (i + 1) % n + 1))
    if kind == 'loop' and (h, w) == (48, 32):       # the feet must not slide or hover
        low = [np.where((f[..., 3] > 0).any(1))[0] for f in fr]
        low = [int(x.max()) for x in low if len(x)]
        if low and max(low) - min(low) > 3:
            bad.append('the lowest pixel moves by %d rows' % (max(low) - min(low)))
    fam = FAMILY[name]
    if fam:
        s = share_of(fam, a)
        if s < .6:
            bad.append('only %d %% of the colours are %s' % (s * 100, fam))
    return bad


def main():
    names, failed, shown = sys.argv[1:] or list(SPEC), 0, []
    for name in names:
        path = ART / (name + '.png')
        if not path.exists():
            print('%-16s missing' % name)
            continue
        im = Image.open(path).convert('RGBA')
        bad = check(name, im)
        failed += bool(bad)
        print('%-16s %s' % (name, ', '.join(bad) or 'ok'))
        w, h, n, kind = SPEC[name]
        if im.size != (w * n, h):
            continue
        if kind not in ('full', 'logo'):
            shown.append(im)
        if kind in ('loop', 'once'):
            (ART / 'preview').mkdir(exist_ok=True)
            g = []
            for i in range(n):
                b = Image.new('RGB', (w, h), FLOOR)
                f = im.crop((i * w, 0, i * w + w, h))
                b.paste(f, (0, 0), f)
                g.append(b.resize((w * 4, h * 4), Image.NEAREST))
            g[0].save(ART / 'preview' / (name + '.gif'), save_all=True, append_images=g[1:], duration=120, loop=0)
    if shown:
        sheet = Image.new('RGB', (max(i.width for i in shown), sum(i.height + 4 for i in shown)), FLOOR)
        y = 0
        for i in shown:
            sheet.paste(i, (0, y), i)
            y += i.height + 4
        sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(ART / 'preview.png')
    sys.exit(bool(failed))


main()
