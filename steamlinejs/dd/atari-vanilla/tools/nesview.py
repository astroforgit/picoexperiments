"""The background of the NES, drawn from the tile tables the running game holds: what the Atari picture should show."""
from PIL import Image
import gfx


def background(a, table=0):
    """Nametable TABLE (0 or 1) in full colour, 256 x 240."""
    nt = a.bytes(a.lab['nt_a'] + table * 0x400, 0x400)
    pal, rgb, chars = a.bytes('palsh', 16), gfx.nes_palette_rgb(), gfx.CHR[a['bg_bank']]
    im = Image.new('RGB', (256, 240))
    px = im.load()
    for r in range(30):
        for c in range(32):
            p = nt[0x3C0 + r // 4 * 8 + c // 4] >> ((r & 2) * 2 + (c & 2)) & 3
            t = chars[nt[r * 32 + c]]
            for k, v in enumerate(t):
                n = pal[p * 4 + v if v else 0] & 63
                px[c * 8 + k % 8, r * 8 + k // 8] = tuple(rgb[n * 3:n * 3 + 3])
    return im
