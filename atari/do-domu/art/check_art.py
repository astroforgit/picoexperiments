#!/usr/bin/env python3
"""Check the delivered pictures: python3 art/check_art.py [names]
Writes art/preview.png (real size and enlarged) and art/preview/NAME.gif."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
sys.path.insert(0, str(Path(__file__).resolve().parent))
from spec import SPEC
ART = Path(__file__).resolve().parent
NIGHT = (44, 48, 66)
LIMIT = 180000                  # bytes of video memory for all cropped figures


def frames(im, w, n):
    return [im.crop((i * w, 0, i * w + w, im.height)) for i in range(n)]


def check(name, im):
    w, h, n, kind = SPEC[name]
    if im.size != (w * n, h):
        return ['size %dx%d, wanted %dx%d' % (*im.size, w * n, h)], 0
    a = np.asarray(im)
    bad = []
    if set(np.unique(a[..., 3])) - {0, 255}:
        bad.append('alpha must be 0 or 255')
    solid = a[..., 3] > 0
    if kind in ('full', 'ground', 'scene') and not solid.all():
        bad.append('must be opaque')
    if kind == 'edge':
        if solid[16:208, 16:304].any():
            bad.append('the board (x 16-303, y 16-207) must be transparent')
        if not (solid[:16].all() and solid[:, :16].all() and solid[:, 304:].all()):
            bad.append('the border has holes')
        return bad, 0
    size, fr = 0, [a[:, i * w:i * w + w] for i in range(n)]
    for i, f in enumerate(fr):
        s = f[..., 3] > 0
        if not s.any():
            if kind != 'once':
                bad.append('frame %d is empty' % (i + 1))
            continue
        ys, xs = np.where(s)
        size += (xs.max() - xs.min() + 1) * (ys.max() - ys.min() + 1)
    if n > 1:
        for i in range(n if kind == 'loop' else n - 1):
            j = (i + 1) % n
            vis = (fr[i][..., 3] > 0) | (fr[j][..., 3] > 0)
            diff = (np.abs(fr[i].astype(int) - fr[j].astype(int)).sum(2) > 24) & vis
            if not diff.any():
                bad.append('frames %d and %d are equal' % (i + 1, j + 1))
        if kind == 'scene':
            moving = np.zeros((h, w), bool)
            for f in fr[1:]:
                moving |= (f != fr[0]).any(2)
            share = moving.mean()
            if share > .35:
                bad.append('%d %% of the picture changes, at most 35 %%' % (share * 100))
    return bad, size if kind in ('loop', 'once') else 0


def main():
    names = sys.argv[1:] or list(SPEC)
    failed, total, shown = False, 0, []
    for name in names:
        path = ART / (name + '.png')
        if not path.exists():
            print('%-14s missing' % name)
            continue
        im = Image.open(path).convert('RGBA')
        bad, size = check(name, im)
        failed |= bool(bad)
        total += size
        print('%-14s %s' % (name, ', '.join(bad) or 'ok'))
        if not bad:
            shown.append((name, im))
            w, h, n, kind = SPEC[name]
            if n > 1 and kind not in ('tiles', 'ground'):
                (ART / 'preview').mkdir(exist_ok=True)
                g = []
                for f in frames(im, w, n):
                    b = Image.new('RGB', f.size, NIGHT)
                    b.paste(f, (0, 0), f)
                    g.append(b.resize((w * 4, h * 4), Image.NEAREST))
                g[0].save(ART / 'preview' / (name + '.gif'), save_all=True, append_images=g[1:], duration=120, loop=0)
    if len(names) == len(SPEC):
        print('figures use %d of %d bytes' % (total, LIMIT))
        failed |= total > LIMIT
    if shown:
        rows = [(n, i) for n, i in shown if SPEC[n][3] not in ('edge', 'full')]
        H = sum(i.height * 3 + 14 for _, i in rows) + 10
        sheet = Image.new('RGB', (1960, max(H, 40)), NIGHT)
        d, y = ImageDraw.Draw(sheet), 4
        for n, i in rows:
            d.text((4, y), n, fill=(255, 255, 255))
            y += 12
            sheet.paste(i, (4, y), i)
            k = 3 if i.width <= 480 else 1
            b = i.resize((i.width * k, i.height * k), Image.NEAREST)
            sheet.paste(b, (500 if k == 3 else 980, y), b)
            y += i.height * 3 + 2
        sheet.save(ART / 'preview.png')
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
