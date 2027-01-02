#!/usr/bin/env python3
"""Where does the time of a picture go?  profile.py [OBSTACLE] [PICTURES]: cycles of every step of the main loop, and the
clocks of every blitter chain (a frame has 32760 cycles; the blitter gets about 235000 clocks in it)."""
import sys
import ctypes
from collections import defaultdict
from look import game, start
stage = int(sys.argv[1]) if len(sys.argv) > 1 else 0
count = int(sys.argv[2]) if len(sys.argv) > 2 else 60
a = start(game(), 0, nohit=1)
L, m, r = a.L, a.m, a.mem.ram
steps = 'LOOP PREPARE WIRES_BEGIN OBSTACLES WIRES_END BRICKS MARKS EXPLOSION SHIP STEP_ALL HUD THEME_STEP START_CHAIN WAIT_BLIT'.split()
spent, worst, blits = defaultdict(int), defaultdict(int), defaultdict(list)
# run from call to call: the main loop is a row of JSRs
loop = L['LOOP']
def until(pc):
    m.stop_pc = pc
    for _ in range(30):
        a.run_frames(1)
        if m.pc == pc:
            return
    raise SystemExit(f'never at ${pc:04x}')
r[L['RUN_IDX']] = stage; a.run_frames(100)
until(loop); m.stop_pc = -1
calls, p = [], loop
while p < L['STEP_ALL']:
    if r[p] == 0x20:
        t = r[p + 1] | r[p + 2] << 8
        name = [n for n in steps if L[n] == t]
        if name and name[0] != 'WAIT_BLIT': calls.append((p, name[0]))
    p += 1
    if r[p - 1] == 0x4c and r[p] | r[p + 1] << 8 == loop: break
ops = {p: n for p, n in calls}
m.stop_pc = -1
t0 = f0 = None
pics = 0; lengths = []
key = None
c_clock = m.blit_clocks
while pics < count:
    pc = m.pc
    if pc == loop and key != 'flip':
        if key: spent[key] += m.cycles - start_at; worst[key] = max(worst[key], m.cycles - start_at)
        if t0 is not None: lengths.append(m.cycles - t0); pics += 1
        t0 = m.cycles; key = 'flip'; start_at = m.cycles
    elif pc in ops:
        d = m.cycles - start_at
        spent[key] += d; worst[key] = max(worst[key], d)
        key, start_at = ops[pc], m.cycles
        if key == 'START_CHAIN': key = 'start %d' % m.x
        if key in ('start 0', 'start 3', 'start 6', 'start 9', 'start 12', 'WAIT_BLIT'):
            pass
    a.lib.run_to(ctypes.byref(m), loop, (ctypes.c_int * len(ops))(*ops), len(ops))
    if m.error: raise SystemExit(hex(m.error))
print('late: %d of %d' % (sum(l > 2.4 * 35568 for l in lengths), len(lengths)))
print('cycles a picture: mean %d worst %d' % (sum(lengths) / len(lengths), max(lengths)))
for k in spent: print('%-14s mean %6d worst %6d' % (k, spent[k] / count, worst[k]))
print('blitter clocks a picture: %d' % ((m.blit_clocks - c_clock) / count))
