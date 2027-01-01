#!/usr/bin/env python3
"""The pilot of the title from ART's large picture: art/title-pilot.png (164 x 76).  He and the logo (art/title-logo-art.png)
share 24 colours, so the logo is written again with them: art/title-logo.png.  Run it only after changing a source."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
ART = Path(__file__).resolve().parents[1] / 'art'


def outside(dark):
    """What is dark and touches the border."""
    see = np.zeros_like(dark)
    see[0], see[:, 0], see[:, -1] = dark[0], dark[:, 0], dark[:, -1]
    while True:
        g = see.copy()
        g[1:] |= see[:-1]; g[:-1] |= see[1:]; g[:, 1:] |= see[:, :-1]; g[:, :-1] |= see[:, 1:]
        g &= dark
        if (g == see).all():
            return see
        see = g


big = Image.open(ART / 'title-source-art.png').convert('RGBA')
flat = Image.new('RGB', big.size)
flat.paste(big, mask=big.getchannel('A'))
im = flat.crop((68, 348, 1472, 1011)).resize((161, 76), Image.LANCZOS).filter(ImageFilter.UnsharpMask(.6, 80, 0))
pilot = Image.new('RGB', (164, 76))
pilot.paste(im, (1, 0))
solid = ~outside(np.array(pilot).max(2) < 40)
for y in range(56, 76):                             # the collar is dark, but not see-through
    x = np.flatnonzero(solid[y])
    solid[y, x[0]:x[-1] + 1] = True
grow = solid.copy()                                 # a dark line around him
grow[1:] |= solid[:-1]; grow[:-1] |= solid[1:]; grow[:, 1:] |= solid[:, :-1]; grow[:, :-1] |= solid[:, 1:]
logo = Image.open(ART / 'title-logo-art.png').convert('RGBA')
lsolid = np.array(logo)[..., 3] > 0
black = Image.new('RGB', logo.size)
black.paste(logo, mask=logo.getchannel('A'))
logo = black
for y in range(48):                                 # narrow gaps between the letters are black
    x = np.flatnonzero(lsolid[y])
    for p, q in zip(x, x[1:]):
        if q - p < 14:
            lsolid[y, p:q] = True
both = np.concatenate([np.array(pilot)[grow], np.array(logo)[lsolid]])
pal = Image.fromarray(both[None]).quantize(24, method=Image.MAXCOVERAGE, kmeans=8)
for im, mask, name in ((pilot, grow, 'title-pilot.png'), (logo, lsolid, 'title-logo.png')):
    q = np.array(im.quantize(palette=pal, dither=Image.Dither.NONE).convert('RGB'))
    Image.fromarray(np.dstack([q, np.full(mask.shape, 255, np.uint8)]) * mask[..., None].astype(np.uint8)).save(ART / name, optimize=True)
