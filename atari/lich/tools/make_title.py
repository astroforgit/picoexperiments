#!/usr/bin/env python3
"""Paint the title screen: data/title.png (128x128, at most 96 colours).

  python3 tools/make_title.py [--font FONT.ttf]

Uses art-exchange/title/background.png (any square picture) and
art-exchange/title/logo.png (128 pixels wide, transparent) when they exist.
Otherwise the picture is cut from the intro art and the logo is lettered with
the font.  data/title.png is kept in the repository, so a normal build needs
neither this script nor the font.  Run tools/make_data.py afterwards.
"""
import argparse
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent.parent
ART = HERE / 'art-exchange/title'
COLOURS = 96
LOGO_BOTTOM = 86            # the moving story, the prompt and the author stand below


def background():
    own = ART / 'background.png'
    if own.exists():
        return Image.open(own).convert('RGB').resize((128, 128), Image.LANCZOS)
    im = Image.open(HERE / 'intro-slideshow/assets/frog-goblin/scene-1.png').convert('RGB')
    im = im.crop((104, 0, 500, 396)).resize((128, 128), Image.LANCZOS)
    im = im.filter(ImageFilter.UnsharpMask(0.8, 70, 0))
    return ImageEnhance.Brightness(im).enhance(1.08)


def shade(im):
    """Darken the ground so that the logo and the text can be read."""
    px = im.load()
    for y in range(56, 128):
        k = max(0.13, 1 - (y - 56) / 32)
        for x in range(128):
            px[x, y] = tuple(int(c * k) for c in px[x, y])
    return im


def lettering(font_path):
    """The word at 8x size: letters hop on the line, gold to rust, dark rim."""
    s = 8
    font = ImageFont.truetype(font_path, 21 * s)
    mask = Image.new('L', (128 * s, 36 * s), 0)
    word, hop = 'Dusiołek', [0, 1, -1, 1, 0, -1, 1, 0]
    width = sum(font.getlength(c) for c in word)
    room = 122 * s
    if width > room:
        font = font.font_variant(size=int(21 * s * room / width))
        width = sum(font.getlength(c) for c in word)
    x = (128 * s - width) / 2
    draw = ImageDraw.Draw(mask)
    for c, h in zip(word, hop):
        draw.text((x, 27 * s + h * s), c, font=font, fill=255, anchor='ls')
        x += font.getlength(c)
    grow = lambda m, r: m.filter(ImageFilter.MaxFilter(2 * r + 1))
    rim = grow(grow(mask, s // 2), s // 2)
    box = mask.getbbox()
    face = Image.new('RGB', mask.size)
    fd = ImageDraw.Draw(face)
    stops = [(0, (255, 246, 178)), (.45, (250, 190, 62)), (.55, (214, 122, 30)), (1, (122, 44, 20))]
    for y in range(mask.height):
        t = min(1, max(0, (y - box[1]) / (box[3] - box[1])))
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if a <= t <= b:
                k = (t - a) / (b - a)
                fd.line((0, y, mask.width, y), fill=tuple(int(p + (q - p) * k) for p, q in zip(ca, cb)))
                break
    # a lit upper edge
    edge = ImageChops.subtract(mask, ImageChops.offset(mask, 0, s))
    face.paste((255, 255, 226), mask=edge)
    out = Image.new('RGBA', mask.size, (0, 0, 0, 0))
    out.paste((12, 8, 14, 255), (0, s), ImageChops.offset(rim, 0, 0))
    out.paste((38, 16, 14, 255), mask=rim)
    out.paste(face, mask=mask)
    out = out.resize((128, 36), Image.BOX)
    return out.crop((0, out.getbbox()[1], 128, out.getbbox()[3]))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--font', default='/mnt/c/Windows/Fonts/RAVIE.TTF')
    args = ap.parse_args()
    im = shade(background())
    logo = ART / 'logo.png'
    logo = Image.open(logo).convert('RGBA') if logo.exists() else lettering(args.font)
    im.paste(logo, ((128 - logo.width) // 2, LOGO_BOTTOM - logo.height), logo)
    im = im.quantize(COLOURS, Image.MEDIANCUT, kmeans=4, dither=Image.NONE)
    im.save(HERE / 'data/title.png')
    print('data/title.png:', len(im.getcolors()), 'colours')


if __name__ == '__main__':
    main()
