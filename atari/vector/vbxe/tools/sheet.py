#!/usr/bin/env python3
"""sheet.py OUT.png COLUMNS PICTURE... : pictures side by side"""
import sys
from PIL import Image
ims = [Image.open(f).convert('RGB') for f in sys.argv[3:]]
w, h, c = max(i.width for i in ims), max(i.height for i in ims), int(sys.argv[2])
out = Image.new('RGB', (w * c, h * ((len(ims) + c - 1) // c)))
for i, im in enumerate(ims):
    out.paste(im, (i % c * w, i // c * h))
out.save(sys.argv[1])
