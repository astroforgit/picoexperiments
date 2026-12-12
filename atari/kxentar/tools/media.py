"""Pictures, message banks and the font for the cartridge (tools/build.py).

Pictures (host 51/52 numbers, see HOSTS.md) are decoded here, halved
vertically (the original screen is 640x400, the Atari shows 640x200: rows
with an even screen y are kept) and stored as HR rows:
    x byte (word), y line, width in bytes (word), height, has palette, 0,
    [16 x R, G, B if it has one], rows
Message banks (KXTXE) are stored decoded:
    count (word), ids (count words), offsets from the bank start (count
    words), NUL-terminated strings ('[face:Name] text', 0x1F = new line)
The rows are KZ-compressed (tools/kz/kz.c, decoder src/kz.asm) when that
is smaller: header byte 7 = 1.  Compressed rows are cached in gen/kzc.
Both are streams in the cartridge (tools/cart.py stream_add); the directory
bank has 4 bytes per picture at PIC_DIR and per bank at TXT_DIR:
    bank, address (word), 1 = present
"""
import os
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

# picture number ranges -> (VOL, first number)
PIC_FILES = [(0, 'KXCEL'), (16, 'KXCHP'), (163, 'KXENM'), (334, 'KXFACE'),
             (371, 'KXETC')]
PIC_KEEP = {'KXFACE', 'KXETC', 'KXCEL', 'KXCHP', 'KXENM'}
KZ_DIR = vol.GAME / 'tools' / 'kz'
# the compressor's match penalty (bits) by set: higher = fewer, longer
# matches, so faster to decode but bigger; None = kept raw (faces and the
# dialogue boxes, KXETC 9 and 10: drawn at every speaker change)
KZ_PEN = {'KXFACE': None, 'KXCEL': 24, 'KXENM': 24}
KZ_RAW = {380, 381}
KZ_STORY_PEN = 8            # story pictures
GEN = vol.GAME / 'gen'


def kz_tool():
    """Build tools/kz/kz.c (gcc) into gen/kz when it is out of date."""
    import subprocess
    exe = GEN / 'kz'
    src = KZ_DIR / 'kz.c'
    if not exe.exists() or exe.stat().st_mtime < src.stat().st_mtime:
        GEN.mkdir(exist_ok=True)
        subprocess.run(['gcc', '-O2', '-o', str(exe), str(src)], check=True)
    return exe


def _kz_one(job):
    rows, wb, pen = job
    import hashlib
    import os
    import subprocess
    import tempfile
    key = hashlib.sha1(open(KZ_DIR / 'kz.c', 'rb').read() + rows + b'%d %d' % (wb, pen)).hexdigest()
    f = GEN / 'kzc' / (key + '.kz')
    if f.exists():
        return f.read_bytes()
    f.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=f.parent)
    os.write(fd, rows)
    os.close(fd)
    subprocess.run([str(GEN / 'kz'), tmp, tmp + '.kz', str(wb), str(pen)], check=True)
    out = open(tmp + '.kz', 'rb').read()
    os.unlink(tmp)
    os.replace(tmp + '.kz', f)
    return out


def kz_compress(rows_list):
    """[(rows bytes, row width, penalty)] -> [compressed bytes] (cached,
    in parallel)."""
    from concurrent.futures import ThreadPoolExecutor
    kz_tool()
    with ThreadPoolExecutor() as ex:
        return list(ex.map(_kz_one, rows_list))


def kz_pack(blobs, pens):
    """picture blobs -> the same with their rows compressed when smaller
    (pens: the compressor's match penalty for each, None = keep raw)."""
    heads, rows, jobs = [], [], []
    for b, pen in zip(blobs, pens):
        hl = 16 + (48 if b[6] else 0)
        heads.append(b[:hl])
        rows.append(b[hl:])
        if pen is not None:
            jobs.append((b[hl:], struct.unpack_from('<H', b, 3)[0], pen))
    done = iter(kz_compress(jobs))
    out = []
    for h, r, pen in zip(heads, rows, pens):
        c = next(done) if pen is not None else r
        if len(c) < len(r):
            h = h[:7] + b'\x01' + h[8:]
            out.append(h + c)
        else:
            out.append(h + r)
    return out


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


