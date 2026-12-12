#!/usr/bin/env python3
"""Build kxintro.xex: the game's opening as a separate XEX (src/intro.asm).

    python3 tools/intro.py          (tools/build.py runs it too)

The opening (script 138, f_04ad) shows 19 steps: picture
0x130 + S[0x56][k] - 1 (KXOPEN) and text picture 0x189 + k (KXOPENF), for
S[0xAB][k] * 100 ms.  Here the text comes from scenes.json (the text
pictures' words) and is drawn at build time in the game's font
(tools/pfont.py) where the original text picture was, in the picture's
brightest colour.  Every blob is a picture blob as on the cartridge
(header, palette, KZ rows; src/kz.asm decodes it).

XEX: the player ($2000), INI init; then per step a descriptor at DESC
($3F00: hold frames, text blob address, picture blob address), the blobs
at $4000-$6FFF / $8000-$BFFF, INI step; last INI finish.
"""
import json
import struct
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import hr                       # noqa: E402
import icp                      # noqa: E402
import media                    # noqa: E402
import pfont                    # noqa: E402
import vol                      # noqa: E402

GEN = ROOT / 'gen' / 'intro'
OUT = ROOT / 'kxintro.xex'
SCRIPT = 138
STEPS = 19
SPW = 6                         # space width (as src/dialog.asm)
LH = 11                         # text line height (lines)
DESC = 0x3F00
WIN = (0x7000, 0x8000)          # MEMAC window: no data there
BUF_END = 0xC000
HOLD_MIN_S = 3.0                # at least 3 s + 60 ms a character,
HOLD_CHAR_S = 0.06              # and 1.5 x the original's time
HOLD_MUL = 1.5


def opening():
    """[(picture, text picture, ms)] as script 138 plays them (English)."""
    s = dict(icp.load_all())[SCRIPT]
    d = bytes(s.data_init[0])
    return [(0x130 + d[0x56 + k] - 1, 0x189 + k, d[0xAB + k] * 100) for k in range(STEPS)]


def kz(rows, wb):
    media.kz_tool()
    return media._kz_one((rows, wb, 0))


