#!/usr/bin/env python3
"""The pictures of the title, from the generated sources to pixels: art/title-logo.png (248 x 48), art/title-emblem.png
(96 x 48), together 24 colours.  Run it only after changing a source; the build uses the results."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
ART = Path(__file__).resolve().parents[1] / 'art'


def fit(name, box, size, canvas, edge, sharp):
    im = Image.open(ART / name).convert('RGB').crop(box).resize(size, Image.LANCZOS)
    im = im.filter(ImageFilter.UnsharpMask(.7, sharp, 0))
    out = Image.new('RGB', canvas)
    out.paste(im, ((canvas[0] - size[0]) // 2, canvas[1] - size[1]))
    a = np.array(out).astype(int)
    dark = a.max(2) < edge                          # black that touches the border is see-through
    see = np.zeros_like(dark)
    see[0], see[-1], see[:, 0], see[:, -1] = dark[0], dark[-1], dark[:, 0], dark[:, -1]
    while True:
        g = see.copy()
        g[1:] |= see[:-1]; g[:-1] |= see[1:]; g[:, 1:] |= see[:, :-1]; g[:, :-1] |= see[:, 1:]
        g &= dark
        if (g == see).all():
            return out, ~see
        see = g


logo, l = fit('title-logo-source.png', (45, 118, 1515, 400), (248, 48), (248, 48), 60, 70)
face, f = fit('title-emblem-source.png', (212, 22, 1068, 608), (70, 48), (96, 48), 30, 60)
both = np.concatenate([np.array(logo)[l], np.array(face)[f]])
pal = Image.fromarray(both[None]).quantize(24, method=Image.MAXCOVERAGE, kmeans=6)
for im, solid, name in ((logo, l, 'title-logo.png'), (face, f, 'title-emblem.png')):
    q = np.array(im.quantize(palette=pal, dither=Image.Dither.NONE).convert('RGB'))
    Image.fromarray(np.dstack([q, solid * np.uint8(255)]) * solid[..., None].astype(np.uint8)).save(ART / name, optimize=True)
