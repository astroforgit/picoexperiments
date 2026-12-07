#!/usr/bin/env python3
"""Scroll the camera around a level with the stick (phase-A test build) and
compare every picture's playfield with the reference preview (assets.py).
Pixels under the hero sprite are ignored."""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from atari_emu import Atari, load_labels
import assets

L = load_labels(ROOT / 'gen' / 'dig.lab')
lvname = assets.LEVELS[0]
ref = np.array(Image.open(ROOT / 'gen' / 'preview' / (lvname + '.png')).convert('RGB'))
a = Atari(ROOT / 'digpit.xex'); a.boot()
a.mem.ram[load_labels(ROOT / 'gen' / 'dig.lab')['SKIPTITLE']] = 1
r = a.mem.ram
r[L['FREECAM']] = 1
a.run_frames(40)
moves = [(8, 120), (2, 40), (4, 60), (1, 60), (10, 50), (5, 40), (8, 200)]
bad = 0
checks = 0
for stick_bits, frames in moves:
    stick = 15 & ~stick_bits
    for k in range(frames // 4):
        a.run_frames(4, lambda f: {'stick': stick})
        # the shown buffer is the one at XDL
        xdl = a.vregs[0x41]
        fb = assets.V_FB0 if xdl == 0 else assets.V_FB1
        cam = (r[L['PCAMX0']] + 256 * r[L['PCAMX1']], r[L['PCAMY0']] + 256 * r[L['PCAMY1']])
        pf = a.vram[fb:fb + 320 * assets.PFH].reshape(assets.PFH, 320)
        got = a.palette[1][pf]
        exp = ref[cam[1]:cam[1] + assets.PFH, cam[0]:cam[0] + 320]
        diff = (got != exp).any(axis=2)
        diff[:28] = False                # the HUD
        # ignore the hero box
        hx = r[L['PHX0']] + 256 * r[L['PHX1']] - cam[0]
        hy = r[L['PHY0']] + 256 * r[L['PHY1']] - cam[1]
        diff[max(0, hy - 45):max(0, hy + 2), max(0, hx - 40):max(0, hx + 40)] = False
        checks += 1
        if diff.sum():
            bad += 1
            if bad <= 3:
                print('mismatch at cam', cam, diff.sum(), 'pixels')
                Image.fromarray(np.concatenate([got, exp], 1)).save(ROOT / 'gen' / 'shots' / ('scroll_bad%d.png' % bad))
print('%d pictures checked, %d mismatched' % (checks, bad))
