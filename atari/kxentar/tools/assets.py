"""Assets for the cartridge, made from the original .VOL files.

build() returns [(name, kind, data)]: kind 'cart' = bytes stored in
cartridge banks (the program gets a chunk list), 'ram' = a small byte
table assembled into the program.
"""
import numpy as np

import gph
import hr
import vol


def picture(name, idx):
    g = gph.parse(vol.entries(name)[idx])
    return g, np.array(g['pix'], dtype=np.uint8)


def test_screen():
    """Milestone 1: original graphics on one 640x480 canvas, halved."""
    canvas = np.zeros((480, 640), dtype=np.uint8)
    face, fp = picture('KXFACE', 0)
    pal = face['pal']

    def put(img, x, y):
        h, w = img.shape
        canvas[y:y + h, x:x + w] = img

    put(fp, 16, 16)
    for i, idx in enumerate((1, 2, 3)):
        _, p = picture('KXFACE', idx)
        put(p, 16 + (i + 1) * 112, 16)
    _, chp = picture('KXCHP', 38)
    put(chp, 16, 140)
    _, chp = picture('KXCHP', 0)
    put(chp, 16, 220)
    _, enm = picture('KXENM', 0)
    put(enm, 440, 16)
    _, enm = picture('KXENM', 1)
    put(enm, 440, 150)
    # a line of text with the game's own 8x16 font
    font = hr.font8x16(vol.GAME / 'KXASC.VOL')
    msg = 'KNIGHTS OF XENTAR - VBXE / MegaCart 4MB test: original graphics'
    for i, ch in enumerate(msg):
        glyph = font[ord(ch)]
        for r in range(16):
            for c in range(8):
                if glyph[r] & (0x80 >> c):
                    canvas[300 + r, 16 + i * 8 + c] = 7
    half = hr.half_rows(canvas)
    rgb = [v for w in pal for v in hr.grb12_to_rgb(w)]
    return hr.pack(half), rgb


def build():
    import media
    from kxvm import exe_image
    patlas, pw = media.prop_font()
    return [
        ('A_FONT', 'cart', media.font_atlas()),
        ('A_PFONT', 'cart', patlas),
        ('pal_def', 'ram', media.default_palette(exe_image())),
        ('pwidth', 'ram', pw),
    ]
