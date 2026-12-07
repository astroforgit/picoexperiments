#!/usr/bin/env python3
"""Build digpit.xex: assets, MADS, then the XEX with the VRAM upload
segments (each staged at $8000 and decoded by the INI routine UPLOAD)."""
import struct, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
GEN = ROOT / 'gen'
sys.path.insert(0, str(ROOT / 'tools'))


def labels(path):
    out = {}
    for line in path.read_text().splitlines():
        p = line.split()
        if len(p) == 3:
            try:
                out[p[2].upper()] = int(p[1], 16)
            except ValueError:
                pass
    return out


def main():
    import assets
    assets.main()
    r = subprocess.run(['mads', 'dig.asm', '-o:gen/main.xex', '-t:gen/dig.lab', '-l:gen/dig.lst'],
                       cwd=ROOT, capture_output=True, text=True)
    out = r.stdout + r.stderr
    print('\n'.join(l for l in out.splitlines() if 'ERROR' in l or 'end' in l or 'WARN' in l)[-3000:])
    if r.returncode:
        sys.exit('mads failed')
    L = labels(GEN / 'dig.lab')
    xex = bytearray((GEN / 'main.xex').read_bytes())
    data = (GEN / 'vram.bin').read_bytes()
    p = 0
    nseg = 0
    while p < len(data):
        n = struct.unpack_from('<H', data, p)[0]
        seg = data[p + 2:p + 2 + n]
        p += 2 + n
        assert n <= 0x1000
        xex += struct.pack('<HH', 0x8000, 0x8000 + n - 1) + seg
        xex += struct.pack('<HHH', 0x2E2, 0x2E3, L['UPLOAD'])
        nseg += 1
    xex += struct.pack('<HHH', 0x2E0, 0x2E1, L['START'])
    (ROOT / 'digpit.xex').write_bytes(xex)
    print('digpit.xex: %d bytes, %d upload segments, code end $%04x' % (len(xex), nseg, L['CODE_END']))


if __name__ == '__main__':
    main()
