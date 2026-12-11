"""Conversion of original 640x480 16-colour graphics to VBXE HR (640x240).

HR mode: one byte = two pixels, the high nibble is the left pixel.  The
original screen has 480 lines; the Atari shows 240, so every picture is
halved vertically.
"""
import numpy as np


def grb12_to_rgb(w):
    """Original palette word (4-bit G, R, B) -> 8-bit R, G, B."""
    g = (w >> 8) & 15
    r = (w >> 4) & 15
    b = w & 15
    return (r * 17, g * 17, b * 17)


def half_rows(pix, mode='even'):
    """pix: 2-D array of colour indices (h, w).  Returns (ceil(h/2), w)."""
    a = np.asarray(pix, dtype=np.uint8)
    if a.shape[0] & 1:
        a = np.vstack([a, a[-1:]])
    if mode == 'even':
        return a[0::2].copy()
    if mode == 'or':                 # text: keep every set pixel
        return a[0::2] | a[1::2]
    raise ValueError(mode)


def pack(pix):
    """(h, w) indices, w even -> bytes, rows of w/2 bytes."""
    a = np.asarray(pix, dtype=np.uint8)
    assert a.shape[1] % 2 == 0
    return ((a[:, 0::2] << 4) | (a[:, 1::2] & 15)).astype(np.uint8).tobytes()


def font8x16(path):
    """KXASC.VOL: 256 characters, 16 bytes each, MSB = left pixel."""
    d = open(path, 'rb').read()
    return [d[c * 16:c * 16 + 16] for c in range(256)]
