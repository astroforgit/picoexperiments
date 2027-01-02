#!/usr/bin/env python3
"""Where the time goes: samples of the program counter at the end of every TV
frame while a bot fights. profile.py [mission section [frames]]"""
import sys
from collections import Counter
from bot import Bot
from a8 import ROOT, labels
import build

ms, sc = (int(v) for v in sys.argv[1:3]) if len(sys.argv) > 2 else (0, 0)
n = int(sys.argv[3]) if len(sys.argv) > 3 else 1500
a = Bot(ntsc='--ntsc' in sys.argv)
a.start(ms, sc)
a.fight(120)
B, spot, where = build.B, Counter(), Counter()
d0, s0, t0 = a['drawn'], a['slips'], a[0x502]
drawn = slips = ticks = 0


def name(bank):
    for k, v in sorted(B.items(), key=lambda e: -e[1]):
        if bank >= v:
            return k
    return '?'


def each(a):
    global drawn, slips, ticks, d0, s0, t0
    drawn, d0 = drawn + (a['drawn'] - d0 & 255), a['drawn']
    slips, s0 = slips + (a['slips'] - s0 & 255), a['slips']
    ticks, t0 = ticks + (a[0x502] - t0 & 255), a[0x502]
    pc = a.pc
    m = name(a['hwb']) if 0xA000 <= pc < 0xC000 else 'bank7' if pc >= 0xC000 else 'prg6' if pc >= 0x8000 else 'reloc' if pc >= 0x3000 and pc < 0x3870 else 'ram'
    where[m] += 1
    spot[m, pc & 0xFFF0] += 1


a.fight(n, each)
rate = 60 if '--ntsc' in sys.argv else 50
print(f'level {ms}-{sc} now {a[0x3D]}-{a[0x3E]}: {drawn * rate / n:.1f} pictures a second, {ticks * rate / n:.1f} ticks, {slips} lost')
print(', '.join(f'{k} {100 * v / n:.0f}%' for k, v in where.most_common()))
for (m, pc), v in spot.most_common(44 if '-v' in sys.argv else 0):
    print(f'  {m} {pc:04x} {100 * v / n:.1f}%')
a.shot('/tmp/claude-1000/s/008761778621/scratchpad/prof.png' if 0 else ROOT / 'gen/profile.png')
