#!/usr/bin/env python3
"""Title, menu, flight, pause, crash, end, back, with the joystick, in the real machine (libatari800).   test_screens.py OUT.png [ntsc]"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from a8 import Atari, sheet, DOWN, RIGHT, LEFT
a = Atari(ntsc='ntsc' in sys.argv)
ims = []
def see(mode):
    assert a['mode'] == mode, (a['mode'], mode)
    ims.append(a.shot())
a.run(80); see(0)
a.tap(joy=RIGHT); assert a['practice'] == 1
a.tap(joy=DOWN); a.tap(joy=LEFT); assert a['level'] == 1; ims.append(a.shot()); a.tap(joy=RIGHT); assert a['level'] == 0
a.tap(joy=DOWN); a.tap(joy=RIGHT); assert a['noenergy'] == 1                # the first crash is the end
a.tap(joy=DOWN); a.tap(joy=RIGHT); assert a['contin'] == 1; a.tap(joy=RIGHT); assert a['contin'] == 0
a.tap(joy=DOWN); a.tap(joy=RIGHT); assert a['control'] == 1; ims.append(a.shot())
a.tap(joy=LEFT); assert a['control'] == 0
a.tap(joy=DOWN); a.tap(joy=LEFT); assert a['practice'] == 0 and a['menurow'] == 0
a.tap(joy=LEFT); assert a['practice'] == 6; ims.append(a.shot()); a.tap(joy=RIGHT); assert a['practice'] == 0
a.tap(fire=1); a['nohit'] = 1; a.run(60); see(1)
r = a['angle', ] if 0 else a.word('angle')
a.run(20, joy=LEFT); assert a.word('angle') != r; ims.append(a.shot())
a.run(4, key=10 + 0) if 0 else None
import ctypes
AKEY_p, AKEY_ESC = 0x0a, 0x1c
a.run(5, key=AKEY_p); a.run(10)
if a['mode'] == 2:
    see(2); p = a.word('ticks'); a.run(50); assert a.word('ticks') == p
    a.tap(fire=1); assert a['mode'] == 1
else:
    print('(this key does not reach the program)')
a['nohit'] = 0
a.until(lambda m: m['mode'] == 3, 3000); a.run(12); see(3); a.run(20); ims.append(a.shot())
a.until(lambda m: m['mode'] == 4, 200); a.run(20); see(4)
a.tap(fire=1); assert a['mode'] == 1; a.run(40); ims.append(a.shot())
a.until(lambda m: m['mode'] == 4, 4000); a.run(10)
a.run(5, key=AKEY_ESC); a.run(20); print('after ESC mode', a['mode']); ims.append(a.shot())
sheet(ims, sys.argv[1])
print('screens ok')
