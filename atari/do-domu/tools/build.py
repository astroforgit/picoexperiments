#!/usr/bin/env python3
"""Build do-domu.car (1 MB AtariMax MaxFlash 8 Mbit, CART type 42)."""
import struct
import subprocess
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
GEN = ROOT / 'gen'
sys.path.insert(0, str(ROOT / 'tools'))
BANK, PROGRAM_BANKS = 8192, 4
CAR = ROOT / 'do-domu.car'


def mads(src, out, lab):
    r = subprocess.run(['mads', src, '-o:gen/' + out, '-t:gen/' + lab, '-l:gen/' + out + '.lst'],
                       cwd=ROOT, capture_output=True, text=True)
    if r.returncode:
        CAR.exists() and CAR.unlink()       # never test an old cartridge
        sys.exit(r.stdout[-3000:] + r.stderr[-2000:] + '\nmads failed')
    return (GEN / out).read_bytes()


def main():
    import assets
    import music
    from atari_emu import load_labels
    assets.main()
    music.main()
    first = 1 + PROGRAM_BANKS
    (GEN / 'layout.asm').write_text('GFX_BANK = %d\n' % first)
    program = mads('do-domu.asm', 'main.bin', 'main.lab')
    end = load_labels(GEN / 'main.lab')['CODE_END']
    assert len(program) == end - 0x2000, 'the program file has gaps (.ds?)'
    boot = mads('cart.asm', 'boot.bin', 'boot.lab')
    assert boot[0] == 0x60 and len(boot) < BANK - 6 and len(program) <= 0x7000
    boot += b'\xff' * (BANK - 6 - len(boot)) + struct.pack('<HBBH', 0xA001, 0, 4, 0xA000)
    gfx = (GEN / 'groups.bin').read_bytes()
    assert first * BANK + len(gfx) <= 127 * BANK, 'the cartridge is full'
    rom = bytearray(b'\xff' * (128 * BANK))
    rom[BANK:BANK + len(program)] = program
    rom[first * BANK:first * BANK + len(gfx)] = gfx
    for b in (0, 127):
        rom[b * BANK:(b + 1) * BANK] = boot
    CAR.write_bytes(struct.pack('>4sIII', b'CART', 42, sum(rom) & 0xFFFFFFFF, 0) + rom)
    print('program $2000-$%04x (up to $9000), cartridge: %d of 127 banks' % (end, first - (-len(gfx) // BANK)))


if __name__ == '__main__':
    main()
