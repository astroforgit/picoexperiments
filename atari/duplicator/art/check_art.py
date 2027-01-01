#!/usr/bin/env python3
"""Checks art/tiles (sizes, colours, the 4x8 rule) and draws art/preview.png: all sheets and three levels in real proportions."""
import re, sys
from pathlib import Path
from PIL import Image
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE)); sys.path.insert(0, str(HERE.parent / 'tools'))
from spec import *
from board import compose, tile_sheets
NAME = {v: k for k, v in COLOURS.items()}


def check(name):
    frames, allowed, clear = TILES[name]
    path, bad = HERE / 'tiles' / (name + '.png'), []
    if not path.exists():
        return ['missing']
    im = Image.open(path).convert('RGBA')
    if im.size != (frames * W, H):
        return [f'size {im.size}, should be {(frames * W, H)}']
    seen = set()
    for f in range(frames):
        for y in range(H):
            for x in range(W):
                r, g, b, a = im.getpixel((f * W + x, y))
                c = NAME.get((r, g, b)) if a == 255 else ('clear' if a == 0 else 'half transparent')
                if c == 'clear' and clear or c in allowed.split():
                    continue
                seen.add(f'{c or (r, g, b)} is not allowed (frame {f}, {x},{y})')
        for by in (0, 8):
            for bx in (0, 4):
                block = {im.getpixel((f * W + bx + x, by + y)) for x in range(4) for y in range(8)}
                if COLOURS['black'] + (255,) in block and COLOURS['green'] + (255,) in block:
                    bad.append(f'frame {f}: black and green in the same 4x8 block at {bx},{by}')
    return bad + sorted(seen)[:4]


if __name__ == '__main__':
    good = 0
    for name in TILES:
        for line in check(name)[:6]:
            print(f'{name}: {line}')
        good += not check(name)
    print(f'{good} of {len(TILES)} sheets good')
    compose(HERE / 'preview.png')
    if good < len(TILES):
        sys.exit(1)
