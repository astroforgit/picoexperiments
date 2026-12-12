#!/usr/bin/env python3
"""Build a standalone AtariMax 8 Mbit CAR from the native game and story pages."""
import ctypes as c
from ctypes.util import find_library
import os
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
MADS = os.environ.get('MADS', 'mads')
BANK = 8192
OUTPUT = ROOT.parent / 'prince-and-the-nymph.car'


def pack(game, story):
    compress = c.CDLL(find_library('lz4') or 'liblz4.so.1').LZ4_compress_HC
    buffer = c.create_string_buffer(4200)
    payload = bytearray()
    directory = bytearray(1536)
    for base, stream in [(0, game + b'\0\0'), (768, story)]:
        if len(stream) > 256 * 4096:
            raise ValueError('Block directory overflow')
        for i in range(0, len(stream), 4096):
            data = stream[i:i+4096].ljust(4096, b'\0')
            size = compress(data, buffer, 4096, len(buffer), 12)
            if not size:
                raise ValueError('LZ4 compression failed')
            bank, offset = divmod(len(payload), BANK)
            if bank >= 126:
                raise ValueError('Cartridge full')
            index = base + i // 4096
            directory[index] = offset & 255
            directory[index+256] = 0xa0 + (offset >> 8)
            directory[index+512] = bank + 1
            payload.extend(buffer.raw[:size])
    if len(payload) > 126 * BANK:
        raise ValueError('Cartridge full')
    print(len(payload), 'compressed bytes')
    return directory, payload.ljust(126 * BANK, b'\xff')


def build(tmp):
    subprocess.run([MADS, 'city-vbxe.asm', '-x', '-o:'+str(tmp/'game.xex'),
                    '-t:'+str(tmp/'game.lab'), '-d:CARTRIDGE=1'], cwd=ROOT, check=True)
    labels = {p[2]: int(p[1], 16) for line in (tmp/'game.lab').read_text().splitlines()
              if len(p := line.split()) == 3}
    symbols = dict(read_entry='STORY.READ', write_entry='SAVEGAME.WRITE',
                   sector='STORY.READ_SECTOR', save_sector='STORY.SAVE_SECTOR',
                   boot_flag='SAVEGAME.BOOT_DISK')
    game = (tmp/'game.xex').read_bytes()
    # The 28 loading bar positions must cover the entire XEX including its terminator.
    stride = (len(game) + 2 + 28*4096 - 1) // (28*4096)
    (tmp/'symbols.inc').write_text(f'bar_stride = {stride}\n' + ''.join(
        f'{k} = {labels[v]}\n' for k, v in symbols.items()))
    # Sector 3 is a half sector on disk. Pad it to simplify page addressing.
    disk = (ROOT/'generated/heroes-story.atr').read_bytes()
    story = disk[272:400] + bytes(128) + disk[400:400+(labels['STORY.SAVE_SECTOR']-4)*256]
    if len(story) != (labels['STORY.SAVE_SECTOR'] - 3) * 256:
        raise ValueError('Truncated story disk')
    directory, payload = pack(game, story)
    (tmp/'directory.bin').write_bytes(directory)
    (tmp/'cartridge.asm').write_bytes((ROOT/'cartridge.asm').read_bytes())
    subprocess.run([MADS, 'cartridge.asm', '-o:boot.bin'], cwd=tmp, check=True)
    boot = (tmp/'boot.bin').read_bytes()
    if len(boot) != BANK:
        raise ValueError(f'Boot bank size {len(boot)}')
    rom = boot + payload + boot
    return struct.pack('>4sIII', b'CART', 42, sum(rom), 0) + rom


if __name__ == '__main__':
    with TemporaryDirectory() as folder:
        OUTPUT.write_bytes(build(Path(folder)))
    print(OUTPUT)
