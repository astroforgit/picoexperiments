#!/usr/bin/env python3
"""The bar of energy on both levels, in the real machine (libatari800): nobody steers; every crash takes one part, the last one is the end;
fire starts again, or if chosen goes on from there without a record, and down starts again.   test_energy.py OUT.png"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from a8 import Atari, sheet, DOWN
ims = []
for level, full in ((0, 4), (1, 6)):
    a = Atari(); a.run(80); a['level'] = level
    bests = lambda: [a['record.bests', i] for i in range(16)]
    a.tap(fire=1); assert a['mode'] == 1 and a['energy'] == full and a['levnow'] == (7 if level else 1)
    log = []
    for left in range(full - 1, -1, -1):
        a.until(lambda m: m['energy'] != left + 1, 3000); assert a['energy'] == left; log.append(a.frame)
        assert a['mode'] == (1 if left else 3)
        if left: a.run(3); ims.append(a.shot())
    gap = min(y - x for x, y in zip(log, log[1:])); assert gap >= 55, log
    a.until(lambda m: m['mode'] == 4, 100); a.run(10); ims.append(a.shot())
    want = [0] * 16; want[4 * level:4 * level + 2] = a['secs'], a['mins']; assert bests() == want, (bests(), want)
    a.tap(joy=DOWN); assert a['mode'] == 4; a.tap(fire=1); assert a['mode'] == 1 and a['run_idx'] == 0, 'not chosen: from the start'
    a['contin'] = 1; a.until(lambda m: m['mode'] == 4, 4000); a.run(10); want = bests(); ims.append(a.shot())
    n = a['run_idx']
    a.tap(fire=1); assert a['mode'] == 1 and a['run_idx'] == n and a['energy'] == full and 80 < a.word('run_left') < 120
    a.until(lambda m: m['mode'] == 4, 4000); assert bests() == want, 'a record of a flight that went on'
    a.run(10); a.tap(joy=DOWN); assert a['mode'] == 1 and a['run_idx'] == 0 and a['secs'] + a['mins'] == 0
    a['demo'], a['energy'] = 1, 2
    a.until(lambda m: m['energy'] != 2, 3000); assert a['energy'] == 3 and a['mode'] == 1, 'clean flying gives energy back'
    print(f'level {level}: {full} crashes, at least {gap} frames between them, end at obstacle {n}')
sheet(ims, sys.argv[1])
