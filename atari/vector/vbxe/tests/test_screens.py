#!/usr/bin/env python3
"""Title, pause, crash, the end panel, new starts at all moments of a picture.  test_screens.py OUT.png"""
import sys
from pathlib import Path
from PIL import Image
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from look import game
a = game(); L, r = a.L, a.mem.ram
shots = []
shot = lambda: shots.append(a.screenshot(None, 2))
mode = lambda: r[L['MODE']]
way = lambda: bytes(r[L['RUN_DIST']:L['RUN_DIST'] + 3])


def key(code):
    a.skstat, a.kbcode = 0xfb, code; a.run_frames(6); a.skstat = 0xff; a.run_frames(6)


def fly():
    """Nobody steers: frames until the end panel."""
    n = 0
    while mode() != 4:
        a.run_frames(1); n += 1
        assert n < 3000, 'nobody steers, and nothing happens'
    return n


a.run_frames(400); shot(); assert mode() == 0
a.set_input(trig=1); a.run_frames(6); a.set_input(); a.run_frames(40); assert mode() == 1; shot()
key(0x0a); assert mode() == 2, mode(); shot()
old = way(); a.run_frames(50); assert way() == old, 'the pause does not stop it'
key(0x0a); assert mode() == 1
while mode() == 1:
    a.run_frames(1)
a.run_frames(8); shot(); a.run_frames(14); shot()
fly(); a.run_frames(30); shot()
w, h = max(i.width for i in shots), max(i.height for i in shots)
sheet = Image.new('RGB', (w * 3, h * 2))
for i, im in enumerate(shots):
    sheet.paste(im, (i % 3 * w, i // 3 * h))
sheet.save(sys.argv[1])
for wait in range(1, 7):
    a.set_input(trig=1); a.run_frames(6); a.set_input(); a.run_frames(6)
    assert mode() == 1, (wait, mode(), r[L['FIRE']], r[L['QLEN']], r[L['FLIP']], r[L['BOOMT']])
    fly(); a.run_frames(30 + wait)
print('ok')
