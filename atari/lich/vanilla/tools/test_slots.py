#!/usr/bin/env python3
"""A random walk: no two different pictures of a field may have the same key (a monster would look
like a door), every field shows what its key says, and hardly ever is there no slot.

    python3 tools/test_slots.py SEED [FLOOR]
"""
import ctypes as C
import random
import sys
import time
import a8

seed, floor = int(sys.argv[1]), int((sys.argv[2:] or ['1'])[0])
a = a8.Atari()
a.start(seed)
random.seed(seed)
if floor > 1:
    a['pl_depth'], a['next_btn'] = floor, 255
    a.call('MAKE_NEW_LEVEL')
    a.run(30)
    a.close()
p, pc = a['pl'], C.c_ushort.in_dll(a.lib, 'CPU_regPC')
waits = [*range(a.lab['main_loop'], a.lab['main_loop'] + 4), *range(a.lab['level_draw'], a.lab['level_draw'] + 5)]
known, seen, lost, drawings, before, tick, way, n = {}, -1, 0, 0, a['lost'], a['tick'], 1, 0
whole, end = None, time.time() + 30
while time.time() < end:
    if n % 25 == 0:
        way = random.choice((1, 2, 4, 8))
    n += 1
    a['e_hp', p] = 90
    a.run(1, way if n % 25 < 18 else 0)
    drawings += a['tick'] - tick & 255
    gone = a['lost'] - before & 255
    lost, before, tick = lost + gone, a['lost'], a['tick']
    if a['modal_top'] < 128 or a['vmode']:
        a.close()
        before, tick = a['lost'], a['tick']
        continue
    if pc.value not in waits or tick == seen:
        continue
    seen = tick
    gone = (a['lost'], a['lost_dim']) != whole          # (a drawing takes several frames)
    whole = a['lost'], a['lost_dim']
    for i in range(a['ov_n']):
        what, k = [], a['ov_fst', i]
        while k < 128:
            what.append(tuple(a[f, k] for f in ('pc_b', 'pc_i', 'pc_dx', 'pc_dy', 'pc_f')))
            k = a['pc_nx', k]
        key = tuple(a[f'ov_k{q}', i] for q in range(4)) + (a['ov_bg', i],)
        if known.setdefault(key, what) != what:
            sys.exit(f'FAIL seed {seed} floor {floor}: one key for {known[key]} and {what}')
        slot = a['hint', a['ov_cell', i]]
        if not gone and tuple(a[f'sl_k{q}', slot] for q in range(4)) + (a['sl_kb', slot],) != key:
            sys.exit(f'FAIL seed {seed} floor {floor} frame {a.frame}: a field shows something else')
assert lost < drawings * .03, (floor, lost, drawings)
print('PASS slots seed', seed, 'floor', floor, 'pictures', len(known), 'drawings', drawings, 'without a slot', lost)
