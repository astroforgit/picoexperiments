#!/usr/bin/env python3
"""The 6502 model walks on through a section and stops at illegal opcodes and
at reads the cartridge cannot serve. walk.py MISSION SECTION [TICKS]"""
import sys
from collections import deque
from cycles import machine

ms, sc, n = [int(v) for v in sys.argv[1:]] + [0, 0, 700][len(sys.argv) - 1:]
a, c, m, L, tick = machine(ms, sc, 30)
k = 0
places = set()
way = deque(maxlen=40)
while k < n:
    if not way or c.pc - way[-1][0] not in (1, 2, 3):
        way.append((c.pc, m.bank))
    try:
        new = tick()
    except AssertionError as e:
        print(f'level {ms}-{sc} tick {k}: {e}; object {m[0x49]}, state {bytes(m[0x3A8:0x3B0]).hex()}, sets {bytes(m[0x9A:0xA2]).hex()}, $25 {m[0x25] | m[0x26] << 8:04x}')
        print(' '.join(f'{b}:{p:04x}' for p, b in way))
        sys.exit(1)
    if new:
        k += 1
        places.add((m[L['r_top']], m[L['r_wc']]))
        m[L['nes_buttons']] = (1, 9, 5, 1)[k // 60 % 4] if k % 300 < 250 else 0x81
print(f'level {ms}-{sc}: {n} ticks, {len(places)} places of the picture, no wrong read')
