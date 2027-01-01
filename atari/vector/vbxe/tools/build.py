#!/usr/bin/env python3
"""kosmotronik.xex and kosmotronik-demo.xex (plays itself): tables and chains (gen.py), music, assembler, and the video memory as pieces that the loader unpacks."""
import struct
import subprocess
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
GEN = ROOT / 'gen'
sys.path.insert(0, str(ROOT / 'tools'))
import gen
from atari_emu import load_labels

STAGE, STAGE_END = 0x3000, 0x8c00


def pieces(stream):
    """Cut the stream between its records."""
    out, cur, p = [], b'', 0
    while p < len(stream):
        kind, _, _, n = struct.unpack_from('<BHBH', stream, p)
        size = 6 + n if kind == 1 else 6 + 1 + 2 + 1
        if len(cur) + size + 1 > STAGE_END - STAGE:
            out.append(cur + b'\0')
            cur = b''
        cur += stream[p:p + size]
        p += size
    return out + [cur + b'\0']


def main():
    gen.main()
    song = ROOT / 'music' / 'orbita.asm'
    if not song.exists() or song.stat().st_mtime < (ROOT / 'music' / 'orbita.py').stat().st_mtime:
        subprocess.run([sys.executable, str(ROOT.parents[2] / 'makeatarimusic/tools/amusic.py'), 'build',
                        str(ROOT / 'music' / 'orbita.py')], check=True)
    program('kosmotronik')
    program('kosmotronik-demo', '-d:AUTOPLAY=1')


def program(name, *options):
    r = subprocess.run(['mads', 'kosmotronik.asm', '-o:gen/main.xex', f'-t:gen/{name}.lab', f'-l:gen/{name}.lst', *options],
                       cwd=ROOT, capture_output=True, text=True)
    if r.returncode:
        sys.exit(r.stdout[-3000:] + r.stderr[-2000:])
    lab = load_labels(GEN / f'{name}.lab')
    xex, main_ = bytearray(b'\xff\xff'), (GEN / 'main.xex').read_bytes()
    segs, p = [], 0
    while p < len(main_):
        a, = struct.unpack_from('<H', main_, p)
        if a == 0xffff:
            p += 2
            continue
        b, = struct.unpack_from('<H', main_, p + 2)
        segs.append((a, main_[p + 4:p + 5 + b - a]))
        p += 5 + b - a
    loader = [s for s in segs if s[0] >= 0x8c00]
    code = [s for s in segs if s[0] < 0x8c00]
    seg = lambda a, d: struct.pack('<HH', a, a + len(d) - 1) + d
    for a, d in loader:
        xex += seg(a, d)
    for piece in pieces((GEN / 'stream.bin').read_bytes()):
        xex += seg(STAGE, piece) + seg(0x2e2, struct.pack('<H', lab['UPLOAD']))
    for a, d in code:
        xex += seg(a, d)
    xex += seg(0x2e0, struct.pack('<H', lab['START']))
    (ROOT / f'{name}.xex').write_bytes(xex)
    print('program $2000-$%04x, %s.xex %d bytes' % (lab['CODE_END'], name, len(xex)))


if __name__ == '__main__':
    main()
