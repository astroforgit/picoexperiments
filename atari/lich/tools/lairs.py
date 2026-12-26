"""The tile sets of the lairs (art-exchange/lairs/<floor>-<name>/), one per floor.

  tiles.png  64x40  walls, floors and stairs
  decor.png  16x12  two wall decorations of 8x12, transparent background
  props.png  32x16  four tall props of 8x16, transparent background

Used by make_data.py and make_editor_assets.py.  Colour 0 is black (walls and floors) or
transparent (decorations and props), colours 1..15 are the lair's own; the dark
("explored, out of sight") version is only a second palette.
"""
import json
from PIL import Image
import lichdata as LD

ROWS = [range(48, 56), range(56, 64), [1, 2, 3, 32, 33, 34, 35, 36], range(37, 44), [16, 17]]
TILES = [n for row in ROWS for n in row]                    # the order in the game data
BYTES = len(TILES) * 32
DECOR = [380, 381, 382, 383]                                # torch top, bottom, banner top, bottom
TOPS, BASES = [376, 378, 20, 19], [68, 70, 69, 71]          # the upper and lower halves of the props
EXTRAS = DECOR + TOPS + BASES
EXTRA_BYTES = len(EXTRAS) * 32
SAME = {376: 377, 378: 379, 68: 84, 70: 86, 69: 85, 71: 87}  # the worn props look like the whole ones


def dark(p):
    """Dim the colour and lean it towards night blue."""
    return tuple(int(c * .42) + b for c, b in zip(p, (4, 6, 15))) if any(p) else p


def standard(game, pico, lit, dpal):
    """The grey bricks of the sprite sheet as a lair."""
    rows = list(game['sheet']) + list(game['sheet2'])
    tiles = {n: [int(rows[(n >> 4) * 8 + y][n % 16 * 8 + x], 16) for y in range(8) for x in range(8)]
             for n in TILES + EXTRAS}
    art = json.loads((LD.HERE / 'data/wall-decorations.json').read_text())
    for n, kind in ((380, 'torch'), (382, 'banner')):
        cells = [int(c, 16) for row in art[kind] + ['0' * 8] * 4 for c in row]
        tiles[n], tiles[n + 1] = cells[:64], cells[64:]
    return {'name': 'standard', 'tiles': tiles, 'lit': [pico[c] for c in lit], 'dark': [pico[c] for c in dpal]}


def drawn():
    """{floor: lair} for every delivered set."""
    out = {}
    for path in sorted((LD.HERE / 'art-exchange/lairs').glob('[1-9]*-*/tiles.png')):
        im = Image.open(path).convert('RGB')
        extra = {}
        for name, size in (('decor', (16, 12)), ('props', (32, 16))):
            extra[name] = Image.open(path.with_name(name + '.png')).convert('RGBA')
            if extra[name].size != size:
                raise SystemExit(f'{path.parent.name}/{name}.png: {size[0]}x{size[1]} pixels expected')
            if any(a not in (0, 255) for *_, a in extra[name].getdata()):
                raise SystemExit(f'{path.parent.name}/{name}.png: half transparent pixels')
        if im.size != (64, 40):
            raise SystemExit(f'{path}: 64x40 pixels expected')
        used = set(im.getdata()) | {p[:3] for e in extra.values() for p in e.getdata() if p[3]}
        colours = sorted(used - {(0, 0, 0)}, key=sum)
        if len(colours) > 15:
            raise SystemExit(f'{path.parent.name}: {len(colours)} colours besides black, at most 15')
        colours = [(0, 0, 0)] + colours

        def solid(p):       # black inside a cut-out would be a hole: take the darkest colour
            return 0 if not p[3] else colours.index(p[:3]) or 1

        def cut(name, x0, y0):
            e = extra[name]
            return [solid(e.getpixel((x0 + x, y0 + y))) if y0 + y < e.height else 0 for y in range(8) for x in range(8)]
        tiles = {n: [colours.index(im.getpixel((c * 8 + x, r * 8 + y))) for y in range(8) for x in range(8)]
                 for r, row in enumerate(ROWS) for c, n in enumerate(row)}
        for i, n in enumerate(DECOR):
            tiles[n] = cut('decor', i // 2 * 8, i % 2 * 8)
        for i in range(4):
            tiles[TOPS[i]], tiles[BASES[i]] = cut('props', i * 8, 0), cut('props', i * 8, 8)
        colours += [(0, 0, 0)] * (16 - len(colours))
        floor = int(path.parent.name.split('-')[0])
        out[floor] = {'name': path.parent.name, 'tiles': tiles, 'lit': colours, 'dark': [dark(p) for p in colours]}
    return out


def packed(lair, tiles):
    out = bytearray()
    for n in tiles:
        t = lair['tiles'][n]
        out += bytes(t[i] | t[i + 1] << 4 for i in range(0, 64, 2))
    return bytes(out)


def targets():
    """(tile, repeat) in the order of the data: a repeat shows the tile before it once more."""
    out = []
    for n in TILES + EXTRAS:
        out.append((n, False))
        if n in SAME:
            out.append((SAME[n], True))
    return out
