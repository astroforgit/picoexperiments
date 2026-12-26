#!/usr/bin/env python3
"""Put the delivered sprites of art-exchange/sprites/ into data/game.json.

  hero.png      64x8    4 walk frames, 4 frames of the end
  mage.png      32x8    4 frames of the wizard
  monsters.png  128x80  four monsters per row (order: reference/monsters-labelled.png)

    python3 tools/import_sprites.py        then tools/make_data.py, build.sh, tools/make_editor_assets.py

The sprites that stood there before go into data/locales/pl.json (previous.sprites2), so that
games saved in the browser get the new ones unless somebody has redrawn them.
"""
import json
from PIL import Image
import lichdata as LD

ART = LD.HERE / 'art-exchange/sprites'
PAL = list(Image.open(LD.HERE / 'art-exchange/reference/palette16.png').convert('RGB').getdata())


def main():
    path, locale = LD.HERE / 'data/game.json', LD.HERE / 'data/locales/pl.json'
    raw, lraw = path.read_text(), locale.read_text()
    game, pack = json.loads(raw), json.loads(lraw)
    mobs = [m for m in game['monsters'][1:] if not m['prop'] and m.get('role') not in ('npc', 'fetch') and m['anim'] != 248]
    jobs = [('hero.png', (64, 8), [240, 241, 242, 243, 232, 233, 234, 235]), ('mage.png', (32, 8), [248, 249, 250, 251]),
            ('monsters.png', (128, 80), [m['anim'] + k for m in mobs for k in range(4)])]
    before, changed = pack['previous'].setdefault('sprites2', {}), 0
    for name, size, tiles in jobs:
        im = Image.open(ART / name).convert('RGBA')
        if im.size != size:
            raise SystemExit(f'{name}: {size[0]}x{size[1]} pixels expected')
        for i, n in enumerate(tiles):
            x0, y0 = i % (size[0] // 8) * 8, i // (size[0] // 8) * 8
            px = [[im.getpixel((x0 + x, y0 + y)) for x in range(8)] for y in range(8)]
            new = [''.join('%x' % PAL.index(p[:3]) if p[3] else '0' for p in row) for row in px]
            sheet, k = (game['sheet2'], n - 256) if n > 255 else (game['sheet'], n)
            x, y = k % 16 * 8, k // 16 * 8
            old = [sheet[y + r][x:x + 8] for r in range(8)]
            if old == new:
                continue
            before.setdefault(str(n), old)
            changed += 1
            for r in range(8):
                sheet[y + r] = sheet[y + r][:x] + new[r] + sheet[y + r][x + 8:]
    for f, text, data in ((path, raw, game), (locale, lraw, pack)):
        f.write_text(json.dumps(data, ensure_ascii='\\u' in text, indent=2) + ('\n' if text.endswith('\n') else ''))
    print(changed, 'sprites replaced')


if __name__ == '__main__':
    main()
