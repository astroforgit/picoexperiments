#!/usr/bin/env python3
"""src/meta.asm against the NES routine it replaces ($F8B3): every frame of
every figure, mirrored or not, at many places. test_meta.py [PART PARTS]"""
import random
import sys
from a8 import labels
from build import B, BANK, GEN, GROUPS_BANK, OUT
import gfx
import meta
from py65.devices.mpu6502 import MPU

lab = labels()
rom = OUT.read_bytes()[16:]
bank = lambda n: rom[n * BANK:(n + 1) * BANK]
where = GROUPS_BANK()


class Mem(bytearray):
    pass


def call(mem, pc):
    c = MPU(memory=mem)
    c.sp = 0xF0
    mem[0x1F1], mem[0x1F2] = 0xFF, 0x04            # RTS to $0500
    c.pc = pc
    while c.pc != 0x0500:
        c.step()
    return c.processorCycles


def visible(mem, first):
    """(y, tile, attribute, x) of the sprites that can be seen, in order."""
    out = []
    for i in range(0xFC, 3, -4):
        y, t, a, x = mem[0x200 + i:0x204 + i]
        if i > mem[0x503] and y < 0xC2 and x < 252:         # (the original drops the last 4 columns)
            out.append((y, t, a & 0xE3, x))
    return out


def pair(a, b):
    """Both lists without tiles at the left and right edge that only one has,
    and with the original's x where a tile moved into a window (meta.SNAP)."""
    i = j = 0
    c, d = [], []
    edge = lambda x: x < meta.SNAP or x >= 252 - meta.SNAP
    while i < len(a) or j < len(b):
        if i < len(a) and j < len(b) and a[i][:3] == b[j][:3] and abs(a[i][3] - b[j][3]) <= meta.SNAP:
            c.append(a[i])
            d.append(a[i])
            i, j = i + 1, j + 1
        elif i < len(a) and edge(a[i][3]):
            i += 1
        elif j < len(b) and edge(b[j][3]):
            j += 1
        else:
            return a, b
    return c, d


def setup(mem, obj, g, f, flip, rnd, near):
    mem[0:0x100] = bytes(rnd.randrange(256) for _ in range(256))
    mem[0x49], mem[0x503], mem[0x32] = obj, 0xFC, 0
    mem[0x9A + obj], mem[0xA2 + obj], mem[0xD2 + obj] = g, f | flip << 7, rnd.choice((0, 1, 2, 3, rnd.randrange(64)))
    x, y = rnd.randrange(-40, 300) if near else 128, rnd.randrange(-20, 260) if near else 80
    mem[0x8A + obj] = mem[0x92 + obj] = mem[0xDB] = mem[0xDC] = mem[0xDD] = mem[0xDE] = mem[0x39] = 0
    mem[0x5A + obj], mem[0x62 + obj] = x & 255, x >> 8 & 255
    mem[0x72 + obj], mem[0x7A + obj] = y & 255, y >> 8 & 255


def main(part, parts):
    old, new = bytearray(65536), bytearray(65536)
    b7 = (gfx.FULL / 'gen/bank7-atari.bin').read_bytes()
    nes = {b: (gfx.FULL / f'gen/bank{b}.bin').read_bytes() for b in (3, 4)}
    old[0xC000:] = b7
    old[0xFEEE] = 0x60                              # bank switch: done here
    old[0xFA7E] = 0x60
    rnd, frames, tests, tiles, cyc = random.Random(part), meta.frames(), 0, 0, [0, 0]
    for g in range(part, len(frames), parts):
        old[0x8000:0xC000] = nes[meta.GROUPS[g]]
        new[0xA000:0xC000] = bank(where[g])
        for f, (p, prog) in enumerate(frames[g]):
            if not 0x8000 <= p < 0xC000 or p == 0x9FFF or (meta.GROUPS[g], p) in meta.NO_FIGURE:
                continue                        # no frame; an empty one must be empty in the original too
            for k in range(10):
                obj = rnd.randrange(8)
                setup(old, obj, g, f, k & 1, rnd, k > 1)
                new[0:0x100] = old[0:0x100]
                new[0x503] = 0xFC
                new[lab['ms_pose']] = new[0xA2 + obj]
                cyc[0] += call(old, 0xF8B3)
                c = MPU(memory=new)
                c.x = obj
                c.sp, c.pc = 0xF0, lab['meta_build']
                new[0x1F1], new[0x1F2] = 0xFF, 0x04
                n = 0
                while c.pc != 0x0500:
                    c.step()
                    n += 1
                    assert n < 100000, (g, f)
                cyc[1] += c.processorCycles
                a, b = visible(old, 0), visible(new, 0)
                a, b = pair(a, b)
                if len(a) > 50:                 # the table is full: cut off at different places
                    a, b = a[:45], b[:45]
                assert a == b, f'group {g} frame {f} test {k} object {obj}:\n{a}\n{b}'
                tests += 1
                tiles += len(a)
    print(f'part {part}: {tests} figures, {tiles} sprites equal; {cyc[0] // tests} -> {cyc[1] // tests} cycles')


if __name__ == '__main__':
    main(*(map(int, sys.argv[1:3]) if len(sys.argv) > 2 else (0, 1)))
