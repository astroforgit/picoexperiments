#!/usr/bin/env python3
"""Readers for the Playdate files in DigPitRunnerDemo.pdx.

  pdz  zip-like container of compiled Lua chunks
  pdi  one image (1 bit + optional mask)
  pdt  image table (animation frames)
  pft  font
  pda  audio

Images are returned as numpy arrays: 0 = black, 1 = white, 2 = transparent.

Run as a script to unpack the whole bundle into ../pdx-out (PNGs, .luac, .wav):
    python3 tools/pdx.py
"""
import struct
import sys
import wave
import zlib
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
PDX = ROOT / 'DigPitRunnerDemo.pdx'


def _cell(buf, off=0):
    """Decode one image cell at buf[off:]; returns (array, cell_size_in_bytes).

    The header holds the stored (cropped) size; the clip margins l/r/t/b are
    transparent rows/columns around it, so the full image is
    (h + ct + cb) x (w + cl + cr)."""
    cw, ch, stride, cl, cr, ct, cb, flags = struct.unpack_from('<8H', buf, off)
    p = off + 16
    has_mask = flags & 3
    img = np.full((ch + ct + cb, cw + cl + cr), 2, np.uint8)
    if cw > 0 and ch > 0:
        data = np.frombuffer(buf, np.uint8, stride * ch, p)
        bits = np.unpackbits(data.reshape(ch, stride), axis=1)[:, :cw]
        p += stride * ch
        if has_mask:
            mdata = np.frombuffer(buf, np.uint8, stride * ch, p)
            mbits = np.unpackbits(mdata.reshape(ch, stride), axis=1)[:, :cw]
            p += stride * ch
        else:
            mbits = np.ones_like(bits)
        img[ct:ct + ch, cl:cl + cw] = np.where(mbits == 1, bits, 2)
    return img, p - off


def _payload(raw, magic):
    assert raw[:12] == magic, (raw[:12], magic)
    flags, = struct.unpack_from('<I', raw, 12)
    if flags & 0x80000000:
        return zlib.decompress(raw[32:])
    return raw[16:]


def read_pdi(path):
    buf = _payload(Path(path).read_bytes(), b'Playdate IMG')
    img, _ = _cell(buf)
    return img


def read_pdt(path):
    """Returns (frames, cells_per_row)."""
    buf = _payload(Path(path).read_bytes(), b'Playdate IMT')
    n, per_row = struct.unpack_from('<HH', buf, 0)
    offs = struct.unpack_from('<%dI' % n, buf, 4)
    base = 4 + 4 * n
    frames = []
    starts = (0,) + offs[:-1]          # the table holds end offsets
    for i in range(n):
        img, _ = _cell(buf, base + starts[i])
        frames.append(img)
    return frames, per_row


def read_pdz(path):
    """Returns {name: bytes} for every entry (Lua chunks are compiled bytecode)."""
    raw = Path(path).read_bytes()
    assert raw[:12] == b'Playdate PDZ'
    p = 16
    out = {}
    while p < len(raw):
        hdr, = struct.unpack_from('<I', raw, p)
        flags = hdr & 0xff
        length = hdr >> 8
        p += 4
        e = raw.index(b'\0', p)
        name = raw[p:e].decode()
        p = (e + 1 + 3) & ~3
        if flags & 0x80:
            data = zlib.decompress(raw[p + 4:p + length])
        else:
            data = raw[p:p + length]
        p += length
        out[name] = (flags & 0x7f, data)
    return out


def read_pft(path):
    """Font: returns {codepoint: (advance, image)} for page 0 (ASCII)."""
    raw = Path(path).read_bytes()
    assert raw[:12] == b'Playdate FNT'
    flags, = struct.unpack_from('<I', raw, 12)
    buf = zlib.decompress(raw[32:]) if flags & 0x80000000 else raw[16:]
    # page 0 record: 3 reserved bytes, glyph count, 32-byte usage bitmap,
    # u16 end offsets (one per glyph), then the glyph records (4-byte aligned):
    # advance (1 byte, 3 more) and an image cell
    for p in range(4, 400, 4):                   # page 0 record: bit count matches
        count = buf[p + 3]
        bitmap = buf[p + 4:p + 36]
        chars = [i for i in range(256) if bitmap[i // 8] & (1 << (i % 8))]
        if buf[p:p + 3] == b'\0\0\0' and count and len(chars) == count:
            break
    else:
        raise ValueError('no page 0')
    offs = struct.unpack_from('<%dH' % count, buf, p + 36)
    base = (p + 36 + 2 * count + 3) & ~3
    glyphs = {}
    for g, ch in enumerate(chars):
        rec = base + (offs[g - 1] if g else 0)
        img, _ = _cell(buf, rec + 4)
        glyphs[ch] = (buf[rec], img)
    return glyphs


def read_pda(path):
    """Returns (rate, format_byte, samples as int16 numpy array or bytes)."""
    raw = Path(path).read_bytes()
    assert raw[:12] == b'Playdate AUD', raw[:12]
    rate = raw[12] | raw[13] << 8 | raw[14] << 16
    fmt = raw[15]
    data = raw[16:]
    return rate, fmt, data


def png(img, path, scale=1):
    from PIL import Image
    rgba = np.zeros(img.shape + (4,), np.uint8)
    rgba[img == 1] = (255, 255, 255, 255)
    rgba[img == 0] = (0, 0, 0, 255)
    rgba[img == 2] = (255, 0, 255, 0)
    im = Image.fromarray(rgba, 'RGBA')
    if scale > 1:
        im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
    im.save(path)


def sheet(frames, per_row):
    h = max(f.shape[0] for f in frames)
    w = max(f.shape[1] for f in frames)
    per_row = max(1, min(per_row or len(frames), len(frames)))
    rows = (len(frames) + per_row - 1) // per_row
    out = np.full((rows * (h + 1), per_row * (w + 1)), 2, np.uint8)
    for i, f in enumerate(frames):
        r, c = divmod(i, per_row)
        out[r * (h + 1):r * (h + 1) + f.shape[0], c * (w + 1):c * (w + 1) + f.shape[1]] = f
    return out


def main():
    out = ROOT / 'pdx-out'
    out.mkdir(exist_ok=True)
    for f in sorted(PDX.rglob('*')):
        if not f.is_file():
            continue
        rel = f.relative_to(PDX)
        dst = out / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        try:
            if f.suffix == '.pdz':
                for name, (kind, data) in read_pdz(f).items():
                    d = out / 'lua' / (name + '.luac')
                    d.parent.mkdir(parents=True, exist_ok=True)
                    d.write_bytes(data)
            elif f.suffix == '.pdi':
                png(read_pdi(f), dst.with_suffix('.png'))
            elif f.suffix == '.pdt':
                frames, per_row = read_pdt(f)
                png(sheet(frames, per_row), dst.with_suffix('.png'))
                print(rel, len(frames), 'frames', frames[0].shape)
            elif f.suffix == '.pda':
                rate, fmt, data = read_pda(f)
                print(rel, rate, fmt, len(data))
        except Exception as e:  # report and continue
            print('FAIL', rel, e)


if __name__ == '__main__':
    sys.exit(main())
