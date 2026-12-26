#!/usr/bin/env python3
"""The entry pictures of the eight floors, from art-exchange/entries/<floor>-<name>.png, and the two endings.

    python3 tools/make_entries.py [--shots FILE.png]

Writes data/entries.bin: twelve banks with the small pictures (32x32: monster p = its id, thing p = 64 + id,
from art-exchange/monsters and art-exchange/items), three banks with their colours (256 bytes each, entries
208..239), 10 pictures of 128x128 in palette entries 64..159 (floors 1 to 8, death, victory), and a bank with
11 palettes of 512 bytes: the title's and one per picture.  Only the cartridge has room for them (cartridge/make_cart.py);
editor/entry-pictures.js holds them for the browser.  The floor's name is lettered in the game's font.
"""
import base64
import io
import sys
from PIL import Image
import lichdata as LD

COLOURS = 96
NAMES = ['^rdzokrata', '^grzybno', '^topielnia', '^kościary', '^żużlowisko', '^korzeniec', '^mgliszcze', '^czarnodwór']
# (file, left edge of the 400x400 cut-out, words)
ENDINGS = [('defeat', 105, '^rozwiał się'), ('escape', 225, '^wymsknął się')]
GROUND = (26, 20, 38)            # behind the things
INK, SHADOW = (255, 241, 232), (24, 14, 30)
FONT = {key: (px, k) for key, px, k in LD.parse_font(LD.lua_source())}


def keys(text):
    out = []
    for i, ch in enumerate(text):
        if ch != '^':
            out.append('^' + ch if i and text[i - 1] == '^' else ch + ' ')
    return out


def letter(im, text, y, scale):
    glyphs = [FONT[k] for k in keys(text)]
    x0 = (128 - sum(k for _, k in glyphs) * scale) // 2
    for dx, dy, colour in ((scale, scale, SHADOW), (0, scale, SHADOW), (scale, 0, SHADOW), (0, 0, INK)):
        x = x0
        for px, k in glyphs:
            for n, on in enumerate(px):
                if on:
                    im.paste(colour, (x + n % 3 * scale + dx, y + n // 3 * scale + dy,
                                      x + n % 3 * scale + dx + scale, y + n // 3 * scale + dy + scale))
            x += k * scale


def palette(colours):
    colours = list(colours) + [(0, 0, 0)] * (96 - len(colours))
    return bytes(p[c] for c in range(3) for p in colours) + bytes(512 - 288)


def main():
    pictures, palettes, js, shots = b'', b'', [], []
    title = Image.open(LD.HERE / 'data/title.png').convert('RGB')
    palettes += palette(sorted(set(title.getdata())))            # the order of tools/make_data.py
    art = LD.HERE / 'art-exchange'
    todo = [(Image.open(next((art / 'entries').glob(f'{floor}-*.png'))), name) for floor, name in enumerate(NAMES, 1)]
    todo += [(Image.open(art / f'endings/{f}.png').crop((x, 0, x + 400, 400)), words) for f, x, words in ENDINGS]
    for im, name in todo:
        im = im.convert('RGB').resize((128, 128), Image.LANCZOS)
        if name[1:] in [w[1:] for _, _, w in ENDINGS]:            # a dark strip for the words
            strip = Image.new('L', im.size)
            strip.putdata([min(200, max(0, (n // 128 - 96) * 20)) for n in range(128 * 128)])
            im.paste((8, 6, 14), (0, 0), strip)
        im = im.quantize(COLOURS - 2, Image.MEDIANCUT, kmeans=4, dither=Image.NONE).convert('RGB')
        letter(im, name, 108, 2)
        colours = sorted(set(im.getdata()))
        assert len(colours) <= COLOURS
        where = {p: 64 + i for i, p in enumerate(colours)}
        pictures += bytes(where[p] for p in im.getdata())
        palettes += palette(colours)
        png = io.BytesIO()
        im.quantize(COLOURS, Image.MEDIANCUT, dither=Image.NONE).save(png, 'PNG')
        js.append('"data:image/png;base64,' + base64.b64encode(png.getvalue()).decode() + '"')
        shots.append(im)
    # ---- small pictures: monster p = its id, thing p = 64 + id; 32x32 on a dark ground, entries 208..239
    game = LD.load_game(None)
    cells = {}
    sheet = Image.open(art / 'monsters/monsters.png').convert('RGBA')
    wild = [i for i, m in enumerate(game['monsters'], 1) if not m['prop'] and i > 1]
    for n, i in enumerate(wild[:41]):
        cells[i] = sheet.crop((n % 8 * 32, n // 8 * 32, n % 8 * 32 + 32, n // 8 * 32 + 32)), 0
    sheet = Image.open(art / 'items/items.png').convert('RGBA')
    for n in range(30):
        cells[65 + n] = sheet.crop((n % 8 * 24, n // 8 * 24, n % 8 * 24 + 24, n // 8 * 24 + 24)), 4
    small, tints = bytearray(12 * 8192), bytearray(3 * 8192)
    things, beasts = Image.new('RGB', (32 * 30, 32), GROUND), Image.new('RGB', (32 * 64, 32), GROUND)
    for p, (cell, at) in cells.items():
        im = Image.new('RGB', (32, 32), GROUND)
        im.paste(cell.convert('RGB'), (at, at), cell.getchannel('A'))
        colours = sorted(set(im.getdata()))
        assert len(colours) <= 32, p
        where = {c: 208 + i for i, c in enumerate(colours)}
        small[p * 1024:p * 1024 + 1024] = bytes(where[c] for c in im.getdata())
        tint = bytes(v for c in colours for v in c)
        tints[p * 256:p * 256 + len(tint)] = tint
        (things if p > 64 else beasts).paste(im, ((p - 65 if p > 64 else p) * 32, 0))
    palettes += bytes(8192 - len(palettes))
    png, png2 = io.BytesIO(), io.BytesIO()
    things.save(png, 'PNG')
    beasts.save(png2, 'PNG')
    data = bytes(small + tints) + pictures + palettes
    (LD.HERE / 'data/entries.bin').write_bytes(data)
    (LD.HERE / 'editor/entry-pictures.js').write_text(
        '// generated by tools/make_entries.py - do not edit\nconst ENTRY_PICTURES = [' + ',\n'.join(js) + '];\n'
        + 'const ITEM_PICTURES = "data:image/png;base64,' + base64.b64encode(png.getvalue()).decode() + '";\n'
        + 'const MONSTER_PICTURES = "data:image/png;base64,' + base64.b64encode(png2.getvalue()).decode() + '";\n')
    if '--shots' in sys.argv:
        sheet = Image.new('RGB', (640, 256))
        for i, im in enumerate(shots):
            sheet.paste(im, (i % 5 * 128, i // 5 * 128))
        sheet.resize((1280, 512), Image.NEAREST).save(sys.argv[sys.argv.index('--shots') + 1])
    print(f'data/entries.bin: {len(data)} bytes, entry-pictures.js: {sum(map(len, js)) // 1024} KB')


if __name__ == '__main__':
    main()
