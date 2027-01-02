#!/usr/bin/env python3
"""Pictures of the running game:  look.py OUT.png [--stage N] [--at FRAME,FRAME,..] [--title] [--play] [--poke NAME=V]"""
import argparse
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from PIL import Image
from fastemu import FastAtari, load_labels
ROOT = Path(__file__).resolve().parents[1]


def game(pal=True, name='kosmotronik'):
    a = FastAtari(ROOT / f'{name}.xex', pal=pal)
    a.L = load_labels(ROOT / 'gen' / f'{name}.lab')
    a.boot()
    return a


def start(a, stage=0, demo=1, nohit=0, level=0, energy=0):
    """From the title into a flight that flies itself.  Without energy: the first crash is the end."""
    L, r = a.L, a.mem.ram
    a.run_frames(240)
    assert r[L['LLAST']], 'no picture yet'
    r[L['PRACTICE']], r[L['LEVEL']], r[L['NOENERGY']] = stage, level, not energy
    a.set_input(trig=1)
    a.run_frames(8)
    a.set_input()
    assert r[L['MODE']] == 1, r[L['MODE']]
    r[L['DEMO']], r[L['NOHIT']], r[L['MARKSW']] = demo, nohit, 1
    return a


if __name__ == '__main__':
    p = argparse.ArgumentParser()
    p.add_argument('--level', type=int, default=0)
    p.add_argument('out'); p.add_argument('--stage', type=int, default=0); p.add_argument('--at', default='100')
    p.add_argument('--title', action='store_true'); p.add_argument('--play', action='store_true')
    p.add_argument('--cols', type=int, default=3); p.add_argument('--scale', type=int, default=2)
    o = p.parse_args()
    a, L = game(), None
    L = a.L
    if not o.title:
        start(a, o.stage, demo=not o.play, level=o.level, energy=1)
    f0, ims = a.frame if not o.title else 0, []
    for at in map(int, o.at.split(',')):
        a.run_frames(max(0, f0 + at - a.frame))
        ims.append(a.screenshot(None, o.scale))
    r = a.mem.ram
    n = r[L['PICS']] + 256 * r[L['PICS'] + 1]
    print('pictures', n, 'late', r[L['LATE']], 'mode', r[L['MODE']], 'obstacle', r[L['RUN_IDX']])
    w, h = ims[0].size
    rows = (len(ims) + o.cols - 1) // o.cols
    sheet = Image.new('RGB', (w * min(o.cols, len(ims)), h * rows))
    for i, im in enumerate(ims):
        sheet.paste(im, (i % o.cols * w, i // o.cols * h))
    sheet.save(o.out)
