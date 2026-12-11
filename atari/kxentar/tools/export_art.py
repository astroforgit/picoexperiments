"""Export every picture of the game for redrawing (see ART_BRIEF.md).

    python3 tools/export_art.py [out_dir]      (default: art/)

Writes, for each picture (one GPH image of a KX*.VOL file; KR*.VOL are not
exported):
    original/<name>.png   the PC picture, 640x400 geometry, 16-colour indexed
    atari/<name>.png      what the Atari shows today: rows with an even screen
                          y kept, so the height is halved (640x200 screen)
    vbxe/                 empty: the redrawn pictures go here, same names and
                          sizes as atari/
and manifest.json (number, file, entry, rectangle, palette, group, notes).
<name> = <number>_<file>_<entry>, number = the game's picture number (host
51/52), or 'x' + entry for KXPICA, which has none.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gph  # noqa: E402
import media  # noqa: E402
import vol  # noqa: E402
from kxvm import exe_image  # noqa: E402

# (file, first picture number or None, group, note)
FILES = [
    ('KXPIC1', 208, 'A', 'story / event picture (not on the cartridge yet: black screen)'),
    ('KXPIC2', 228, 'A', 'story / event picture (not on the cartridge yet: black screen)'),
    ('KXPIC3', 245, 'A', 'story / event picture (not on the cartridge yet: black screen)'),
    ('KXPIC4', 274, 'A', 'story / event picture (not on the cartridge yet: black screen)'),
    ('KXOPEN', 304, 'A', 'opening sequence picture'),
    ('KXEND', 326, 'A', 'ending sequence picture'),
    ('KXOPENF', 393, 'A', 'opening sequence (foreground parts)'),
    ('KXPICA', None, 'B', 'second set of 96 pictures; the story scripts do not load it'),
    ('KXFACE', 334, 'C', 'dialogue face portrait (already on the cartridge)'),
    ('KXETC', 371, 'C', 'frames, titles, boxes (already on the cartridge)'),
    ('KXENM', 163, 'C', 'enemy picture (already on the cartridge)'),
    ('KXCHP', 16, 'C', 'map tiles / character sprites (already on the cartridge)'),
    ('KXCEL', 0, 'C', 'battle / map cell sheet (already on the cartridge)'),
]


def rgb(pal):
    return [v for w in pal for v in media.grb_rgb(w)]


def save(path, pix, pal):
    im = Image.fromarray(pix, 'P')
    im.putpalette(pal + [0] * (768 - len(pal)))
    im.save(path, optimize=True)


def main():
    out = Path(sys.argv[1] if len(sys.argv) > 1 else 'art')
    for d in ('original', 'atari', 'vbxe'):
        (out / d).mkdir(parents=True, exist_ok=True)
    default = list(media.default_palette(exe_image()))
    manifest = []
    for name, first, group, note in FILES:
        for e, d in enumerate(vol.entries(name)):
            if not d or d[:4] != b'GPH\x1d':
                continue
            g = gph.parse(d, 0)
            pix = np.array(g['pix'], dtype=np.uint8)
            y0 = g['y']
            keep = [r for r in range(pix.shape[0]) if (y0 + r) % 2 == 0]
            half = pix[keep]
            pal = rgb(g['pal']) if g['pal'] else default
            num = ('%03d' % (first + e)) if first is not None else 'x%02d' % e
            stem = '%s_%s_%02d' % (num, name, e)
            save(out / 'original' / (stem + '.png'), pix, pal)
            save(out / 'atari' / (stem + '.png'), half, pal)
            used = sorted(set(int(v) for v in np.unique(pix)))
            manifest.append(dict(
                name=stem, file=name + '.VOL', entry=e,
                number=first + e if first is not None else None,
                group=group, note=note,
                pc=dict(x=g['x'], y=y0, w=g['w'], h=g['h']),
                atari=dict(x=g['x'], line=(y0 + 1) // 2, w=g['w'], h=half.shape[0]),
                own_palette=bool(g['pal']),
                palette=['#%02x%02x%02x' % tuple(pal[3 * i:3 * i + 3]) for i in range(16)],
                indices_used=used))
    (out / 'manifest.json').write_text(json.dumps(manifest, indent=1))
    groups = {}
    for m in manifest:
        groups[m['group']] = groups.get(m['group'], 0) + 1
    print(len(manifest), 'pictures ->', out, groups)


if __name__ == '__main__':
    main()
