#!/usr/bin/env python3
"""The menu of the title: stage, marks on and off, the four kinds of controls and what the stick then does.  test_controls.py OUT.png"""
import sys
from pathlib import Path
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from look import game
a = game(); L, r = a.L, a.mem.ram
UP, DOWN, LEFT, RIGHT = 14, 13, 11, 7
shots = []


def tap(frames=8, **k):
    a.set_input(**k); a.run_frames(frames); a.set_input(); a.run_frames(12)


word = lambda n: r[L[n]] | r[L[n] + 1] << 8
a.run_frames(300)
state = lambda: [r[L[n]] for n in ('MENUROW', 'PRACTICE', 'LEVEL', 'NOENERGY', 'CONTIN', 'CONTROL', 'MARKSW')]
at = lambda row, **k: [row] + [k.get(n, 0) for n in ('practice', 'level', 'noenergy', 'contin', 'control', 'marks')]
assert state() == at(0), state()                     # medium, with energy, no going on, the marks off at the start
for key, want in ((LEFT, at(0)), (RIGHT, at(0, practice=1)), (LEFT, at(0)), (DOWN, at(1)), (LEFT, at(1, level=1)), (RIGHT, at(1)),
                  (DOWN, at(2)), (RIGHT, at(2, noenergy=1)), (RIGHT, at(2)), (DOWN, at(3)), (RIGHT, at(3, contin=1)), (RIGHT, at(3)),
                  (UP, at(2)), (UP, at(1)), (UP, at(0)), (UP, at(5)), (RIGHT, at(5, marks=1))):
    tap(stick=key); assert state() == want, (key, state(), want)
shots.append(a.screenshot(None, 2))


def marks():                        # are they in the picture?  (the first four discs of chain C)
    tap(trig=1); assert r[L['MODE']] == 1
    r[L['NOHIT']] = 1; seen = False
    for _ in range(40):
        a.run_frames(3); seen |= bool(r[L['COMON']])
    shots.append(a.screenshot(None, 2))
    leave()
    return seen


def leave():                        # ESC: pause, then the title
    for _ in range(2):
        a.skstat, a.kbcode = 0xfb, 0x1c; a.run_frames(8); a.skstat = 0xff; a.run_frames(40)
    assert r[L['MODE']] == 0, r[L['MODE']]


assert marks(), 'marks on, but none drawn'
tap(stick=LEFT); assert state() == at(5), state()
assert not marks(), 'marks off, but drawn'
tap(stick=UP); assert state() == at(4), state()
tap(stick=LEFT); assert state() == at(4, control=3), state()
tap(stick=RIGHT); assert state() == at(4), state()
for c in range(4):
    assert r[L['CONTROL']] == c and r[L['MODE']] == 0
    shots.append(a.screenshot(None, 2))
    tap(trig=1); assert r[L['MODE']] == 1
    r[L['NOHIT']] = 1
    a0 = word('ANGLE'); tap(stick=LEFT); turn = (word('ANGLE') - a0 + 32768 & 65535) - 32768
    assert (turn > 0) == bool(c & 1) and abs(turn) > 2000, (c, turn)
    a0 = word('ANGLE'); tap(stick=RIGHT); turn = (word('ANGLE') - a0 + 32768 & 65535) - 32768
    assert (turn < 0) == bool(c & 1) and abs(turn) > 2000, (c, turn)
    r[L['RK']] = 24; tap(stick=UP); assert (r[L['RK']] > 24) == bool(c & 2) and r[L['RK']] != 24
    r[L['RK']] = 24; tap(stick=DOWN); assert (r[L['RK']] < 24) == bool(c & 2) and r[L['RK']] != 24
    leave()
    tap(stick=RIGHT)
w, h = max(i.width for i in shots), max(i.height for i in shots)
sheet = Image.new('RGB', (w * 2, h * 4))
for i, im in enumerate(shots):
    sheet.paste(im, (i % 2 * w, i // 2 * h))
sheet.save(sys.argv[1]); print('controls ok')
