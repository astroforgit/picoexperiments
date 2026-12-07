#!/usr/bin/env python3
"""Turn MADS 'Branch out of range' errors into long branches (jne etc.)."""
import re, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
LONG = {'beq': 'jeq', 'bne': 'jne', 'bcc': 'jcc', 'bcs': 'jcs', 'bpl': 'jpl', 'bmi': 'jmi', 'bvc': 'jvc', 'bvs': 'jvs'}
for it in range(30):
    r = subprocess.run(['mads', 'dig.asm', '-o:gen/main.xex', '-t:gen/dig.lab', '-l:gen/dig.lst'],
                       cwd=ROOT, capture_output=True, text=True)
    errs = re.findall(r'(\S+\.asm) \((\d+)\) ERROR: Branch out of range', r.stdout + r.stderr)
    if not errs:
        break
    for f, ln in set(errs):
        path = next(p for p in [ROOT / f, ROOT / 'src' / f] if p.exists())
        L = path.read_text().split('\n')
        i = int(ln) - 1
        L[i] = re.sub(r'\b(beq|bne|bcc|bcs|bpl|bmi|bvc|bvs)\b', lambda m: LONG[m.group(1)], L[i], count=1)
        path.write_text('\n'.join(L))
    print('fixed', len(set(errs)))
