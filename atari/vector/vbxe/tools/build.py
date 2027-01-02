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


def pieces(stream, room=STAGE_END - STAGE):
    """Cut the stream between its records."""
    out, cur, p = [], b'', 0
    while p < len(stream):
        kind, _, _, n = struct.unpack_from('<BHBH', stream, p)
        size = 6 + n if kind == 1 else 6 + 1 + 2 + 1
        if len(cur) + size + 1 > room:
            out.append(cur + b'\0')
            cur = b''
        cur += stream[p:p + size]
        p += size
    return out + [cur + b'\0']


BANK, EASY = 8192, 126                                  # EASY_BANK in src/equ.asm
TAIL = bytes([0x60,                                   # $bfe0: nothing to do before the start
              0x8d, 0x00, 0xd5, 0x4c, 0x00, 0xa0])    # $bfe1: bank 0, start
TAIL += b'\xff' * (26 - len(TAIL)) + struct.pack('<HBBH', 0xbfe1, 0, 4, 0xbfe0)


def cartridge(name, lab, segs):
    """name.car: CART type 42, AtariMax MaxFlash 8 Mbit."""
    memory = bytearray(65536)
    for a, d in segs:
        memory[a:a + len(d)] = d
    parts = pieces((GEN / 'stream.bin').read_bytes(), BANK)
    loader, program = 2 + len(parts), 3 + len(parts)
    pages = -(-(lab['CODE_END'] - 0x2000) // 256)
    (GEN / 'cart.asm').write_text(''.join(f'{k} = {v}\n' for k, v in dict(
        LOADER_BANK=loader, PIECES=len(parts), PROGRAM_BANK=program, PROGRAM_PAGES=pages,
        UPLOAD_NEXT=lab['UPLOAD.NEXT'], DETECT=lab['DETECT'], START=lab['START']).items()))
    r = subprocess.run(['mads', 'cart.asm', '-o:gen/boot.bin', '-l:gen/boot.lst'], cwd=ROOT, capture_output=True, text=True)
    if r.returncode:
        sys.exit(r.stdout[-3000:] + r.stderr[-2000:])
    boot, rom = (GEN / 'boot.bin').read_bytes(), bytearray(b'\xff' * (128 * BANK))
    def put(bank, data):
        rom[bank * BANK:bank * BANK + len(data)] = data
    for b in (0, 127):
        put(b, boot)
    put(1, memory[0xa000:lab['ROUTE_END_']])
    size = lab['EZ_LEVEL_END'] - lab['EZ_LEVEL']
    assert lab['RT_LEVEL'] == 0xa000 and size == lab['RT_LEVEL_END'] - 0xa000
    put(EASY, memory[lab['EZ_LEVEL']:lab['EZ_LEVEL_END']] + memory[0xa000 + size:lab['ROUTE_END_']])
    for i, piece in enumerate(parts):
        put(2 + i, piece)
    put(loader, memory[0x8c00:0x9000])
    banks = -(-pages // 32)
    for i in range(banks):
        put(program + i, memory[0x2000 + i * BANK:0x2000 + (i + 1) * BANK])
    for b in (0, 1, 127):
        assert len(boot) < BANK - 32
        put(b, rom[b * BANK:(b + 1) * BANK - 32] + TAIL)
    (ROOT / f'{name}.car').write_bytes(struct.pack('>4sIII', b'CART', 42, sum(rom) & 0xffffffff, 0) + rom)
    print('%s.car: %d of 128 banks' % (name, program + banks + 2))


def main():
    gen.main()
    song = ROOT / 'music' / 'orbita.asm'
    if not song.exists() or song.stat().st_mtime < (ROOT / 'music' / 'orbita.py').stat().st_mtime:
        subprocess.run([sys.executable, str(ROOT.parents[2] / 'makeatarimusic/tools/amusic.py'), 'build',
                        str(ROOT / 'music' / 'orbita.py')], check=True)
    cartridge('kosmotronik', *program('kosmotronik'))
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
    loader = [s for s in segs if 0x8c00 <= s[0] < 0xa000]
    code = [s for s in segs if s[0] < 0x8c00 or s[0] >= 0xa000]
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
    return lab, segs


if __name__ == '__main__':
    main()
