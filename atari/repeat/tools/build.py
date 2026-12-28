#!/usr/bin/env python3
"""Build repeat.xex: assets, music, MADS, then the video memory upload
segments (each staged at $8000 and decoded by the INI routine UPLOAD)."""
import struct
import subprocess
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
GEN = ROOT / 'gen'
sys.path.insert(0, str(ROOT / 'tools'))
from atari_emu import load_labels


def main():
    if not (ROOT / 'original' / 'levels.json').exists():
        sys.exit('original/ is missing: run tools/extract.py first (see README.md)')
    import assets
    import music
    assets.main()
    music.main()
    r = subprocess.run(['mads', 'repeat.asm', '-o:gen/main.xex', '-t:gen/repeat.lab', '-l:gen/repeat.lst'],
                       cwd=ROOT, capture_output=True, text=True)
    print(r.stdout[-2500:], r.stderr[-2500:])
    if r.returncode:
        sys.exit('mads failed')
    lab = load_labels(GEN / 'repeat.lab')
    xex = bytearray((GEN / 'main.xex').read_bytes())
    data = (GEN / 'data.bin').read_bytes()
    p = 0
    while p < len(data):
        n = struct.unpack_from('<H', data, p)[0]
        seg = data[p + 2:p + 2 + n]
        p += 2 + n
        assert n <= 0x1000
        xex += struct.pack('<HH', 0x8000, 0x8000 + n - 1) + seg
        xex += struct.pack('<HHH', 0x2E2, 0x2E3, lab['UPLOAD'])
    xex += struct.pack('<HHH', 0x2E0, 0x2E1, lab['START'])
    (ROOT / 'repeat.xex').write_bytes(xex)
    print('code ends at $%04x, repeat.xex %d bytes' % (lab['CODE_END'], len(xex)))


if __name__ == '__main__':
    main()
