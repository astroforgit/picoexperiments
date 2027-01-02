#!/usr/bin/env python3
"""The bar of energy, both levels: nobody steers, every crash takes one part, the last one is the end; fire starts
again, or if chosen goes on from there without a record, and down starts again; without the bar the first crash is the end.   test_energy.py OUT.png"""
import sys
from pathlib import Path
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from look import game
shots = []
for level, full in ((0, 4), (1, 6)):
    a = game(); L, r = a.L, a.mem.ram
    tap = lambda **k: (a.set_input(**k), a.run_frames(8), a.set_input(), a.run_frames(12))
    word = lambda n: r[L[n]] | r[L[n] + 1] << 8
    a.run_frames(240); r[L['LEVEL']] = level
    tap(trig=1); assert r[L['MODE']] == 1 and r[L['LEVNOW']] == level and r[L['ENERGY']] == full
    log, left = [], full
    while r[L['MODE']] == 1:
        a.run_frames(1)
        if r[L['ENERGY']] != left:
            assert r[L['ENERGY']] == left - 1, 'more than one part'
            left = r[L['ENERGY']]; log.append(a.frame)
            if left == full - 1: a.run_frames(30); shots.append(a.screenshot(None, 2))
        assert len(log) <= full and a.frame < 9000
    assert left == 0 and len(log) == full and min(y - x for x, y in zip(log, log[1:])) >= 58, log
    while r[L['MODE']] != 4: a.run_frames(1)
    a.run_frames(30); shots.append(a.screenshot(None, 2))
    best = lambda: bytes(r[L['RECORD.BESTS']:L['RECORD.BESTS'] + 16])
    want = bytearray(16); want[4 * level:4 * level + 2] = r[L['SECS']], r[L['MINS']]
    assert best() == want, best()
    tap(stick=13); assert r[L['MODE']] == 4, 'down must do nothing'
    tap(trig=1); assert r[L['MODE']] == 1 and r[L['RUN_IDX']] == 0 and r[L['SECS']] + r[L['MINS']] == 0, 'not chosen: from the start'
    r[L['CONTIN']] = 1
    while r[L['MODE']] != 4: a.run_frames(1); assert a.frame < 9000
    a.run_frames(30); want = bytearray(best()); shots.append(a.screenshot(None, 2))
    n, secs, rail = r[L['RUN_IDX']], r[L['SECS']], 0
    tap(trig=1); assert r[L['MODE']] == 1 and r[L['RUN_IDX']] == n and r[L['ENERGY']] == full and 80 < word('RUN_LEFT') < 120 and (r[L['SECS']] - secs) % 60 < 2
    a.run_frames(40); shots.append(a.screenshot(None, 2))
    while r[L['MODE']] != 4: a.run_frames(1); assert a.frame < 25000
    assert best() == want, 'a record of a flight that went on'
    a.run_frames(30); tap(stick=13); assert r[L['MODE']] == 1 and r[L['RUN_IDX']] == 0 and r[L['SECS']] + r[L['MINS']] == 0
    # inside of a long wall: it begins again at the one before.  A clean flight gives energy back
    r[L['NOENERGY']] = 1
    while r[L['MODE']] != 4: a.run_frames(1)
    assert r[L['ENERGY']] == full and r[L['RUN_IDX']] < 3, 'without the bar the first crash is the end'
    flags = r[L['RT_FLAGS']:L['RT_FLAGS'] + 242]; wall = next(i for i, f in enumerate(flags) if f & 32)
    r[L['RUN_IDX']] = wall; a.run_frames(30); tap(trig=1); assert r[L['RUN_IDX']] == wall - 1
    r[L['NOENERGY']] = 0; r[L['ENERGY']] = 2; r[L['DEMO']] = 1
    while r[L['ENERGY']] == 2: a.run_frames(1); assert a.frame < 40000 and r[L['MODE']] == 1
    assert r[L['ENERGY']] == 3
    print(f'level {level}: {full} crashes with at least {min(y - x for x, y in zip(log, log[1:]))} frames between them, end at obstacle {n}')
w, h = shots[0].size
sheet = Image.new('RGB', (w * 4, h * 2))
for i, m in enumerate(shots): sheet.paste(m, (i % 4 * w, i // 4 * h))
sheet.save(sys.argv[1])
