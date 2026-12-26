"""The lair tile sets drawn for single floors (art-exchange/lairs/<floor>-<name>/tiles.png).

Used by make_data.py and make_editor_assets.py.  Colour 0 is black, colours 1..15 are the
lair's own; the dark ("explored, out of sight") version is only a second palette.
"""
from PIL import Image
import lichdata as LD

ROWS = [range(48, 56), range(56, 64), [1, 2, 3, 32, 33, 34, 35, 36], range(37, 44), [16, 17]]
TILES = [n for row in ROWS for n in row]                    # the order in the game data
BYTES = len(TILES) * 32


def dark(p):
    """Dim the colour and lean it towards night blue."""
    return tuple(int(c * .42) + b for c, b in zip(p, (4, 6, 15))) if any(p) else p


def standard(game, pico, lit, dpal):
    """The grey bricks of the sprite sheet as a lair."""
    rows = game['sheet']
    tiles = {n: [int(rows[(n >> 4) * 8 + y][n % 16 * 8 + x], 16) for y in range(8) for x in range(8)] for n in TILES}
    return {'name': 'standard', 'tiles': tiles, 'lit': [pico[c] for c in lit], 'dark': [pico[c] for c in dpal]}


def drawn():
    """{floor: lair} for every delivered set."""
    out = {}
    for path in sorted((LD.HERE / 'art-exchange/lairs').glob('[1-9]*-*/tiles.png')):
        im = Image.open(path).convert('RGB')
        if im.size != (64, 40):
            raise SystemExit(f'{path}: 64x40 pixels expected')
        colours = sorted(set(im.getdata()) - {(0, 0, 0)}, key=sum)
        if len(colours) > 15:
            raise SystemExit(f'{path}: {len(colours)} colours besides black, at most 15')
        colours = [(0, 0, 0)] + colours
        tiles = {n: [colours.index(im.getpixel((c * 8 + x, r * 8 + y))) for y in range(8) for x in range(8)]
                 for r, row in enumerate(ROWS) for c, n in enumerate(row)}
        colours += [(0, 0, 0)] * (16 - len(colours))
        floor = int(path.parent.name.split('-')[0])
        out[floor] = {'name': path.parent.name, 'tiles': tiles, 'lit': colours, 'dark': [dark(p) for p in colours]}
    return out


def packed(lair):
    out = bytearray()
    for n in TILES:
        t = lair['tiles'][n]
        out += bytes(t[i] | t[i + 1] << 4 for i in range(0, 64, 2))
    return bytes(out)
