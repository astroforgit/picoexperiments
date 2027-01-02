#!/usr/bin/env python3
"""A flight that flies itself: survives, draws no streaks, writes nowhere else, keeps its pace.
test_flight.py STAGE(0-5) FRAMES [ntsc] [easy] [idx=N: jump to this obstacle first]"""
import sys
from collections import Counter
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from look import game, start
stage, frames = int(sys.argv[1]), int(sys.argv[2])
a = start(game('ntsc' not in sys.argv), stage, level='easy' in sys.argv)
L, r, m = a.L, a.mem.ram, a.m
before = a.vram.copy()
code = bytes(r[L['ENGINE_INIT']:L['CODE_END']])
far = [x for x in sys.argv if x.startswith('idx=')]
if far:
    # it starts there: as if the flight had come this far
    n = int(far[0][4:])
    r[L['RUN_IDX']] = n
    r[L['NOHIT']] = 1
    a.run_frames(400)
    r[L['NOHIT']] = 0
gaps, last, frame0 = Counter(), None, a.frame
r[L['MARKSW']] = 1                      # the most work: with the marks
pics = lambda: r[L['PICS']] | r[L['PICS'] + 1] << 8
p0 = p = pics(); t = a.frame; wide = 0; seen = set()
while a.frame - frame0 < frames:
    a.run_frames(1)
    assert r[L['MODE']] == 1, f'crash at obstacle {r[L["RUN_IDX"]]}, frame {a.frame - frame0}'
    if pics() != p:
        gaps[a.frame - t] += 1
        p, t = pics(), a.frame
        seen.add(r[L['RUN_IDX']])
        pic = a.vram[0x10000 * (1 - r[L['BUFFER']]):][:200 * 256].reshape(200, 256)     # on the screen now
        near = np.maximum(((pic & 0xc0) == 0x40).sum(1), ((pic & 0xe0) == 0x20).sum(1))      # near and far obstacles
        if not r[L['FLIP']] and near.max() > 200:
            wide += 1
            if wide < 4: print('streak: obstacle', r[L['RUN_IDX']], 'line', int(near.argmax()), 'width', int(near.max()))
changed = np.flatnonzero(a.vram != before)
ok = np.zeros(len(before), bool)
for lo, hi in ((0, 0x20000), (0x3f000, 0x40000), (0x40000, 0x4fc01 + 0x100), (0x5f000, 0x60000), (L['V_HUD'], L['V_HUD'] + 0x1000),
               (L['CHAIN_A'], L['V_THEMES']), (0x7e000, 0x7e800), (0x7e900, 0x7ec02), (0x7f000, 0x80000)):
    ok[lo:hi] = True
stray = changed[~ok[changed]]
n = sum(gaps.values())
print(f'stage {stage + 1}: {n} pictures, frames for one: {dict(sorted(gaps.items()))}, obstacles {min(seen)}-{max(seen)}, '
      f'{100 * sum(v for k, v in gaps.items() if k > 2) / n:.1f} % late')
assert not wide, f'{wide} pictures with streaks'
assert not len(stray), [hex(x) for x in stray[:8]]
assert bytes(r[L['ENGINE_INIT']:L['ENGINE_INIT'] + 3000]) == code[:3000], 'the program was overwritten'
