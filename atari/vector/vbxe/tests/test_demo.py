#!/usr/bin/env python3
"""kosmotronik-demo.xex: starts by itself, flies without a crash, also through the middle; fire gives a game to the player,
after whose end the title and the next flight come by themselves.   test_demo.py SECONDS"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from look import game
a = game(name='kosmotronik-demo'); L, r = a.L, a.mem.ram


def until(what, mode, frames):
    for f in range(frames):
        a.run_frames(1)
        if r[L['MODE']] == mode: return f
    sys.exit(f'{what}: not in {frames} frames')


f = until('the first flight', 1, 900); a.run_frames(2)
assert r[L['DEMO']] == 1 and r[L['NOHIT']] == 0
full = r[L['ENERGY']]
low, seen = 48, set()
for i in range(int(sys.argv[1]) * 50):
    a.run_frames(1)
    assert r[L['MODE']] == 1, f'crash at {r[L["RUN_IDX"]]} after {i / 50:.0f} s'
    assert r[L['ENERGY']] == full, f'it touched {r[L["RUN_IDX"]]}'
    low = min(low, r[L['RK']]); seen.add(r[L['RUN_IDX']])
assert low < 20, low
a.set_input(trig=1); a.run_frames(8); a.set_input()
assert r[L['MODE']] == 1 and r[L['DEMO']] == 0 and r[L['RUN_IDX']] < 2, 'fire: a game of the player'
until('the end of a game without a pilot', 4, 3000)
until('the title', 0, 700)
until('the next flight', 1, 700); a.run_frames(2)
assert r[L['DEMO']] == 1
print(f'demo ok: starts after {f} frames, {len(seen)} obstacles without a crash, nearest to the middle {low} of 48')
