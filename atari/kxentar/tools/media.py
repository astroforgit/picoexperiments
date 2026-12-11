"""Pictures, message banks and the font for the cartridge (tools/build.py).

Pictures (host 51/52 numbers, see HOSTS.md) are decoded here, halved
vertically (the original screen is 640x400, the Atari shows 640x200: rows
with an even screen y are kept) and stored as HR rows:
    x byte (word), y line, width in bytes (word), height, has palette, 0,
    [16 x R, G, B if it has one], rows
Message banks (KXTXE) are stored decoded:
    count (word), ids (count words), offsets from the bank start (count
    words), NUL-terminated strings ('[face:Name] text', 0x1F = new line)
Both are streams in the cartridge (tools/cart.py stream_add); the directory
bank has 4 bytes per picture at PIC_DIR and per bank at TXT_DIR:
    bank, address (word), 1 = present
"""
import struct

import numpy as np

import gph
import hr
import vol

PIC_DIR = 0x0C00            # offsets in the directory bank
TXT_DIR = 0x1300
SEQ_DIR = 0x1600            # KXSEQ scenes (192 x 4)
MAP_DIR = 0x1900            # KXMAP maps (128 x 4)
SEQ_LEN = 0x1B00            # entry lengths (words) of KXSEQ, KXMAP, KXDAT
MAP_LEN = 0x1C80
DAT_DIR = 0x1D80            # KXDAT (4 x 4)
DAT_LEN = 0x1D90
NDAT = 4
DIR_END = 0x1DA0
NSEQ = 192
NMAP = 128
NPICS = 427
NTXT = 192

# picture number ranges -> (VOL, first number); story pictures are left out
PIC_FILES = [(0, 'KXCEL'), (16, 'KXCHP'), (163, 'KXENM'), (334, 'KXFACE'),
             (371, 'KXETC')]
PIC_KEEP = {'KXFACE', 'KXETC', 'KXCEL', 'KXCHP', 'KXENM'}


def grb_rgb(w):
    return [((w >> 4) & 15) * 17, ((w >> 8) & 15) * 17, (w & 15) * 17]


def picture_blob(d):
    g = gph.parse(d, 0)
    pix = np.array(g['pix'], dtype=np.uint8)
    y0 = g['y']
    keep = [r for r in range(pix.shape[0]) if (y0 + r) % 2 == 0]
    half = pix[keep]
    wb = g['w'] // 2
    head = struct.pack('<HBHBBBHHHH', g['x'] // 2, (y0 + 1) // 2, wb, half.shape[0],
                       1 if g['pal'] else 0, 0, g['x'], y0, g['w'], pix.shape[0])
    pal = b''
    if g['pal']:
        pal = bytes(v for w in g['pal'] for v in grb_rgb(w))
    return head + pal + hr.pack(half)


def art_blob(m, path):
    """A redrawn picture (art/vbxe, see ART_BRIEF.md): an indexed PNG of the
    Atari size, placed as the original (manifest record m)."""
    from PIL import Image
    im = Image.open(path)
    assert im.mode == 'P', path
    half = np.array(im, dtype=np.uint8) & 15
    pc, at = m['pc'], m['atari']
    assert half.shape == (at['h'], at['w']), path
    head = struct.pack('<HBHBBBHHHH', at['x'] // 2, at['line'], at['w'] // 2, at['h'],
                       1, 0, pc['x'], pc['y'], pc['w'], pc['h'])
    p = (im.getpalette() + [0] * 48)[:48]
    return head + bytes(p) + hr.pack(half)


def art():
    """{number: blob} of the redrawn pictures in art/vbxe."""
    import json
    d = vol.GAME / 'art'
    if not (d / 'manifest.json').exists():
        return {}
    out = {}
    for m in json.loads((d / 'manifest.json').read_text()):
        f = d / 'vbxe' / (m['name'] + '.png')
        if m['number'] is not None and f.exists():
            out[m['number']] = art_blob(m, f)
    return out


def pictures():
    """[(number, blob)] for the pictures the cartridge carries: the kept
    originals, replaced or joined by the redrawn ones in art/vbxe."""
    new = art()
    out = []
    for first, name in PIC_FILES:
        if name not in PIC_KEEP:
            continue
        for i, d in enumerate(vol.entries(name)):
            if d and first + i not in new:
                out.append((first + i, picture_blob(d)))
    out += sorted(new.items())
    return out


