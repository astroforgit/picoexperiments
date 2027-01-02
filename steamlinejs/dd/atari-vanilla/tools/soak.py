#!/usr/bin/env python3
"""A bot fights for a while in the real emulator: no crash, the game goes on.
soak.py MISSION SECTION [FRAMES [SEED]] [--ntsc] [--mortal]
Without --mortal the bot's energy is filled up in every frame."""
import sys
from a8 import ROOT, crash, sheet
from bot import Bot

arg = [int(v) for v in sys.argv[1:] if v[0] != '-']
ms, sc, n, seed = arg + [0, 0, 3000, 1][len(arg):]
a = Bot(seed, ntsc='--ntsc' in sys.argv)
a.energy = '--mortal' not in sys.argv
ims, seen, odd = [], [], set()
drawn = lost = d0 = s0 = 0


d_old, absent, shown = [0], [0] * 8, [0] * 8


def figures(a):
    """Is every figure that stands in the picture also in the sprite table?
    ($40 in $4A: weapons and boxes. Who carries one is drawn with it.)"""
    if not a.playing():
        return
    sprites = {a[0xE00 + i] >> 5 for i in range(4, 256, 4) if a[0xE00 + i] != 4 and a[0x200 + i] < 0xE8}
    for k in range(8):
        pos = lambda lo, hi: a[lo + k] | a[hi + k] << 8
        x = pos(0x5A, 0x62) - (a[0xDB] | a[0xDC] << 8)
        y = pos(0x72, 0x7A) + pos(0x8A, 0x92) - (a[0xDD] | a[0xDE] << 8)
        if a[0x4A + k] & 0xC0 == 0x80 and a[0xA2 + k] & 0x7F != 0x7F and 20 < (x & 0xFFFF) < 230 and 60 < (y & 0xFFFF) < 180:
            shown[k] += 1
            absent[k] += k not in sprites


def each(a):
    global drawn, lost, d0, s0
    drawn, d0 = drawn + (a['drawn'] - d0 & 255), a['drawn']
    lost, s0 = lost + (a['slips'] - s0 & 255), a['slips']
    place = a[0x3D], a[0x3E]
    if seen[-1:] != [place]:
        seen.append(place)
    if a['drawn'] != d_old[0]:
        d_old[0] = a['drawn']
        figures(a)
    odd.update((k, a[0x3A8 + k] & 127) for k in range(8) if a[0x3A8 + k] & 127 > 9)


try:
    a.start(ms, sc)
    begin = a.frame
    d0, s0 = a['drawn'], a['slips']
    for k in range(9):
        a.fight(n // 9, each)
        ims.append(a.shot())
    text = 'fine' if sum(absent) * 20 <= sum(shown) else f'FIGURES MISSING: {absent} of {shown}'
except RuntimeError as e:
    text = f'{e}\n  {crash(a)}'
    ims.append(a.shot())
n = max(1, a.frame - begin) if 'begin' in globals() else 1
sheet(ims, 3, ROOT / f'gen/soak-{ms}{sc}-{seed}.png')
print(f'level {ms}-{sc} seed {seed}: {text}; {drawn * (60 if a["ntsc"] else 50) / n:.1f} pictures a second, {lost} ticks lost, places {seen}, odd states {sorted(odd)}, figures absent {sum(absent)} of {sum(shown)}')
