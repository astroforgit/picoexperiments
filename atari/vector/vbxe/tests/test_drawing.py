#!/usr/bin/env python3
"""Is the way through where it is drawn?  Flies itself through the course and looks at the picture just before each
obstacle: where the ship flies through, no near obstacle may be drawn; the walls of waves are closed in the middle.   test_drawing.py FIRST COUNT"""
import sys
from pathlib import Path
import numpy as np
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from look import game, start
first, count = int(sys.argv[1]), int(sys.argv[2])
a = start(game(), 0, nohit=1); L, r = a.L, a.mem.ram
r[L['MARKSW']] = 0
kinds = 'fan rim wall swing iris teeth split slalom maze pulse wide arch debris hole claw trio duo half quad star block meteors'.split()
r[L['RUN_IDX']] = first; r[L['DEMO']] = 1
a.run_frames(260)
seen, bad, done, sizes = {}, [], set(), []
yy, xx = np.mgrid[:200, :256]
while len(done) < count:
    a.run_frames(1)
    n = r[L['RUN_IDX']]
    if n in done or r[L['RUN_LEFT'] + 1] or r[L['RUN_LEFT']] > 9 or r[L['FLIP']]:
        continue
    kind = kinds[r[L['RT_KIND'] + n]]
    if kind == 'block' and r[L['RUN_LEFT']] > 4: continue       # the ship may be on its way around it until the end
    done.add(n)
    pic = a.vram[0x10000 * (1 - r[L['BUFFER']]):][:200 * 256].reshape(200, 256)
    near = (pic & 0xc0) == 0x40
    if near.sum() < 300: continue
    d = np.hypot(xx - 128, yy - 100); ring = near & (d < 105)
    R = d[ring].max()
    th = np.arctan2(-(xx - 128), yy - 100)                       # 0 = below, as the ship
    def part(lo, hi, c, w): return near[(d > lo * R) & (d < hi * R) & (np.abs((th - c + np.pi) % (2 * np.pi) - np.pi) < w)]
    here = part(.72, .9, 0, .09).mean()
    seen.setdefault(kind, []).append(round(float(here), 2))
    if kind in ('claw', 'trio', 'duo', 'half', 'quad', 'star', 'block'):                          # the bend of the tunnel may still move the wall aside
        x, y, R_ = (int(a.vram[0x7e000 + L[k] - 0x9000 + L['D_NEAR']]) for k in ('PD_X', 'PD_Y', 'PD_R'))   # the closed middle
        full = near | (pic >= 0x94) & (pic <= 0x97)
        solid = max(full[np.hypot(xx - x - i, yy - y - j) < .8 * R_].mean()      # (perhaps of the next picture already: a few pixels beside it)
                    for i in range(-5, 4, 2) for j in range(-4, 5, 2))
        sizes.append(R_)
        if R_ < 12 or solid < .95: bad.append((n, kind, 'open in the middle'))
    if kind != 'hole' and here > .6: bad.append((n, kind, round(float(here), 2)))
print({k: len(v) for k, v in seen.items()}, 'hub', min(sizes, default=0), 'to', max(sizes, default=0), 'wrong:', bad)
sys.exit(bool(bad))
