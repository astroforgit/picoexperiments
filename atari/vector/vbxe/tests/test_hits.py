#!/usr/bin/env python3
"""The 6502 and the JavaScript of the prototype must agree when the ship hits an obstacle.  test_hits.py SEED COUNT [easy]"""
import json, os, subprocess, sys
from collections import Counter
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from look import game
seed, count, easy = sys.argv[1], sys.argv[2], 'easy' in sys.argv
cases = json.loads(subprocess.run(['node', str(ROOT / 'tests/hits.cjs'), seed, count], capture_output=True, text=True, check=True, env={**os.environ, 'LEVEL': 'easy' if easy else 'medium'}).stdout)
a = game(); a.run_frames(240)
r, L = a.mem.ram, a.L
kinds = 'fan rim wall swing iris teeth split slalom maze pulse wide arch debris hole claw trio duo half quad star block meteors'.split()
r[0xd40e] = 0
r[L['LEVEL']] = easy; a.m.in_vbi = 1; a.call(L['COURSE_SET']); assert r[L['LEVNOW']] == easy
bad, soft, seen = [], 0, Counter()
r[L['RUN_TURN']] = r[L['RUN_TURN'] + 1] = 0
# a small program in page 4: call the test, keep the carry
r[0x0400:0x0408] = bytes([0x20, L['CROSSING'] & 255, L['CROSSING'] >> 8, 0xa9, 0, 0x2a, 0x85, 0xa0]); r[0x0408] = 0x60
a.m.in_vbi = 1                          # no interrupts of the game in between
for n, k, a16, want, near in cases:
    r[L['RUN_IDX']], r[L['RK']] = n, k
    r[L['ANGLE']], r[L['ANGLE'] + 1] = a16 & 255, a16 >> 8
    a.call(0x0400)
    got, kind = r[0xa0], kinds[r[L['RT_KIND'] + n]]
    seen[kind, want] += 1
    if got != want:
        if near: soft += 1
        else: bad.append((n, kind, k, a16, want))
print(f'{len(cases)} states, {len(bad)} wrong, {soft} differ within a degree or half a step of an edge')
print('hits/free by kind:', ', '.join(f'{k} {seen[k, 1]}/{seen[k, 0]}' for k in kinds))
for b in bad[:12]: print('  ', b)
sys.exit(len(bad) > len(cases) * .002 or soft > len(cases) * .01)
