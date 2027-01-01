#!/usr/bin/env python3
"""The game is frozen at many moments, walking, scrolling and with windows: the picture must stand
still then.  A display interrupt that is late on some lines shows here.

    python3 tools/test_steady.py FLOOR [--ntsc] [PICTURE.png]
"""
import random
import sys
import a8

floor, ntsc = int(sys.argv[1]), '--ntsc' in sys.argv
out = next((x for x in sys.argv[2:] if x.endswith('.png')), None)
a = a8.Atari(ntsc=ntsc)
random.seed(floor)
loop = a.lab['main_loop']
bad, kinds, ims = [], {}, []


def still(what):
    """The main loop waits (the interrupts go on) while four pictures are compared."""
    keep = [a[loop + i] for i in range(3)]
    for i, b in enumerate((0x4c, loop & 255, loop >> 8)):
        a[loop + i] = b
    a.until(lambda m: m.waits() and not m['commit_req'], 60)
    a.run(2)
    first = a.shot()
    for _ in range(3):
        a.run(1)
        if a.shot().tobytes() != first.tobytes():
            bad.append((what, a.frame, a['fx'], a['fy']))
            break
    kinds[what] = kinds.get(what, 0) + 1
    if what == 'scroll' and len(ims) < 12:
        ims.append(first)
    for i, b in enumerate(keep):
        a[loop + i] = b


a.start(floor)
still('floor')
if floor > 1:
    a['pl_depth'], a['next_btn'] = floor, 255
    a.call('MAKE_NEW_LEVEL')
    a.run(30)
    a.close()
for n in range(70):
    a['e_hp', a['pl']] = 90
    if n % 6 == 0:
        way = random.choice((1, 2, 4, 8))           # (some steps in one direction, or the camera rests)
    a.run(random.randint(1, 9), way)
    still('window' if a['modal_top'] < 128 else 'scroll' if a['fx'] or a['fy'] else 'rest')
    if n % 10 == 9:
        a.close()
        a.run(20)
        a.tap(fire=1)
        a.run(10)
        still('window')
        a.close()
print('FAIL' if bad else 'PASS', 'floor', floor, 'NTSC' if ntsc else 'PAL', kinds, bad[:6])
if out and ims:
    a8.sheet(ims, 4, out)
sys.exit(bool(bad))
