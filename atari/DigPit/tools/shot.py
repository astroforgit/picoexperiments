#!/usr/bin/env python3
"""Boot digpit.xex headless, run frames with optional stick input, save shots.

    python3 tools/shot.py [frames] [stick] [out.png]
"""
import sys, time
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from atari_emu import Atari, load_labels
SHOTS = ROOT / 'gen' / 'shots'
SHOTS.mkdir(parents=True, exist_ok=True)
t = time.time()
a = Atari(ROOT / 'digpit.xex'); a.boot()
print('boot %.1fs' % (time.time() - t))
n = int(sys.argv[1]) if len(sys.argv) > 1 else 60
stick = int(sys.argv[2]) if len(sys.argv) > 2 else 15
a.run_frames(n, lambda f: {'stick': stick})
out = sys.argv[3] if len(sys.argv) > 3 else str(SHOTS / 'shot.png')
a.screenshot(out, 2)
print('frames', a.frame, 'blits', a.blits, 'time %.1fs' % (time.time() - t))