def blob(half, x, line, pal=None):
    """Picture blob of HR pixels half (lines x pixels) at pixel x, line."""
    h, w = half.shape
    assert w % 2 == 0 and x % 2 == 0
    head = struct.pack('<HBHBBBHHHH', x // 2, line, w // 2, h, 1 if pal else 0, 1,
                       x, line * 2, w, h * 2)
    return head + (bytes(pal) if pal else b'') + kz(hr.pack(half), w // 2)


def recompress(b):
    """A cartridge picture blob with its rows KZ-compressed (always)."""
    hl = 16 + (48 if b[6] else 0)
    if b[7]:
        return b
    return b[:7] + b'\x01' + b[8:hl] + kz(b[hl:], struct.unpack_from('<H', b, 3)[0])


GLYPHS = None


def text_width(s):
    return sum(SPW if c == ' ' else GLYPHS.get(ord(c), GLYPHS[ord('?')])[1] for c in s)


def wrap(text, width):
    out = []
    for para in text.split('\n'):
        line = ''
        for w in para.split():
            t = (line + ' ' + w) if line else w
            if line and text_width(t) > width:
                out.append(line)
                line = w
            else:
                line = t
        out.append(line)
    return out


def draw(lines, colour, w, h):
    """lines centred in a w x h canvas (HR pixels x lines)."""
    c = np.zeros((h, w), np.uint8)
    y = (h - len(lines) * LH) // 2 + 1
    for line in lines:
        x = (w - text_width(line)) // 2
        for ch in line:
            if ch == ' ':
                x += SPW
                continue
            rows, gw = GLYPHS.get(ord(ch), GLYPHS[ord('?')])
            for r, v in enumerate(rows):
                for px in range(16):
                    if v & (0x8000 >> px) and 0 <= x + px < w and 0 <= y + r < h:
                        c[y + r, x + px] = colour
            x += gw
        y += LH
    return c


def text_blob(text, rect, colour):
    """The text where the original text picture was (PC rect), widened when
    the words need it."""
    x0, y0, w0, h0 = rect['x'], rect['y'], rect['w'], rect['h']
    lines = wrap(text, max(w0, 200) - 8)
    tw = max(text_width(s) for s in lines) + 8
    bw = (max(w0, tw) + 7) & ~7
    bx = min(max(0, x0 + w0 // 2 - bw // 2), 640 - bw) & ~7
    top = y0 // 2
    bh = max((h0 + 1) // 2, len(lines) * LH + 2)
    top = min(top, 200 - bh)
    return blob(draw(lines, colour, bw, bh), bx, top), (bx, top * 2, bw, bh * 2)


def brightest(pal):
    lum = [0.3 * pal[3 * i] + 0.59 * pal[3 * i + 1] + 0.11 * pal[3 * i + 2] for i in range(16)]
    return max(range(1, 16), key=lambda i: lum[i])


def end_blob():
    pal = [0] * 48
    pal[3:6] = [220, 220, 220]
    pal[6:9] = [150, 150, 150]
    lines = ['Knights of Xentar', '', 'Now start the game cartridge.']
    c = draw(lines, 1, 400, 5 * LH)
    c[c == 0] = 0
    return blob(c, 120, 100 - c.shape[0] // 2, pal)


def seg(start, data):
    return struct.pack('<HH', start, start + len(data) - 1) + data


def ini(addr):
    return seg(0x2E2, struct.pack('<H', addr))


def place(blobs):
    """Addresses for blobs in the step buffer (a header never runs into the
    window; the KZ stream jumps it)."""
    out, a = [], 0x4000
    for b in blobs:
        if a < WIN[0] and a + 64 > WIN[0]:
            a = WIN[1]
        out.append(a)
        end = a + len(b)
        if a < WIN[0] <= end:
            end += WIN[1] - WIN[0]
        a = end
    assert a <= BUF_END, 'intro step too big: $%04x' % a
    return out


def chunks(addr, data):
    """XEX segments for data at addr (split around the window)."""
    out = b''
    while data:
        if WIN[0] <= addr < WIN[1]:
            addr = WIN[1]
        n = len(data) if addr >= WIN[1] else min(len(data), WIN[0] - addr)
        out += seg(addr, data[:n])
        addr += n
        data = data[n:]
    return out


def build():
    global GLYPHS
    GLYPHS = pfont.glyphs()
    GEN.mkdir(parents=True, exist_ok=True)
    (GEN / 'end.kz').write_bytes(end_blob())
    src = ROOT / 'src' / 'intro.asm'
    obj = GEN / 'intro.obj'
    r = subprocess.run(['mads', str(src), f'-o:{obj}', f'-t:{GEN / "intro.lab"}',
                        f'-l:{GEN / "intro.lst"}'], capture_output=True, text=True)
    if r.returncode != 0 or 'ERROR' in r.stdout.upper():
        print(r.stdout, r.stderr)
        sys.exit('mads failed: intro.asm')
    lab = {}
    for line in (GEN / 'intro.lab').read_text().splitlines():
        p = line.split()
        if len(p) == 3:
            lab[p[2].lower()] = int(p[1], 16)
    code = obj.read_bytes()
    assert code[:2] == b'\xff\xff'
    xex = code + ini(lab['init'])

    ch = media.choices()
    art = media.art()
    pics = dict((first + i, d) for first, name in [(304, 'KXOPEN')]
                for i, d in enumerate(vol.entries(name)))
    total = 0
    for k, (pn, tn, ms) in enumerate(opening()):
        pb = recompress(art.get(pn) or media.picture_blob(pics[pn]))
        pal = list(pb[16:64]) if pb[6] else [255] * 48
        text = ch.get(tn, {}).get('text', '').strip()
        blobs = [pb]
        trect = None
        if text:
            tb, trect = text_blob(text, media.pic_rect(tn), brightest(pal))
            blobs = [tb, pb]
        addrs = place(blobs)
        chars = len(text)
        hold_s = max(ms / 1000 * HOLD_MUL, HOLD_MIN_S + HOLD_CHAR_S * chars)
        hold = int(hold_s * 50)
        ta, pa = (addrs[0], addrs[1]) if text else (0, addrs[0])
        xex += seg(DESC, struct.pack('<HHH', hold, ta, pa))
        for a, b in zip(addrs, blobs):
            xex += chunks(a, b)
        xex += ini(lab['step'])
        total += sum(len(b) for b in blobs)
        pr = media.pic_rect(pn)
        if trect and not (trect[1] >= pr['y'] + pr['h'] or trect[1] + trect[3] <= pr['y']
                          or trect[0] >= pr['x'] + pr['w'] or trect[0] + trect[2] <= pr['x']):
            print(f'  intro step {k}: the text overlaps picture {pn}')
    xex += ini(lab['finish'])
    OUT.write_bytes(xex)
    print(f'intro: {STEPS} steps, {total} bytes of pictures -> {OUT.name} ({len(xex)} bytes)')


if __name__ == '__main__':
    build()