def censored_art(ch):
    """Require validated replacements for all marked story scenes."""
    import json
    import check_art
    root = vol.GAME / 'art'
    marked = {n for n, choice in ch.items() if choice.get('censor')}
    if not marked:
        raise ValueError('No censored scenes selected in scenes.json')
    manifest = json.loads((root / 'manifest.json').read_text())
    records = {m['number']: m for m in manifest if m['group'] == 'A'}
    out = {}
    for n in sorted(marked):
        if n not in records or n in INTRO_PICS:
            raise ValueError(f'Picture {n} is not a cartridge story scene')
        m = records[n]
        path = root / 'censored' / (m['name'] + '.png')
        if not path.is_file():
            raise ValueError(f'Missing censored picture: {path}')
        errors, _ = check_art.check(m, path, root / 'atari' / path.name)
        if errors:
            raise ValueError(f'{path.name}: ' + ', '.join(errors))
        out[n] = art_blob(m, path)
    return out


def pictures(censored=False):
    """[(number, blob)] for the pictures the cartridge carries: the kept
    originals, replaced or joined by the redrawn ones in art/vbxe."""
    new = art()
    ch = choices()
    replacements = censored_art(ch) if censored else {}
    new.update(replacements)
    out = {}
    pen = {}
    for first, name in PIC_FILES + STORY_FILES:
        for i, d in enumerate(vol.entries(name)):
            c = ch.get(first + i, {})
            if (d and first + i not in new and not (CENSOR and c.get('censor'))
                    and not c.get('textonly') and not c.get('use_text')
                    and first + i not in INTRO_PICS):
                out[first + i] = picture_blob(d)
                pen[first + i] = (None if first + i in KZ_RAW else
                                  KZ_PEN.get(name, KZ_STORY_PEN if (first, name) in STORY_FILES else 0))
    out.update(new)
    ks = sorted(out)
    out = dict(zip(ks, kz_pack([out[k] for k in ks], [pen.get(k, KZ_STORY_PEN) for k in ks])))
    # scenes.json: another picture's data, or none (the text is drawn)
    for n, c in ch.items():
        r = c.get('replace')
        if n not in replacements and isinstance(r, int) and r in out:
            out[n] = out[r]
    for n, k, y, lines in text_pictures():
        if n not in replacements:
            out.pop(n, None)
    return sorted(out.items())


STORY_FILES = [(208, 'KXPIC1'), (228, 'KXPIC2'), (245, 'KXPIC3'), (274, 'KXPIC4'),
               (304, 'KXOPEN'), (326, 'KXEND'), (393, 'KXOPENF')]
# scenes.json "censor" leaves a picture off the cartridge only with
# KX_CENSOR=1 ./build.sh; by default every picture goes on.
CENSOR = os.environ.get('KX_CENSOR', '') not in ('', '0')
INTRO_PICS = set(range(304, 326)) | set(range(393, 412))   # the opening: kxintro.xex
PTEXT_ID = 0xF000           # system bank messages: the text of text pictures
SYS_BANK = 135


def choices():
    """scenes.json "pictures" (tools/cutscenes.py): {number: choice}."""
    import json
    f = vol.GAME / 'scenes.json'
    if not f.exists():
        return {}
    return {int(k): v for k, v in json.loads(f.read_text())['pictures'].items()}


def pic_rect(n):
    """The PC rectangle {x, y, w, h} of picture n (None if unknown)."""
    for first, name in sorted(PIC_FILES + STORY_FILES, reverse=True):
        if n >= first:
            e = vol.entries(name)
            if n - first < len(e) and e[n - first]:
                g = gph.parse(e[n - first], 0)
                return {'x': g['x'], 'y': g['y'], 'w': g['w'], 'h': len(g['pix'])}
            return None
    return None


def text_y(n, pc):
    """PC y of the 80-line window that shows picture n's text: the bottom
    panel (y 312) in the opening and ending, which have no dialogue there;
    else the bottom of the picture, above the dialogue panel."""
    if n >= 304 or not pc:
        return 312
    return max(0, min(pc['y'] + pc['h'], 312) - 80)


