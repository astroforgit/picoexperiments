#!/usr/bin/env python3
"""Boot kxentar.car headlessly, run N frames, save a screenshot.

    python3 tools/shot.py [FRAMES] [OUT.png]
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from emu import Atari   # noqa: E402

frames = int(sys.argv[1]) if len(sys.argv) > 1 else 10
out = sys.argv[2] if len(sys.argv) > 2 else str(ROOT / 'gen' / 'shot.png')
a = Atari(ROOT / 'kxentar.car')
a.boot()
a.run_frames(frames)
print('pc=$%04x frames=%d' % (a.cpu.pc, a.frame))
a.screenshot(out, scale=1)
print(out)
