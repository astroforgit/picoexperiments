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
    elif key in ('title', 'hud'):
        d.rectangle((0, 0, w, h), (40, 60, 90) if key == 'title' else (110, 80, 40))
    else:
        for y in range(0, h, fh):
            for x in range(0, w, fw):
                d.ellipse((x + 1, y + 1, x + fw - 2, y + fh - 2), BODY[key], (30, 20, 30))
    return im
