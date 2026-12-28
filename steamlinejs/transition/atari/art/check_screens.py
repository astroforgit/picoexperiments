#!/usr/bin/env python3
"""Checks title.png, font_big.png and font_small.png (see ../ART-BRIEF-SCREENS.md) and writes
preview-screens.png in the real proportions.   python3 atari/art/check_screens.py"""
import colorsys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
LOGO = (255, 0, 255)                     # the program paints this colour as a moving rainbow
BG, FACE, LIGHT, SHADOW = (0, 0, 0), (255, 0, 255), (240, 240, 240), (40, 60, 140)
BIG = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789?!.:->'
TITLE, LOGO_ROWS = (160, 148), 52
bad = []


def load(name, size):
    p = HERE / name
    if not p.exists():
        print(name, 'is missing')
        return None
    im = Image.open(p).convert('RGB')
    if im.size != size:
        bad.append('%s is %dx%d, not %dx%d' % ((name,) + im.size + size))
        return None
    return im


def rainbow(y):
    return tuple(int(255 * c) for c in colorsys.hsv_to_rgb(y / 40 % 1, .65, 1))


def main():
    out = Image.new('RGB', (680, 640), (30, 30, 30))
    im = load('title.png', TITLE)
    if im:
        for y in range(TITLE[1]):
            row = {im.getpixel((x, y)) for x in range(TITLE[0])}
            if len(row) > 4:
                bad.append('title.png row %d has %d colours, 4 are possible' % (y, len(row)))
            if LOGO in row and y >= LOGO_ROWS:
                bad.append('title.png row %d: the logo colour is only for rows 0-%d' % (y, LOGO_ROWS - 1))
            for x in range(TITLE[0]):
                if im.getpixel((x, y)) == LOGO:
                    im.putpixel((x, y), rainbow(y))
        out.paste(im.resize((640, 296), 0), (20, 10))
    im = load('font_big.png', (8 * len(BIG), 16))
    if im:
        extra = set(im.getdata()) - {BG, FACE, LIGHT, SHADOW}
        if extra:
            bad.append('font_big.png has other colours: %s' % sorted(extra)[:4])
        for line, text in enumerate(('ABCDEFGHIJKLMNOPQRST', 'UVWXYZ0123456789?!.:', 'WHERE IS THE TARGET?', '-> LEVEL 19')):
            for i, c in enumerate(text):
                if c in BIG:
                    g = im.crop((BIG.index(c) * 8, 0, BIG.index(c) * 8 + 8, 16))
                    g.putdata([rainbow(k // 8 + 8) if p == FACE else p for k, p in enumerate(g.getdata())])
                    out.paste(g.resize((32, 32), 0), (20 + i * 32, 320 + line * 38))
    im = load('font_small.png', (512, 8))
    if im:
        if set(im.getdata()) - {(0, 0, 0), (255, 255, 255)}:
            bad.append('font_small.png may only have black and white')
        for line, text in enumerate(('PAN ROMEK WROCIL Z', 'JOYSTICK: MOVE', '> NOWA GRA 0123456789', 'Z UNDO  R RESTART!?')):
            for i, c in enumerate(text[:20]):
                k = ord(c) - 32
                out.paste(im.crop((k * 8, 0, k * 8 + 8, 8)).resize((32, 16), 0), (20 + i * 32, 490 + line * 24))
    out.save(HERE / 'preview-screens.png')
    print('\n'.join(bad) if bad else 'all pictures that are there are ok')


main()
