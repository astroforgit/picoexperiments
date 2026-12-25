"""The original browser map, composed exactly as the web game draws it.

Walls are black with a one-pixel white outline (src/worldFilter.ts). Spikes,
cannons, help arrows and wall decorations never move, so they are part of the
background; the result is one 160-pixel-wide, 1-bit picture cut into 8x8 cells.

Y positions are "biased" by 128 so the camera never goes negative: biased
row 0 is 128 pixels above the world and map row 0 starts at biased Y 112.
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parents[1]
ART = HERE.parent / 'bin' / 'assets'
MAP = ART / 'backups' / 'world-2026-09-16-original.json'
BIAS = 128
HEIGHT = BIAS + 240 * 16 - 16
WALLS = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 19, 20, 21, 22, 23}
FLAG, BAT, MOVER, CANNON, BOSS, SPIKES, THWOMP = 11, 12, 13, 14, 15, 16, 17
LAVA = [(2.5, 124.25, 5, 2.5), (2.5, 134.25, 5, 2.5), (8.25, 144.25, 2, 6), (-0.25, 148.25, 2, 6)]
WATER = (0, 61.5, 10, 39)
ARROWS = [(111, 1078), (113, 2343), (45, 2408)]
BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]])


def art(name):
    return np.array(Image.open(ART / f'{name}.png').convert('RGBA'))


def white(a):
    return (a[..., 3] > 127) & (a[..., 0] > 127) & (a[..., 1] > 127)


def red(a):
    return (a[..., 3] > 127) & (a[..., 0] > 127) & (a[..., 1] < 128)


def load(path=MAP):
    tiles = json.loads(Path(path).read_text())['layers'][0]['tiles']
    grid = [[(-1, 0)] * 12 for _ in range(240)]
    for t in tiles:
        grid[t['y']][t['x']] = (t['tile'], t.get('rot', 0) % 4)
    return grid


def seal(grid):
    """Close the shaft above the first room: nothing is up there, and an
    upward grapple would leave the world."""
    for r in range(11, 15):
        for c in (7, 8):
            grid[r][c] = grid[r][6]
    return grid


def objects(grid, kind):
    """(centre x, biased centre y, rotation, column, row), top to bottom."""
    return [(c * 16 - 8, r * 16 - 8 + BIAS, grid[r][c][1], c, r)
            for r in range(240) for c in range(12) if grid[r][c][0] == kind]


def turn(a, rot):
    return np.rot90(a, -rot)


def compose(grid, closed_door=False):
    """Boolean picture of the static world, 160 wide, biased Y."""
    W, H = 192, 240 * 16
    solid = np.zeros((H, W), bool)
    ink = np.zeros((H, W), bool)
    sheet = art('world')
    for r in range(240):
        for c in range(12):
            t, rot = grid[r][c]
            if t in WALLS:
                solid[r*16:r*16+16, c*16:c*16+16] = True
                cell = sheet[t // 8 * 16:t // 8 * 16 + 16, t % 8 * 16:t % 8 * 16 + 16]
                # The digital tiles are green and white numerals: both are ink.
                ink[r*16:r*16+16, c*16:c*16+16] = turn((cell[..., 3] > 127) & (cell[..., :3].max(2) > 127), rot)
    if closed_door:                      # storyboard.ts: x 96, y 3552, 48x32
        solid[3568:3600, 112:160] = True
    p = np.pad(solid, 1, mode='edge')
    inside = np.ones_like(solid)
    for dy in range(3):
        for dx in range(3):
            inside &= p[dy:dy + H, dx:dx + W]
    ink |= solid & ~inside
    # depthFilter.ts: walls are black above y 180 and fade in over 64 pixels.
    for y in range(H):
        level = (y - 16 - 180) / 64
        if level < 1:
            ink[y] &= np.array([level * 16 > BAYER[y % 4][x % 4] for x in range(W)])
    for kind, name in ((SPIKES, 'spikes'), (CANNON, 'cannon')):
        picture = white(art(name))
        for r in range(240):
            for c in range(12):
                if grid[r][c][0] == kind:
                    ink[r*16:r*16+16, c*16:c*16+16] |= turn(picture, grid[r][c][1])
    arrow = white(art('grappledownhelp'))
    for x, y in ARROWS:
        ink[y + 16 - 14:y + 16 + 14, x + 16 - 3:x + 16 + 3] |= arrow & ~solid[y+2:y+30, x+13:x+19]
    out = np.zeros((HEIGHT, 160), bool)
    out[BIAS - 16:] = ink[:HEIGHT - BIAS + 16, 16:176]
    return out


class Glyphs:
    def __init__(self):
        self.index = {bytes(8): 0}

    def add(self, cell):
        return self.index.setdefault(np.packbits(cell, axis=1).tobytes(), len(self.index))

    def block(self, picture):
        """Four cell numbers of a 16x16 picture: top pair, bottom pair."""
        return [self.add(picture[y:y+8, x:x+8]) for y in (0, 8) for x in (0, 8)]

    def names(self, picture):
        return np.array([[self.add(picture[y:y+8, x:x+8]) for x in range(0, 160, 8)]
                         for y in range(0, picture.shape[0], 8)])


if __name__ == '__main__':
    g = load()
    glyphs = Glyphs()
    names = glyphs.names(compose(g))
    base = len(glyphs.index)
    other = glyphs.names(compose(g, True))
    print('cells', names.shape, 'unique', base, 'with door', len(glyphs.index),
          'door patches', int((names != other).sum()))
    for kind in (FLAG, BAT, MOVER, CANNON, BOSS, THWOMP):
        print(kind, objects(g, kind))
