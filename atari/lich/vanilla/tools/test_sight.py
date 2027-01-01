#!/usr/bin/env python3
"""What the hero sees must be what the routine of the VBXE version (update_fog_slow) finds: both
start from the same memory, all over the floor.

    python3 tools/test_sight.py FLOOR
"""
import random
import sys
import time
import a8

floor = int(sys.argv[1])
a = a8.Atari()
a.start(floor)
random.seed(floor)
if floor > 1:
    a['pl_depth'], a['next_btn'] = floor, 255
    a.call('MAKE_NEW_LEVEL')
    a.run(30)
    a.close()
p, fog, tmap = a['pl'], a.at('fog'), a.at('tmap')
spots = [(x, y) for y in range(32) for x in range(128) if a[tmap + y * 128 + x] in (1, 2, 16, 17)]
old = a['e_tx', p], a['e_ty', p]
end, n = time.time() + 30, 0
while time.time() < end:
    x, y = random.choice(spots)
    a['e_tx', p], a['e_ty', p] = x, y
    before = bytes(random.choice((0, 1, 2)) for _ in range(4096))
    got = []
    for name in ('UPDATE_FOG', 'UPDATE_FOG_SLOW'):
        for i, v in enumerate(before):
            a[fog + i] = v
        a.call(name)
        got.append(bytes(a[fog + i] for i in range(4096)))
    diff = [(i % 128 - x, i // 128 - y, u, v) for i, (u, v) in enumerate(zip(*got)) if u != v]
    assert not diff, (floor, (x, y), diff[:8])
    n += 1
print('PASS sight floor', floor, n, 'places of', len(spots))
