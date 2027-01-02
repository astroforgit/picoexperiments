#!/usr/bin/env python3
"""It flies itself with real collisions: no crash, nothing written where it does not belong, pictures a second.   test_flight.py OBSTACLE FRAMES [easy]"""
import importlib.util
import sys
from pathlib import Path
spec = importlib.util.spec_from_file_location('kprofile', Path(__file__).resolve().parents[1] / 'tools/profile.py')
P = importlib.util.module_from_spec(spec)
spec.loader.exec_module(P)
first, frames = int(sys.argv[1]), int(sys.argv[2])
a, r, L = P.machine()
# ($278 and $284: this emulator puts the joystick there)
keep = lambda: [bytes(r[0x2000:L['LOW_END']]), bytes(r[L['COL']:L['COL'] + 1920]), bytes(r[0x1800:0x2000]), bytes(r[0xc00:0x1000]),
                bytes(r[0x4000 + 256 * y + x] for y in range(96) for x in range(96, 256)),
                bytes(0 if i in (0x278, 0x284) else r[i] for i in range(0x200, 0x340)), bytes(r[0x400:0x540]), bytes(r[0x1000:0x12c0])]
before = keep()
# outside of the porthole nothing changes either
far = [(y, x) for y in range(96) for x in range(32) if min((4 * x + i - 64) ** 2 for i in range(4)) + (y - 48) ** 2 > 50 ** 2]
corner = lambda: bytes(r[0x4000 + 256 * y + x + b] for y, x in far for b in (0, 32, 64))
stars = corner()
r[L['NOHIT']] = 1
r[L['RUN_IDX']] = first
pics = lambda: r[L['PICS']] + 256 * r[L['PICS'] + 1]
start = r[L['RUN_IDX']]
while r[L['RUN_IDX']] == start:                             # the first one comes before its time
    a.run_frames(5)
r[L['NOHIT']] = 0
p, slow, last, seen = pics(), 0, 0, set()
for f in range(frames // 50):
    q = pics()
    a.run_frames(50)
    slow = max(slow, 50 - (pics() - q))
    seen.add(r[L['RUN_IDX']])
    assert r[L['MODE']] == 1, f'crash at obstacle {r[L["RUN_IDX"]]}, kind {a.rom[8192 + L["RT_KIND"] - 0xa000 + r[L["RUN_IDX"]]]}'
for i, (x, y) in enumerate(zip(before, keep())):
    assert x == y, f'memory {i} was changed'
assert stars == corner(), 'drawn outside of the porthole'
n = pics() - p
print(f'from {first}: {n} pictures, {50 * n / (frames // 50 * 50):.1f} a second, worst second {50 - slow}, up to obstacle {max(seen)}, late {r[L["LATE"]]}')
