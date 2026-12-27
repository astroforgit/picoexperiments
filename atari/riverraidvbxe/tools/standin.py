"""Plain stand-in pictures for art that is not delivered yet."""
import numpy as np
from PIL import Image, ImageDraw

LAND = [(38, 92, 48), (150, 84, 44), (150, 180, 210), (74, 40, 70)]
BODY = {'kestrel': (240, 190, 90), 'strider': (200, 150, 50), 'moth': (220, 80, 160),
        'wasp': (250, 230, 60), 'nectar': (80, 240, 190), 'gate': (130, 90, 50),
        'burst': (255, 170, 70), 'shot': (255, 255, 220), 'decor': (120, 170, 90), 'logo': (250, 210, 110)}


def make(name, w, h, fw, fh):
    rng = np.random.default_rng(sum(map(ord, name)))
    key = name.rstrip('0123456789')
    if key == 'land':
        n = rng.integers(-12, 12, (h // 4, w // 4, 1)).repeat(4, 0).repeat(4, 1)
        a = np.clip(np.array(LAND[int(name[-1]) - 1]) + n, 0, 255).astype(np.uint8)
        return Image.fromarray(a, 'RGB').convert('RGBA')
    if key == 'water':
        y, x = np.mgrid[0:h, 0:w]
        p = y / 16 + .6 * np.sin(x * 2 * np.pi / 80) + .4 * np.sin(x * 2 * np.pi / 32 + y * 2 * np.pi / 32)
        a = (np.floor(p * 8 % 8) * 255 / 7).round().astype(np.uint8)
        return Image.fromarray(np.dstack([a, a, a])).convert('RGBA')
    im = Image.new('RGBA', (w, h))
    d = ImageDraw.Draw(im)
    if key == 'bank':
        for y in range(h):
            e = 8 + round(3 * np.sin(y * 2 * np.pi / 64) + 2 * np.sin(y * 2 * np.pi / 16))
            d.line((0, y, e - 1, y), LAND[int(name[-1]) - 1])
            d.line((e, y, e + 1, y), (230, 245, 240))
    elif key == 'sub':                          # alpha 128 = under water
        for i in range(8):
            deep = 128 if i > 3 else 255
            x = i * 40
            d.ellipse((x + 4, 7, x + 36, 17), (*((40, 56, 72) if i > 3 else (150, 40, 44)), deep), (16, 20, 34, deep))
            d.polygon([(x + 6, 6), (x + 10, 12), (x + 6, 18)], (*((30, 44, 60) if i > 3 else (90, 100, 110)), deep))
            if i < 6:
                d.rectangle((x + 18, 9, x + 26, 15), (190, 170, 110), (30, 20, 30))
            if i in (4, 5):
                d.arc((x + 12, 4, x + 34, 20), 0, 360, (235, 250, 250))
            d.rectangle((x + 23, 11, x + 25, 13), (255, 240, 204), (22, 18, 28))
            if i > 5:
                d.line((x + 22, 9, x + 18 - i % 2, 7), (220, 245, 250))
                d.line((x + 22, 15, x + 18 - i % 2, 17), (220, 245, 250))
    elif key in ('title', 'hud'):
        d.rectangle((0, 0, w, h), (40, 60, 90) if key == 'title' else (110, 80, 40))
    else:
        for y in range(0, h, fh):
            for x in range(0, w, fw):
                d.ellipse((x + 1, y + 1, x + fw - 2, y + fh - 2), BODY[key], (30, 20, 30))
    return im
