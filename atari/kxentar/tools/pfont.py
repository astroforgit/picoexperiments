"""The proportional font for dialogue and cutscene text: DejaVu Sans
(Bitstream Vera licence, free to embed) rasterised for VBXE HR pixels
(640x200, about 2.4 times as tall as wide), then hand fixes.

glyphs() -> {code: (rows, width)}: rows = 10 ints of 16 bits (MSB = the
left pixel), cap height rows 1..6, baseline under row 6, descenders 7..8.
Only printable ASCII; the other codes keep the game's own glyphs.

    python3 tools/pfont.py      -> gen/fonts/pfont.png (the glyph sheet)
"""
from pathlib import Path

FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
SIZE = 17
THR = 90
ROOT = Path(__file__).resolve().parent.parent

# hand fixes: code -> 10 rows as strings ('#' = on), then the width
FIX = {
    ord('i'): (['......', '..##..', '......', '..##..', '..##..', '..##..',
                '..##..', '......', '......', '......'], 6),
    ord('j'): (['......', '..##..', '......', '..##..', '..##..', '..##..',
                '..##..', '..##..', '###...', '......'], 6),
    ord('I'): (['.......', '.######', '...##..', '...##..', '...##..', '...##..',
                '.######', '.......', '.......', '.......'], 8),
    ord('?'): (['..........', '..######..', '.......##.', '.....###..', '....##....',
                '..........', '....##....', '..........', '..........', '..........'], 10),
    ord('~'): (['..........', '..........', '..........', '..###...#.', '.#...###..',
                '..........', '..........', '..........', '..........', '..........'], 11),
}


def _raster():
    import numpy as np
    from PIL import Image, ImageDraw, ImageFont
    f = ImageFont.truetype(FONT, SIZE)
    out = {}
    for c in range(33, 127):
        ch = chr(c)
        adv = f.getlength(ch)
        w = int(adv) + 4
        im = Image.new('L', (w, 48))
        ImageDraw.Draw(im).text((1, 0), ch, font=f, fill=255)
        im = im.resize((w, 24), Image.BOX)          # tall pixels: half height
        g = np.array(im)[1:11] > THR
        rows = []
        for r in range(10):
            v = 0
            for x in range(min(16, w)):
                if g[r, x]:
                    v |= 0x8000 >> x
            rows.append(v)
        out[c] = (rows, min(16, max(3, round(adv) + 1)))
    return out


def glyphs():
    g = _raster()
    for c, (rows, w) in FIX.items():
        g[c] = ([int(r.ljust(16, '.').replace('#', '1').replace('.', '0'), 2) for r in rows], w)
    return g


def sheet(path):
    from PIL import Image
    g = glyphs()
    cols = 16
    im = Image.new('L', (cols * 18, 6 * 12), 40)
    px = im.load()
    for i, c in enumerate(range(32, 128)):
        if c not in g:
            continue
        rows, w = g[c]
        ox, oy = (i % cols) * 18 + 1, (i // cols) * 12 + 1
        for x in range(w):
            for y in range(10):
                px[ox + x, oy + y] = 90
        for y, v in enumerate(rows):
            for x in range(16):
                if v & (0x8000 >> x):
                    px[ox + x, oy + y] = 255
    im.resize((im.width * 4, im.height * 8), Image.NEAREST).save(path)


if __name__ == '__main__':
    p = ROOT / 'gen' / 'fonts' / 'pfont.png'
    p.parent.mkdir(parents=True, exist_ok=True)
    sheet(p)
    print(p)
