#!/usr/bin/env python3
"""Long walls and the turning world.  Whoever turns into a long wall between its two ends crashes at once; whoever holds
the lane gets through; it is drawn as far as the ship.  The world turns both ways and never moves a wall.   test_rails.py"""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from look import game, start
rails = None
for turn in (0, 1):
    a = start(game(), 0, nohit=1); L, r = a.L, a.mem.ram
    r[L['MARKSW']] = 0
    r[0x800:0x8ff] = bytes(range(1, 256))
    flags = lambda n: r[L['RT_FLAGS'] + n]
    rails = [n for n in range(242) if flags(n) & 32]
    n = rails[0]
    assert flags(n) & 4 and n % 5, n
    while r[L['RUN_IDX']] != n: a.run_frames(1)
    left = lambda: r[L['RUN_LEFT']] + 256 * r[L['RUN_LEFT'] + 1]
    full = left()
    a.run_frames(6)
    pic = a.vram[0x10000 * (1 - r[L['BUFFER']]):][:200 * 256].reshape(200, 256)
    near = (pic & 0xc0) == 0x40
    assert near[100 - 72:100 - 40, 120:136].mean() > .9, 'the long wall does not reach the ship'      # opposite of the lane
    r[L['NOHIT']], r[L['DEMO']] = 0, 0
    if turn: a.set_input(stick=11)
    died = None
    for f in range(full + 2):
        a.run_frames(1)
        if r[L['MODE']] == 3: died = left(); break
        if r[L['RUN_IDX']] != n: break
    print('turning into it:' if turn else 'holding the lane:', f'crash {died} ticks before the end of {full}' if died else 'through')
    assert (died is not None and died > 4) if turn else died is None
a = start(game(), 0, nohit=1); L, r = a.L, a.mem.ram
v = set()
while r[L['RUN_IDX']] < 11: a.run_frames(5); v.add((r[L['SPINV']] + 128) % 256 - 128)
print(len(rails), 'long walls; speeds of the world', min(v), 'to', max(v))
assert min(v) == -120 and max(v) == 120