def text_blob(d):
    n = struct.unpack_from('<H', d, 4)[0]
    ids = struct.unpack_from('<%dH' % n, d, struct.unpack_from('<H', d, 6)[0])
    offs = struct.unpack_from('<%dH' % (n + 1), d, struct.unpack_from('<H', d, 8)[0])
    strings = []
    for k in range(n):
        # (bytes under 0x20 are stored as they are: 0 ends a line, 9 is a tab)
        raw = d[offs[k]:offs[k + 1]]
        s = bytes((0x1F - c) & 0xFF if c >= 0x20 else c for c in raw)
        strings.append(s.rstrip(b'\0') + b'\0\0')    # lines, then an empty one
    base = 2 + 4 * n
    pos = []
    for s in strings:
        pos.append(base)
        base += len(s)
    assert base < 0x10000
    return (struct.pack('<H', n) + struct.pack('<%dH' % n, *ids) +
            struct.pack('<%dH' % n, *pos) + b''.join(strings))


def texts():
    return [(i, text_blob(d)) for i, d in enumerate(vol.entries('KXTXE.VOL')) if d]


def font_atlas():
    """256 glyphs, 8x8 (the 8x16 font halved: rows OR-ed in pairs), as HR
    nibbles (set pixel = 15): 32 bytes a glyph, 4 bytes a row."""
    f = hr.font8x16(vol.GAME / 'KXASC.VOL')
    out = bytearray()
    for g in f:
        for r in range(8):
            bits = g[2 * r] | g[2 * r + 1]
            for c in range(0, 8, 2):
                hi = 15 if bits & (0x80 >> c) else 0
                lo = 15 if bits & (0x40 >> c) else 0
                out.append(hi << 4 | lo)
    return bytes(out)


def prop_font(entry=2):
    """KXDAT entry 2: 256 widths, then 256 glyphs of 16x20 (2 bytes a row,
    MSB left).  Halved to 16x10 (rows OR-ed in pairs); each glyph twice, at
    pixel offset 0 and 1, as HR nibbles 9 bytes x 10 rows in a 128-byte
    slot: glyph c offset s at c * 256 + s * 128.  -> (atlas, widths)"""
    d = vol.entries('KXDAT.VOL')[entry]
    widths = bytes(d[:256])
    atlas = bytearray(256 * 256)
    for c in range(256):
        g = d[256 + 40 * c:256 + 40 * c + 40]
        for r in range(10):
            bits = ((g[4 * r] << 8 | g[4 * r + 1]) | (g[4 * r + 2] << 8 | g[4 * r + 3])) << 2
            for s in (0, 1):
                v = bits >> s                     # 18 bits, pixel 0 = bit 17
                row = bytearray(9)
                for px in range(18):
                    if v & (1 << (17 - px)):
                        row[px // 2] |= 0xF0 if px % 2 == 0 else 0x0F
                o = c * 256 + s * 128 + r * 9
                atlas[o:o + 9] = row
    return bytes(atlas), widths


def default_palette(img):
    """DS:06C6, used by host 70."""
    a = 0x136F * 16 + 0x6C6
    return bytes(v for i in range(16) for v in grb_rgb(struct.unpack_from('<H', img, a + 2 * i)[0]))


def place(cart, dir_bank):
    """Stream pictures and banks into the cartridge, fill the directories."""
    pdir = bytearray(4 * NPICS)
    size = 0
    for n, blob in pictures():
        b, a = cart.stream_add(blob, dir_bank + 1)
        struct.pack_into('<BHB', pdir, 4 * n, b, a, 1)
        size += len(blob)
    tdir = bytearray(4 * NTXT)
    for n, blob in texts():
        b, a = cart.stream_add(blob, dir_bank + 1)
        struct.pack_into('<BHB', tdir, 4 * n, b, a, 1)
        size += len(blob)
    for name, n, off, loff in (('KXSEQ.VOL', NSEQ, SEQ_DIR, SEQ_LEN),
                               ('KXMAP.VOL', NMAP, MAP_DIR, MAP_LEN),
                               ('KXDAT.VOL', NDAT, DAT_DIR, DAT_LEN)):
        ddir = bytearray(4 * n)
        dlen = bytearray(2 * n)
        for i, d in enumerate(vol.entries(name)[:n]):
            if d:
                b, a = cart.stream_add(d, dir_bank + 1)
                struct.pack_into('<BHB', ddir, 4 * i, b, a, 1)
                struct.pack_into('<H', dlen, 2 * i, len(d))
                size += len(d)
        cart.fill_at(dir_bank, 0x8000 + off, ddir)
        cart.fill_at(dir_bank, 0x8000 + loff, dlen)
    cart.fill_at(dir_bank, 0x8000 + PIC_DIR, pdir)
    cart.fill_at(dir_bank, 0x8000 + TXT_DIR, tdir)
    cart.fill[dir_bank] = DIR_END
    return size