def text_pictures():
    """[(number, message id, window y, lines)] of the pictures shown as
    text (scenes.json use_text / textonly with some text)."""
    out = []
    for n, c in sorted(choices().items()):
        if n in INTRO_PICS:
            continue
        if (c.get('use_text') or c.get('textonly')) and c.get('text', '').strip():
            lines = [x.rstrip() for x in c['text'].strip().split('\n')]
            out.append((n, PTEXT_ID + len(out), text_y(n, pic_rect(n)), lines))
    return out


def text_blob(d, extra=()):
    n = struct.unpack_from('<H', d, 4)[0]
    ids = struct.unpack_from('<%dH' % n, d, struct.unpack_from('<H', d, 6)[0])
    offs = struct.unpack_from('<%dH' % (n + 1), d, struct.unpack_from('<H', d, 8)[0])
    strings = []
    for k in range(n):
        # (bytes under 0x20 are stored as they are: 0 ends a line, 9 is a tab)
        raw = d[offs[k]:offs[k + 1]]
        s = bytes((0x1F - c) & 0xFF if c >= 0x20 else c for c in raw)
        strings.append(s.rstrip(b'\0') + b'\0\0')    # lines, then an empty one
    ids = list(ids)
    for k, lines in extra:
        if k in ids:                                  # (a replaced text)
            strings[ids.index(k)] = (b'\0'.join(x.encode('cp437', 'replace') or b' '
                                                for x in lines) + b'\0\0')
            continue
        ids.append(k)
        strings.append(b'\0'.join(x.encode('cp437', 'replace') or b' ' for x in lines) + b'\0\0')
    n = len(ids)
    base = 2 + 4 * n
    pos = []
    for s in strings:
        pos.append(base)
        base += len(s)
    assert base < 0x10000
    return (struct.pack('<H', n) + struct.pack('<%dH' % n, *ids) +
            struct.pack('<%dH' % n, *pos) + b''.join(strings))


# "Exit to MSDOS" (System menu, title menu) is "Credits" here, its popup
# (0x1617, '~' lines: not choices) the port's credit; see tools/scripts.py.
CREDITS = [
    (0x15f5, ['Credits']),
    (0x1a2e, ['CREDITS']),
    (0x1617, ['~Knights of Xentar', '~VBXE version by Astrofor', 'OK']),
]


def texts():
    extra = [(k, lines) for n, k, y, lines in text_pictures()] + CREDITS
    return [(i, text_blob(d, extra if i == SYS_BANK else ()))
            for i, d in enumerate(vol.entries('KXTXE.VOL')) if d]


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
    MSB left).  Halved to 16x10 (rows OR-ed in pairs); printable ASCII is
    replaced by tools/pfont.py (DejaVu Sans drawn for 640x200); each glyph twice, at
    pixel offset 0 and 1, as HR nibbles 9 bytes x 10 rows in a 128-byte
    slot: glyph c offset s at c * 256 + s * 128.  -> (atlas, widths)"""
    import pfont
    d = vol.entries('KXDAT.VOL')[entry]
    widths = bytearray(d[:256])
    new = pfont.glyphs()            # printable ASCII: DejaVu Sans for 640x200
    for c, (_, w) in new.items():
        widths[c] = w
    widths = bytes(widths)
    atlas = bytearray(256 * 256)
    for c in range(256):
        g = d[256 + 40 * c:256 + 40 * c + 40]
        for r in range(10):
            if c in new:
                bits = new[c][0][r] << 2
            else:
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


def place(cart, dir_bank, censored=False):
    """Stream pictures and banks into the cartridge, fill the directories."""
    pdir = bytearray(4 * NPICS)
    size = 0
    seen = {}                   # (a replaced picture shares the data)
    for n, blob in pictures(censored):
        if id(blob) not in seen:
            seen[id(blob)] = cart.stream_add(blob, dir_bank + 1)
            size += len(blob)
        b, a = seen[id(blob)]
        struct.pack_into('<BHB', pdir, 4 * n, b, a, 1)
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
