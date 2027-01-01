#!/usr/bin/env python3
"""Holds the stick in Altirra (muted) and prints how far the spy gets in every frame.  python3 tests/smooth.py [level [u d l r]]"""
import subprocess, sys, tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
level, way = (sys.argv[1:] + ['10', 'r'][len(sys.argv) - 1:])[:2]
lab = {p[2]: int(p[1], 16) for p in (l.split() for l in open(ROOT / 'bin/kwantowe.lab')) if len(p) == 3 and len(p[1]) == 4}
held = lab['HELDDIR'] + 6                       # operand of CMP #15: the resting stick now counts as this direction
s = f'wait 200\npoke level {int(level) - 1}\nkey F\nwait 110\npoke {lab["STICKDIR"] + 15:X} {"udlr".index(way)}\npoke {held:X} 99\n'
for _ in range(60):
    s += f'wait 1\nlog SX 2\nlog FCNT 1\n'
with tempfile.TemporaryDirectory() as d:
    subprocess.run([sys.executable, str(ROOT / 'tools/altirra.py')] + [a for a in sys.argv if a == '--ntsc'] + [d + '/smooth' + way + level], input=s, text=True, stdout=subprocess.DEVNULL)
    rows = [l.split(':', 1) for l in open(f'{d}/smooth{way}{level}/debug.log', errors='replace') if ':' in l]
vals = [r[1].split() for r in rows if r[0].strip().upper() in ('%04X' % lab['SX'], '00%02X' % lab['SX'], '%X' % lab['SX'])]
pos = [int(v[0], 16) if way in 'lr' else int(v[1], 16) for v in vals]
print('position', pos)
print('steps   ', [b - a for a, b in zip(pos, pos[1:])])
