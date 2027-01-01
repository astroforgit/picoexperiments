#!/bin/sh
# shots.sh OUTDIR: four levels at work in a muted Altirra, one contact sheet OUTDIR/all.png
cd "$(dirname "$0")/.." && python3 - "$1" <<'P'
import subprocess, sys
from pathlib import Path
from PIL import Image
out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
JOBS = [(9, 'UU', {1: [4], 2: [4, 20, 8, 8, 8, 8]}, ''), (5, 'RRRRRR', {4: [6], 5: [6, 8, 4, 4]}, ''), (14, 'RRRR', {1: [20]}, '--ntsc'), (10, 'RRRR', {2: [4], 3: [12, 8, 8, 30]}, '')]
run = []
for level, path, shots, opt in JOBS:
    s = [f'wait 200\npoke level {level - 1}\nkey F\nwait 110']
    for n, c in enumerate(path, 1):
        s.append(f'key {c}')
        s += [f'wait {w}\nshot s{level:02}_{n:02}_{k}' for k, w in enumerate(shots.get(n, []))] + ['wait 26']
    (out / f'{level}.txt').write_text('\n'.join(s) + '\n')
    d = out / f'x{level}'
    for f in d.glob('*.png'): f.unlink()
    run.append(subprocess.Popen(['python3', 'tools/altirra.py'] + [opt] * bool(opt) + [str(d), str(out / f'{level}.txt')]))
for r in run: r.wait(100)
fs = [f for l, *_ in JOBS for f in sorted((out / f'x{l}').glob('*.png'))]
a = Image.new('RGB', (4 * 330, (len(fs) + 3) // 4 * 225))
for n, f in enumerate(fs): a.paste(Image.open(f).convert('RGB').crop((90, 20, 420, 245)), (n % 4 * 330, n // 4 * 225))
a.save(out / 'all.png'); print([f.stem for f in fs])
P
