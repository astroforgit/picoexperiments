#!/usr/bin/env python3
"""Blitter clocks of the last picture by layer, read from the chains in video memory.  clocks.py [STAGE] [FRAME]"""
import re
import sys
from collections import OrderedDict
from look import game, start, ROOT
import gen


def cost(b):
    w, h, mode = (b[12] | (b[13] & 1) << 8) + 1, b[14] + 1, b[20] & 7
    return 21, w * h * ((1 if b[15] else 0) + (1 if mode < 2 else 2))


def layers(a):
    """name -> [blocks, clocks for the blocks themselves, clocks for their bytes]"""
    out = OrderedDict()
    for name, at in (('A', a.L['CHAIN_A']), ('C', a.L['CHAIN_C']), ('B2', a.L['CHAIN_B2'])):
        last = None
        while True:
            b = a.vram[at:at + 21].tolist()
            dst = b[6] | b[7] << 8 | (b[8] & 7) << 16
            kind = 'build' if dst >= 0x20000 else 'draw'
            f, p = cost(b)
            e = out.setdefault(f'{name} {kind}' + (' mode%d' % (b[20] & 7) if kind == 'draw' else ''), [0, 0, 0])
            e[0] += 1; e[1] += f; e[2] += p
            at += 21
            if not b[20] & 8:
                break
    return out


if __name__ == '__main__':
    a = start(game(), int(sys.argv[1]) if len(sys.argv) > 1 else 0)
    a.run_frames(int(sys.argv[2]) if len(sys.argv) > 2 else 200)
    total = 0
    for k, (n, f, p) in layers(a).items():
        print(f'{k:16} blocks {n:5}  fetch {f:7}  bytes {p:7}')
        total += f + p
    print('total', total)
    r = a.vram[0x7e000 + a.L['PA_R'] - 0x9000:][:18]
    print('radii', r.tolist())
