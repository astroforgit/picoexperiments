#!/usr/bin/env python3
"""Draw art/logo.png, the RUDA lettering of the title: 64 wide pixels x 80 lines
in the title's four colours (0 background, 1 dark hair, 2 hair, 3 light).

    python3 tools/logo.py FONT.TTF      # made with Brush Script MT

The PNG is what tools/build.py uses; it may also be edited by hand.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H, K = 128, 80, 8                    # square pixels and oversampling
word = Image.new('L', (1800, 900))
ImageDraw.Draw(word).text((200, 200), 'Ruda', font=ImageFont.truetype(sys.argv[1], 400), fill=255)
word = word.rotate(7, Image.BICUBIC, expand=True)
word = word.crop(word.getbbox()).resize((120 * K, 60 * K), Image.LANCZOS)
big = Image.new('L', (W * K, H * K))
big.paste(word, (4 * K, 3 * K))
pen = ImageDraw.Draw(big)
for i in range(1001):                   # brush stroke below, thin at both ends
    t = i / 1000
    x, y = 22 + 98 * t, 73 - 13 * t - 5 * np.sin(np.pi * t)
    r = .4 + 2.3 * np.sin(np.pi * t ** .6)
    pen.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=255)
edge = big.filter(ImageFilter.MaxFilter(2 * K + 1)).filter(ImageFilter.MaxFilter(2 * K + 1))
shadow = Image.new('L', big.size)
shadow.paste(edge, (2 * K, 2 * K))
small = lambda image, limit: np.array(image.resize((W // 2, H), Image.BOX)) > limit
core = small(big, 118)
out = (small(edge, 128) | small(shadow, 128)).astype(np.uint8)
line = np.mgrid[0:H, 0:W // 2][0]
shade = (line - 5) / 60                 # light above, hair colour below
light = shade < .5
out[core] = np.where(light, 3, 2)[core]
image = Image.fromarray(out, 'P')
image.putpalette([0, 25, 68, 112, 0, 0, 192, 85, 40, 255, 224, 130])
image.save(Path(__file__).resolve().parents[1] / 'art' / 'logo.png')
