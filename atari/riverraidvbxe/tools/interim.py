#!/usr/bin/env python3
"""Interim art until art/ is delivered: sprites cut from the generated pictures
in art-interim/source, plus plain textures.  Writes art-interim/*.png; the
build takes art/NAME.png first."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

D = Path(__file__).resolve().parents[1] / 'art-interim'
rng = np.random.default_rng(3)
OUT = (24, 16, 30)


def cut(path, box=None):
    """Remove the flat backdrop (and shadows on it: same hue, darker)."""
    im = Image.open(D / 'source' / path).convert('RGB')
    if box:
        im = im.crop(box)
    a = np.array(im).astype(float)
    bg = np.median(np.concatenate([a[:8].reshape(-1, 3), a[-8:].reshape(-1, 3)]), 0)
    k = (a @ bg) / (bg @ bg)
    off = np.abs(a - k[..., None] * bg).max(-1)
    solid = (off > 26) | (k < .42)
    mask = Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5))
    out = im.convert('RGBA')
    out.putalpha(mask)
    return out.crop(mask.getbbox())


def fit(im, w, h, sx=1.0, bright=1.0, outline=True):
    """Shrink into w x h with hard alpha and a one-pixel dark outline."""
    iw, ih = w - 2, h - 2
    f = min(iw / im.width, ih / im.height)
    size = max(1, round(im.width * f * sx)), max(1, round(im.height * f))
    a = np.array(im).astype(float)
    a[..., :3] *= a[..., 3:] / 255                      # premultiplied
    ch = [np.array(Image.fromarray(a[..., i].astype(np.float32), 'F').resize(size, Image.BOX)) for i in range(4)]
    al = np.maximum(ch[3], 1)
    rgb = np.dstack([c * 255 / al for c in ch[:3]])
    s = Image.fromarray(np.dstack([np.clip(rgb * bright, 0, 255), np.where(ch[3] > 100, 255, 0)]).astype(np.uint8), 'RGBA')
    s = ImageEnhance.Color(s).enhance(1.25)
    o = Image.new('RGBA', (w, h))
    o.paste(s, ((w - size[0]) // 2, (h - size[1]) // 2))
    if outline:
        b = np.array(o)
        m = b[..., 3] > 0
        p = np.pad(m, 1)
        n = (p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]) & ~m
        b[n] = (*OUT, 255)
        o = Image.fromarray(b, 'RGBA')
    return o


def row(name, frames):
    w, h = frames[0].size
    o = Image.new('RGBA', (w * len(frames), h))
    for i, f in enumerate(frames):
        o.paste(f, (i * w, 0))
    o.save(D / f'{name}.png')


def noise(w, h, cells):
    """Smooth noise that wraps in both directions."""
    out = np.zeros((h, w))
    for c, amp in cells:
        g = rng.random((max(1, h // c), max(1, w // c)))
        big = Image.fromarray(np.tile(g, (3, 3)).astype(np.float32), 'F').resize((w * 3, h * 3), Image.BICUBIC)
        out += amp * np.array(big)[h:2 * h, w:2 * w]
    return (out - out.min()) / (out.max() - out.min())


def ramp(v, cols):
    cols = np.array(cols)
    return cols[np.clip((v * len(cols)).astype(int), 0, len(cols) - 1)]


LANDS = [[(14, 50, 34), (20, 66, 38), (28, 82, 42), (40, 98, 44), (56, 114, 48)],
         [(92, 42, 30), (120, 56, 32), (146, 72, 36), (168, 90, 44), (184, 108, 56)],
         [(96, 132, 172), (116, 152, 190), (138, 172, 206), (160, 192, 220), (184, 210, 230)],
         [(34, 18, 40), (46, 24, 52), (60, 32, 62), (74, 42, 70), (90, 52, 74)]]
SPECK = [(214, 60, 140), (64, 190, 180), (150, 104, 214), (255, 140, 40)]


def land(i):
    if i == 1:                                          # layered rock
        y = np.arange(64)[:, None] / 64
        v = (.5 + .5 * np.sin(2 * np.pi * (y * 4 + 1.1 * noise(320, 64, [(32, 1), (16, .4)])))) * .7 + .3 * noise(320, 64, [(4, 1), (2, .6)])
    else:
        v = noise(320, 64, [[(16, 1), (8, .8), (4, .9), (2, .7)], 0, [(32, 1), (16, .7), (4, .3)], [(16, 1), (8, 1), (2, .5)]][i])
    a = ramp(v, LANDS[i]).astype(np.uint8)
    for _ in range(46):
        x, y = rng.integers(0, 320), rng.integers(0, 64)
        a[y, x] = SPECK[i]
        a[y, (x + 1) % 320] = SPECK[i]
        a[(y + 1) % 64, x] = np.array(SPECK[i]) * .6
    Image.fromarray(a, 'RGB').save(D / f'land{i + 1}.png')
    # bank: the land, a dark rim, wet sand and foam
    b = np.zeros((64, 16, 4), np.uint8)
    e = 8 + np.round(2.2 * np.sin(np.arange(64) * 2 * np.pi / 64) + 1.6 * np.sin(np.arange(64) * 2 * np.pi * 5 / 64 + 1)).astype(int)
    for y in range(64):
        b[y, :e[y], :3] = a[y, :e[y]]
        b[y, e[y] - 2:e[y], :3] = np.array(LANDS[i][0]) * .55
        b[y, e[y], :3] = np.array(LANDS[i][4]) * .6 + 90
        b[y, e[y] + 1, :3] = (226, 246, 240)
        b[y, :e[y] + 2, 3] = 255
        if y % 7 < 3:
            b[y, e[y] + 3] = (170, 220, 224, 255)
    Image.fromarray(b, 'RGBA').save(D / f'bank{i + 1}.png')


def plants(i):
    """Rosettes and crystals, drawn large and shrunk."""
    fr = []
    for k in range(4):
        im = Image.new('RGBA', (256, 256))
        d = ImageDraw.Draw(im)
        n = 7 + 2 * k if i in (0, 3) else 5 + k
        for ring, r in enumerate((116, 84, 52)):
            for j in range(n):
                t = 2 * np.pi * (j + ring / 2) / n + k
                w = (.30 if i in (0, 3) else .5) * (1 - ring * .1)
                c = np.array(LANDS[i][4]) * (.75 + .3 * ring) + (20, 24, 16)
                c = c * (1.15 if np.cos(t + 2.3) > 0 else .8)
                if ring == 2 and k % 2:
                    c = np.array(SPECK[i])
                pts = [(128, 128)] + [(128 + r * q * np.cos(t + s), 128 + r * q * np.sin(t + s))
                                      for q, s in ((.6, -w), (1, 0), (.6, w))]
                d.polygon(pts, tuple(int(min(255, z)) for z in c) + (255,), OUT + (255,), 4)
        d.ellipse((112, 112, 144, 144), SPECK[i] + (255,), OUT + (255,), 4)
        fr.append(fit(im, 32, 32))
    row(f'decor{i + 1}', fr)


def main():
    k = cut('kestrel.png')
    rows = [fit(k, 32, 32, s, 1.08) for s in (.84, 1, .84)]
    sheet = Image.new('RGBA', (96, 64))
    for r in range(2):
        for c, f in enumerate(rows):
            f = f.copy()
            if r:                                       # the fans turn
                b = np.array(f)
                teal = (b[..., 1] > b[..., 0] + 25) & (b[..., 3] > 0)
                teal[:, 11:21] = False
                b[teal, :3] = np.clip(b[teal, :3] * 1.5 + 30, 0, 255)
                f = Image.fromarray(b, 'RGBA')
            sheet.paste(f, (c * 32, r * 32))
    sheet.save(D / 'kestrel.png')
    s = cut('creatures.png', (0, 60, 512, 500))
    row('strider', [fit(s.rotate(r, Image.BICUBIC, expand=False), 40, 24, bright=1.15) for r in (0, 3, 0, -3)])
    m = cut('creatures.png', (512, 60, 1024, 500))
    row('moth', [fit(m, 32, 24, x) for x in (1, .84, .62, .84)])
    w = cut('creatures.png', (0, 560, 512, 1000))
    w2 = w.crop((0, int(w.height * .22), w.width, int(w.height * .86)))
    row('wasp', [fit(w2, 32, 16, bright=b) for b in (1.1, 1.3, 1.1, 1.0)])
    n = cut('creatures.png', (512, 560, 1024, 1000))
    tank = n.crop((int(n.width * .27), 0, int(n.width * .73), int(n.height * .84)))
    fr = []
    for b in (1.0, 1.12, 1.25, 1.12):
        base = Image.new('RGBA', (24, 40))
        d = ImageDraw.Draw(base)
        d.ellipse((0, 2, 23, 38), (44, 150, 62, 255), OUT + (255,))
        d.ellipse((3, 5, 20, 35), (80, 190, 74, 255))
        for t in range(10):
            d.line((12, 20, 12 + 9 * np.cos(t * .628), 20 + 15 * np.sin(t * .628)), (52, 156, 64, 255))
        t = fit(tank, 20, 30, bright=b)
        base.alpha_composite(t, (2, 4))
        fr.append(base)
    row('nectar', fr)
    fr = []
    for glow in (0, 1):                                 # woven gate
        im = Image.new('RGBA', (384, 128))
        d = ImageDraw.Draw(im)
        for j in range(6):
            col = [(96, 62, 36), (128, 84, 46), (156, 106, 58)][j % 3]
            pts = [(x, 64 + 34 * np.sin(x / 26 + j * 1.05) * (.6 + .4 * (j % 2))) for x in range(0, 385, 6)]
            d.line(pts, OUT, 22, 'curve')
            d.line(pts, col, 14, 'curve')
            d.line([(x, y - 3) for x, y in pts], tuple(z + 34 for z in col), 4)
        for x in range(20, 384, 44):
            d.ellipse((x, 20 + x % 60, x + 16, 32 + x % 60), (90, 180, 70), OUT, 3)
        c = [(236, 84, 160), (255, 160, 214)][glow]
        d.polygon([(192, 4), (228, 44), (218, 104), (192, 124), (166, 104), (156, 44)], c, OUT, 6)
        d.polygon([(192, 14), (192, 112), (168, 98), (164, 48)], tuple(min(255, z + 40) for z in c))
        a = np.array(im.resize((96, 32), Image.LANCZOS))
        a[..., 3] = np.where(a[..., 3] > 110, 255, 0)
        fr.append(Image.fromarray(a, 'RGBA'))
    row('gate', fr)
    fr = []
    for f in range(8):                                  # petals and light
        im = Image.new('RGBA', (128, 128))
        d = ImageDraw.Draw(im)
        r = 18 + 6 * f
        for j in range(12):
            t = j * np.pi / 6 + f * .12 + (j % 3) * .2
            q = r * (.75 + .25 * (j % 2))
            x, y, z = 64 + q * np.cos(t), 64 + q * np.sin(t), max(3, 16 - 1.7 * f)
            d.ellipse((x - z, y - z, x + z, y + z), [(255, 214, 90), (255, 120, 60), (240, 80, 150)][j % 3])
        z = max(0, 34 - 7 * f)
        if z:
            d.ellipse((64 - z, 64 - z, 64 + z, 64 + z), (255, 250, 214))
        fr.append(im.resize((32, 32), Image.NEAREST))
    row('burst', fr)
    sh = Image.new('RGBA', (4, 12), (120, 255, 236, 255))
    ImageDraw.Draw(sh).rectangle((1, 0, 2, 9), (255, 255, 255, 255))
    sh.save(D / 'shot.png')
    for i in range(4):
        land(i)
        plants(i)
    y, x = np.mgrid[0:64, 0:320]
    p = 1.6 * noise(320, 64, [(32, 1), (16, .6)]) + y / 64 + .15 * np.sin(x * 2 * np.pi / 40)
    v = np.round((p * 8 % 8 // 1) * 255 / 7).astype(np.uint8)
    Image.fromarray(v).save(D / 'water.png')
    Image.open(D / 'source' / 'title.png').convert('RGB').resize((640, 400), Image.LANCZOS).save(D / 'title.png')
    lg = Image.new('RGBA', (1024, 256))
    d = ImageDraw.Draw(lg)
    f = ImageFont.load_default(132)
    w = d.textlength('KESTREL RUN', f)
    f = ImageFont.load_default(int(132 * 960 / w))
    for dy, c, s in ((14, OUT, 16), (0, OUT, 14), (0, (232, 116, 40), 5), (0, (255, 226, 150), 0)):
        d.text((512, 122 + dy), 'KESTREL RUN', c, font=f, anchor='mm', stroke_width=s, stroke_fill=c)
    a = np.array(lg.resize((256, 64), Image.BOX))
    a[..., 3] = np.where(a[..., 3] > 120, 255, 0)
    Image.fromarray(a, 'RGBA').save(D / 'logo.png')
    h = np.zeros((24, 320, 3))
    h[:] = np.array((120, 82, 40)) * (1.25 - np.abs(np.arange(24) - 6)[:, None, None] / 26) + noise(320, 24, [(2, 1)])[..., None] * 14
    h[0], h[-1] = (226, 178, 96), (44, 28, 22)
    him = Image.fromarray(np.clip(h, 0, 255).astype(np.uint8), 'RGB')
    d = ImageDraw.Draw(him)
    for x0, x1 in ((8, 103), (112, 207), (216, 311)):
        d.rectangle((x0 - 2, 4, x1 + 2, 19), (54, 34, 24))
        d.rectangle((x0 - 1, 5, x1 + 1, 18), (222, 172, 90))
        d.rectangle((x0, 6, x1, 17), (22, 18, 28))
    him.save(D / 'hud.png')


if __name__ == '__main__':
    main()
