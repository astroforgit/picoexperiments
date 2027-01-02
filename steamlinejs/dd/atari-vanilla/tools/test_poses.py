#!/usr/bin/env python3
"""Does every blow get into a picture? The hero punches or kicks again and again;
poses that last 3 ticks or more must be drawn. test_poses.py fire|shift [SEED]"""
import sys
from collections import defaultdict
from bot import Bot

key, seed = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 1
a = Bot(seed=seed)
a.start(0, 0)
shown, drawn, runs = a.lab['shown_p'], a['drawn'], []
for f in range(1100):
    a.run(1, joy=0, **{key: f % (37 + seed) < 3})
    p = a[0xA2] & 0x7F
    if not runs or p != runs[-1][0]:
        runs.append([p, f, f, 0])
    runs[-1][2] = f
    if a['drawn'] != drawn:
        drawn = a['drawn']
        for r in runs[-4:]:
            r[3] |= r[0] == a[shown] & 0x7F
count = defaultdict(lambda: [0, 0])
for p, first, last, ok in runs[:-1]:
    if last - first >= 2:
        count[p][0] += 1
        count[p][1] += ok
print(key, seed, 'pose: times set/drawn', ', '.join(f'{p:02x}: {n}/{k}' for p, (n, k) in sorted(count.items())))
n, k = map(sum, zip(*count.values()))
sys.exit(0 if k >= n * .95 else f'{n - k} of {n} poses never drawn')
