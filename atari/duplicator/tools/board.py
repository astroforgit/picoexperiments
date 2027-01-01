"""Which tile lies where: used by the build (tools/make_data.py) and by the preview (art/check_art.py)."""
import sys
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'art'))
from spec import W, H, COLOURS, TILES
import levels as lv
BLACK, FLOOR = COLOURS['black'] + (255,), COLOURS['floor'] + (255,)


def tile_sheets():
    """name -> list of frames; the optional exit_left, exit_right are made from exit when missing."""
    out = {}
    for name, (n, _, _) in list(TILES.items()) + [('exit_right', (4, '', 0)), ('exit_left', (4, '', 0))]:
        path = ROOT / 'art/tiles' / (name + '.png')
        if path.exists():
            im = Image.open(path).convert('RGBA')
            out[name] = [im.crop((f * W, 0, f * W + W, H)) for f in range(n)]
    for name, angle in (('exit_right', 270), ('exit_left', 90)):
        if name not in out and 'exit' in out:         # square on the screen: 8 wide pixels = 16 lines
            out[name] = [f.resize((16, 16), 0).rotate(angle).resize((8, 16), 0) for f in out['exit']]
    return out


def is_wall(base, x, y):
    return not (0 <= x < lv.W and 0 <= y < lv.H) or 1 <= base[y * lv.W + x] <= 4


def ground(base, x, y, state=0):
    """-> key of the tile: (sheet, frame, overlay sheet, overlay frame, shadow).  state: see STATES."""
    b = base[y * lv.W + x]
    w = lambda dx, dy: is_wall(base, x + dx, y + dy)
    if 1 <= b <= 4:
        if all(w(dx, dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)) and b == 1:
            return ('void', 0, None, 0, 0)
        m = w(0, -1) + 2 * w(-1, 0) + 4 * w(1, 0) + 8 * w(0, 1)
        return ('wall', m, 'wall_cable' if b > 1 else None, max(b - 2, 0), 0)
    inside = 0 <= x < lv.W
    shadow = (1 if y > 0 and w(0, -1) else 0) + (2 if x > 0 and w(-1, 0) else 0)
    if not shadow and x > 0 and y > 0 and w(-1, -1):
        shadow = 4
    sheet = {5: 'hole', 6: 'hole', 7: 'plate_a', 8: 'plate_b', 9: 'gate_a', 10: 'gate_b', 11: 'exit', 12: 'exit_right', 13: 'exit_left'}.get(b)
    if sheet:
        return ('hole_off', 0, None, 0, shadow) if sheet == 'hole' and state == 4 else (sheet, state, None, 0, shadow)
    r = (x * 7 + y * 13 + x * y * 5) % 16
    f = 0 if shadow or b else 1 if r < 3 else 2 if r < 6 else 3 if r < 7 else 0     # variety only on plain floor, memory
    return ('floor', f, None if b < 14 else 'cable', max(b - 14, 0), shadow)


STATES = {'hole': 5, 'plate_a': 2, 'plate_b': 2, 'gate_a': 2, 'gate_b': 2, 'exit': 4, 'exit_right': 4, 'exit_left': 4}


def picture(key, sheets):
    sheet, frame, over, of, shadow = key
    if sheet == 'void':
        return Image.new('RGBA', (W, H), FLOOR)
    im = sheets[sheet][frame].copy()
    if shadow:                                   # black where the wall is, a checkerboard further out
        px = im.load()
        green = COLOURS['green'] + (255,)
        for y in range(H):
            for x in range(W):
                top = 2 if y < 3 else 1 if y < 5 else 0
                side = 2 if x < 1 else 1 if x < 2 else 0
                d = {1: top, 2: side, 3: max(top, side), 4: min(top, side)}[shadow]
                if px[x, y] == FLOOR and (d == 2 or d == 1 and (x + y) & 1):
                    block = [px[x // 4 * 4 + i, y // 8 * 8 + j] for i in range(4) for j in range(8)]
                    if green not in block:
                        px[x, y] = BLACK
    if over:
        im.alpha_composite(sheets[over][of])
    return im


def compose(path, which=(1, 4, 13, 17), scale=2):
    """whole levels in the proportions of the screen, below them all sheets"""
    sheets = tile_sheets()
    maps = lv.levels()
    big = Image.new('RGB', (len(which) // 2 * (lv.W * W * 2 + 16), len(which) // 2 * (lv.H * H + 16) + (H * 2 + 6) * ((len(sheets) + 1) // 2)), (60, 60, 60))
    for n, i in enumerate(which):
        base, obj = maps[i]
        im = Image.new('RGBA', (lv.W * W, lv.H * H))
        for y in range(lv.H):
            for x in range(lv.W):
                k = y * lv.W + x
                b, o = base[k], obj[k] & 7
                g = picture(ground(base, x, y, 4 if b in (5, 6) and o else 0), sheets)
                if o:
                    g.alpha_composite(sheets[('', 'hero_down', 'crate', 'key', 'enemy', 'door')[o]][0])
                im.paste(g, (x * W, y * H))
        im = im.resize((lv.W * W * 2, lv.H * H), 0).convert('RGB')
        big.paste(im, (8 + n % 2 * (im.width + 16), 8 + n // 2 * (im.height + 16)))
    y = len(which) // 2 * (lv.H * H + 16)
    for n, (name, frames) in enumerate(sheets.items()):
        for f, fr in enumerate(frames):
            big.paste(fr.resize((W * 4, H * 2), 0), (8 + n % 2 * (big.width // 2 if len(frames) < 9 else 0) + f * (W * 4 + 2), y + n // 2 * (H * 2 + 6)), fr.resize((W * 4, H * 2), 0))
    big = big.resize((big.width * scale, big.height * scale), 0) if scale > 1 else big
    big.save(path)
