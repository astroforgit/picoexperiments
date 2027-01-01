#!/usr/bin/env python3
"""The endless waves (chosen on the title) and the beat: only walls of waves come, the autopilot gets through them, every
wall comes on the beat of the music or half of it, also after a pause; the lines flash.   test_waves.py SECONDS OUT.png"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from look import game
a = game(); L, r = a.L, a.mem.ram
word = lambda n: r[L[n]] | r[L[n] + 1] << 8


def tap(frames=8, **k):
    a.set_input(**k); a.run_frames(frames); a.set_input(); a.run_frames(12)


a.run_frames(300)
for _ in range(7): tap(stick=7)
assert r[L['PRACTICE']] == 6, r[L['PRACTICE']]
a.screenshot(None, 2).save(sys.argv[2])
a.set_input(trig=1); a.run_frames(8); a.set_input()
assert r[L['MODE']] == 1
r[L['DEMO']] = 1
last, seen, ticks, flash = r[L['RUN_IDX']], [], [], 0
for f in range(int(sys.argv[1]) * 50):
    a.run_frames(1)
    assert r[L['MODE']] == 1, f'crash at {last} after {f} frames'
    n = r[L['RUN_IDX']]
    flash += r[L['FLASHQ']] > 0
    if n != last:
        assert r[L['RT_THEME'] + last] == 8, last
        now = []                    # (a single look may fall into the middle of a step)
        for _ in range(3):
            now.append(word('TICKS') - r[L['RT_TICKS'] + n] + r[L['RUN_LEFT']]); a.run_frames(1); flash += r[L['FLASHQ']] > 0
        seen.append(last); ticks.append(sorted(now)[1]); last = n
off = [(n, t) for n, t in zip(seen, ticks) if t % 10]
print(f'{len(seen)} walls, obstacles {seen[0]}-{max(seen)}, {len(set(seen))} different; off the beat: {off}; pictures with a flash {flash}')
gaps = [b - c for c, b in zip(ticks, ticks[1:])]
print('ticks between walls:', gaps)
assert not off and flash > len(seen)
def lag():                          # a pattern is 64 rows of 5 ticks; the pictures take the ticks in twos and threes
    v = []
    for _ in range(60):
        a.run_frames(1); v.append((word('TICKS') - 5 * r[L['MUS_ROW']] + 160) % 320 - 160)
    return sum(v) / 60


r[L['NOHIT']] = 1
before = lag()
# a pause: the music waits with the game
key = lambda c, n: (setattr(a, 'skstat', 0xfb), setattr(a, 'kbcode', c), a.run_frames(6), setattr(a, 'skstat', 0xff), a.run_frames(n))
music = lambda: bytes(r[L['MUS_STATE']:L['MUS_STATE'] + 16]) if 'MUS_STATE' in L else None
key(0x0a, 20); assert r[L['MODE']] == 2
t, m = word('TICKS'), bytes(r[L['MUS_MUTE'] - 40:L['MUS_MUTE'] + 40])
a.run_frames(100)
assert t == word('TICKS') and m == bytes(r[L['MUS_MUTE'] - 40:L['MUS_MUTE'] + 40]), 'the music went on in the pause'
key(0x0a, 20); assert r[L['MODE']] == 1
for _ in range(6):
    key(0x0a, 25); assert r[L['MODE']] == 2
    key(0x0a, 20); assert r[L['MODE']] == 1
after = lag()
print(f'music and walls: {before:.1f} ticks apart, {after:.1f} after seven pauses')
assert abs(before) < 8 and abs(after - before) < 2
print('waves ok')
