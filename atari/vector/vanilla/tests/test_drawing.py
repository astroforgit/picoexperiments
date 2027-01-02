#!/usr/bin/env python3
"""Is the way through where it is drawn?   test_drawing.py SEED COUNT [easy]
Random places of the ship at the moment when an obstacle is reached: the rules (crossing) and the glass in the picture at the nose of the
ship must agree, except near an edge (the ship is wider than a point).  Nothing may be written outside of the pictures."""
import random
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import importlib.util
spec = importlib.util.spec_from_file_location('kprofile', Path(__file__).resolve().parents[1] / 'tools/profile.py')
P = importlib.util.module_from_spec(spec)
spec.loader.exec_module(P)
seed, count = int(sys.argv[1]), int(sys.argv[2])
rnd = random.Random(seed)
a, r, L = P.machine()
r[L['NMIEN']] = 0                                           # only the calls below
r[L['NOHIT']] = 1
word = lambda n, v: r.__setitem__(slice(L[n], L[n] + 2), bytes((v & 255, v >> 8 & 255)))
code = bytes(r[0x2000:L['LOW_END']]), bytes(r[0xc000:0xd000]), bytes(r[0xd800:0x10000])
gaps = bytes(r[0x4000 + 256 * y + x] for y in range(96) for x in range(96, 256))
# only the nearest obstacle
i = bytes(r[L['OBSTACLES']:L['OBSTACLE']]).index(b'\xc9\x02\xf0') + L['OBSTACLES']
r[i + 1] = 1
code = bytes(r[0x2000:L['LOW_END']]), bytes(r[0xc000:0xd000]), bytes(r[0xd800:0x10000])
steps = L['STEPS']
wrong, seen, hits, near = [], 0, 0, 0
while seen < count:
    n = rnd.randrange(1, 242)
    kind = r[L['RT_KIND'] + n] if r[L['RT_KIND'] + n] else a.rom[8192 + L['RT_KIND'] - 0xa000 + n]
    if kind == 21:
        continue
    seen += 1
    r[L['RUN_IDX']] = n
    for k in ('RUN_LEFT', 'RUN_TURN', 'RUN_DIST'):
        word(k, 0)
    r[L['RUN_REM']] = r[L['RUN_REM'] + 1] = r[L['RUN_REM'] + 2] = 0
    def place(angle, rk):
        word('ANGLE', angle); r[L['RK']] = rk
        a.call(L['CROSSING'])
        return a.m.p & 1
    angle, rk = rnd.randrange(65536), rnd.randrange(0, steps + 1)
    hit = place(angle, rk)
    a.call(L['BENDS']); a.call(L['CLEAR']); a.call(L['OBSTACLES'])
    if any(place(angle + da & 65535, min(steps, max(0, rk + dr))) != hit for da in (-1700, 0, 1700) for dr in (-7, 0, 7)):
        near += 1
        continue
    y = 48 + round(38 * .92 * rk / steps)
    low = (0, 32, 64)[r[L['BUFFER']]]
    glass = sum(r[0x4000 + 256 * (y + dy) + low + 16] >> 6 == 3 for dy in (-1, 0, 1, 2))
    edge = sum(r[0x4000 + 256 * (y + dy) + low + 16] >> 6 == 2 for dy in (-1, 0, 1, 2))
    hits += hit
    if (glass >= 2) != bool(hit) and not edge:
        wrong.append((n, kind, angle, rk, hit, glass))
assert code == (bytes(r[0x2000:L['LOW_END']]), bytes(r[0xc000:0xd000]), bytes(r[0xd800:0x10000])), 'the program was overwritten'
assert gaps == bytes(r[0x4000 + 256 * y + x] for y in range(96) for x in range(96, 256)), 'a table was overwritten'
print(f'{seen} places, {near} near an edge, {hits} hits, wrong: {wrong[:12]} {len(wrong)}')
through = [w for w in wrong if not w[4]]                    # glass that does not stop the ship: never
sys.exit(bool(through) or len(wrong) > .02 * seen)        # the others: a wing touches the edge of a hole, the nose is free
