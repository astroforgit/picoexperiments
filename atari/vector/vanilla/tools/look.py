#!/usr/bin/env python3
"""look.py [OBSTACLE] [FRAMES BETWEEN]: title and a flight that flies itself -> shots/look.png; pictures a second"""
import sys
from a8 import Atari, sheet
a = Atari()
a.run(60)
ims = [a.shot()]
a.fly(int(sys.argv[1]) if len(sys.argv) > 1 else 0)
step, p, f = int(sys.argv[2]) if len(sys.argv) > 2 else 40, a.word('pics'), a.frame
for _ in range(11):
    a.run(step)
    ims.append(a.shot())
print('pictures a second %.1f' % (50 * (a.word('pics') - p) / (a.frame - f)), 'obstacle', a['run_idx'], 'mode', a['mode'])
sheet(ims, 'shots/look.png')
