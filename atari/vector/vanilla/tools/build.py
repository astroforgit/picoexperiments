#!/usr/bin/env python3
"""kosmotronik-vanilla.car: data, assembler, 1 MB AtariMax cartridge (bank 0, 127 start; 1 course; 2-6 program; 7 course of the easy level; 8.. circles and the rest)."""
import struct
import subprocess
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import lines
import make_data

GEN, BANK, PROGRAM, EASY = ROOT / 'gen', 8192, 2, 7
TAIL = bytes([0x60, 0x8d, 0x00, 0xd5, 0x4c, 0x00, 0xa0])    # $bfe0: nothing to do; $bfe1: bank 0, start
TAIL += b'\xff' * (26 - len(TAIL)) + struct.pack('<HBBH', 0xbfe1, 0, 4, 0xbfe0)


def mads(src, out, *more):
    r = subprocess.run(['mads', src, f'-o:gen/{out}', *more], cwd=ROOT, capture_output=True, text=True)
    if r.returncode:
        sys.exit(r.stdout[-3000:] + r.stderr[-2000:])


def labels(path=GEN / 'kosmo.lab'):
    out = {}
    for line in path.read_text(errors='ignore').splitlines():
        part = line.split()
        if len(part) == 3:
            out[part[2].upper()] = int(part[1], 16)
    return out


def main():
    banks = make_data.main()
    (GEN / 'lines.asm').write_text(lines.text())
    mads('route.asm', 'route.bin', '-t:gen/route.lab')
    banks[1] = (GEN / 'route.bin').read_bytes()
    mads('easy.asm', 'easy.bin')
    easy = (GEN / 'easy.bin').read_bytes()
    banks[EASY] = easy + banks[1][len(easy):]
    (GEN / 'course.asm').write_text(''.join(f'{k.lower()} = ${v:04x}\n' for k, v in labels(GEN / 'route.lab').items()))
    mads('kosmo.asm', 'kosmo.xex', '-t:gen/kosmo.lab', '-l:gen/kosmo.lst')
    lab, data, mem, p = labels(), (GEN / 'kosmo.xex').read_bytes(), bytearray(65536), 2
    while p < len(data):
        a, b = struct.unpack_from('<HH', data, p)
        p += 4
        mem[a:b + 1] = data[p:p + b + 1 - a]
        p += b + 1 - a
    assert lab['GAP_PAGES'] <= 32
    for i, (a, n) in enumerate(((0x2000, 0x2000), (0xc000, 0x1000), (0xd800, 0x2000), (0xf800, 0x800), (0x4000, 0x2000))):
        banks[PROGRAM + i] = bytes(mem[a:a + n])
    (GEN / 'cart.asm').write_text(f"PROGRAM_BANK = {PROGRAM}\nGAP_PAGES = {lab['GAP_PAGES']}\nSTART = ${lab['START']:04x}\n")
    mads('cart.asm', 'boot.bin')
    banks[0] = banks[127] = (GEN / 'boot.bin').read_bytes()
    rom = bytearray(b'\xff' * (128 * BANK))
    for n, b in banks.items():
        assert len(b) <= BANK, (n, len(b))
        rom[n * BANK:n * BANK + len(b)] = b
    for n in (0, 1, 127):
        assert len(banks[n]) <= BANK - 32, (n, len(banks[n]))
        rom[(n + 1) * BANK - 32:(n + 1) * BANK] = TAIL
    (ROOT / 'kosmotronik-vanilla.car').write_bytes(struct.pack('>4sIII', b'CART', 42, sum(rom) & 0xffffffff, 0) + rom)
    print('program $2000-$%04x, $c000-$%04x, $d800-$%04x; %d of 128 banks' % (lab['LOW_END'], lab['MID_END'], lab['HIGH_END'], len(banks)))


if __name__ == '__main__':
    main()
