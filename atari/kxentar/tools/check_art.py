"""Check redrawn pictures against the rules in ART_BRIEF.md.

    python3 tools/check_art.py [art_dir]        (default: art/)

For every PNG in <art_dir>/vbxe/ it checks the size, the colour mode, the
palette and colour 8, and writes <art_dir>/preview/<name>.png: the picture
stretched to the Atari's shape (rows doubled), next to the original.
Exit status 1 if anything fails.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image


def hexpal(im):
    p = im.getpalette()[:48]
    p += [0] * (48 - len(p))
    return ['#%02x%02x%02x' % tuple(p[3 * i:3 * i + 3]) for i in range(16)]


def check(m, path, orig_path):
    errs = []
    im = Image.open(path)
    if im.mode != 'P':
        return ['not an indexed (palette) PNG: mode %s' % im.mode], None
    w, h = im.size
    if (w, h) != (m['atari']['w'], m['atari']['h']):
        errs.append('size %dx%d, must be %dx%d' % (w, h, m['atari']['w'], m['atari']['h']))
    pix = np.array(im)
    if pix.max() > 15:
        errs.append('uses palette index %d (only 0-15 allowed)' % pix.max())
    pal = hexpal(im)
    for i, c in enumerate(pal):
        if any(int(c[k:k + 2], 16) % 17 for k in (1, 3, 5)):
            errs.append('palette entry %d %s: each channel must be a multiple of 17 '
                        '(00 11 22 .. ff)' % (i, c))
    orig = np.array(Image.open(orig_path))
    if m['group'] in ('A', 'B'):
        if pal[0] != '#000000':
            errs.append('palette entry 0 must stay #000000')
        if pal[7] != '#ffffff':
            errs.append('palette entry 7 must stay #ffffff')
        n8 = int((pix == 8).sum()) if pix.shape == orig.shape else 0
        if n8 > int((orig == 8).sum()):
            errs.append('%d pixels use index 8 (reserved for the text colour)' % n8)
    else:
        if pal != m['palette']:
            errs.append('group C: the palette must stay exactly as it is')
        if pix.shape == orig.shape and not np.array_equal(pix == 8, orig == 8):
            errs.append('group C: the index-8 (transparent) pixels must stay exactly as they are')
    return errs, pix


def main():
    art = Path(sys.argv[1] if len(sys.argv) > 1 else 'art')
    man = {m['name']: m for m in json.loads((art / 'manifest.json').read_text())}
    (art / 'preview').mkdir(exist_ok=True)
    bad = 0
    files = sorted((art / 'vbxe').glob('*.png'))
    for f in files:
        m = man.get(f.stem)
        if not m:
            print('%s: unknown name (use the names from atari/)' % f.name)
            bad += 1
            continue
        errs, pix = check(m, f, art / 'atari' / f.name)
        for e in errs:
            print('%s: %s' % (f.name, e))
        bad += bool(errs)
        if pix is not None:
            new = Image.open(f).convert('RGB')
            old = Image.open(art / 'atari' / f.name).convert('RGB')
            w, h = new.size
            ow, oh = old.size
            out = Image.new('RGB', (ow + w + 8, 2 * max(h, oh)))
            out.paste(old.resize((ow, 2 * oh), Image.NEAREST), (0, 0))
            out.paste(new.resize((w, 2 * h), Image.NEAREST), (ow + 8, 0))
            out.save(art / 'preview' / f.name)
    print('%d checked, %d with problems' % (len(files), bad))
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
