#!/usr/bin/env python3
"""Where does the time go?   profile.py [OBSTACLE] [FRAMES] [all]: cycles of a picture by procedure (fast 6502 of ../vbxe, with the
cycles that ANTIC takes for this picture subtracted from every frame)."""
import bisect
import ctypes
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parent / 'vbxe/tools'))
import fastemu

src = (ROOT.parent / 'vbxe/tools/fastemu.c').read_text()
k = src.index('}\n', src.index('m->pc = pc & 0xffff; m->cycles += cyc;')) + 2
src = src[:k] + '''long long hist[65536];
static int stp(M *m) { int p = m->pc; long long c = m->cycles; int r = step(m); hist[p] += m->cycles - c; return r; }
''' + src[k:].replace('step(m)', 'stp(m)')
for a in ('45c', '456', '462'):                              # the OS is there only while its ROM is
    src = src.replace(f'(pc == 0xe{a})', f'(pc == 0xe{a} && (m->ram[0xd301] & 1))')
tmp = Path(tempfile.mkdtemp(prefix='kosmo-'))
(tmp / 'f.c').write_text(src)
out = tmp / 'f.so'
subprocess.run(['gcc', '-O2', '-w', '-shared', '-fPIC', '-o', str(out), str(tmp / 'f.c')], check=True)
core = ctypes.CDLL(str(out))
shutil.rmtree(tmp)
fastemu.library = lambda: core
FRAME = 312 * 105 - 96 * 35 - 312 * 5 - 300


def machine():
    a = fastemu.FastAtari(ROOT / 'gen/kosmo.xex')
    a.boot(ROOT / 'kosmotronik-vanilla.car')
    a.m.frame_len = FRAME
    a.L = {p[2]: int(p[1], 16) for p in map(str.split, (ROOT / 'gen/kosmo.lab').read_text().splitlines()) if len(p) == 3}
    a.run_frames(20)
    r, L = a.mem.ram, a.L
    r[L['TITLE_KERNEL']] = 0x60
    r[L['LEVEL']], r[L['NOENERGY']] = 'easy' in sys.argv, 1
    r[L['JUMPTO']] = 2
    a.run_frames(20)
    return a, r, L


if __name__ == '__main__':
    a, r, L = machine()
    r[L['NOHIT']] = 1
    r[L['RUN_IDX']] = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    a.run_frames(60)
    h = (ctypes.c_longlong * 65536).in_dll(a.lib, 'hist')
    ctypes.memset(h, 0, ctypes.sizeof(h))
    pics = lambda: r[L['PICS']] + 256 * r[L['PICS'] + 1]
    p, frames = pics(), int(sys.argv[2]) if len(sys.argv) > 2 else 600
    a.run_frames(frames)
    n = pics() - p
    labs = sorted((v, k) for k, v in L.items() if (0x2000 <= v < 0x4000 or 0xc000 <= v) and ('all' in sys.argv or '.' not in k) and not k.startswith('T_'))
    keys, c = [v for v, _ in labs], {}
    for pc in range(65536):
        if h[pc]:
            k = 'cartridge code' if 0xa000 <= pc < 0xc000 else labs[bisect.bisect_right(keys, pc) - 1][1]
            c[k] = c.get(k, 0) + h[pc]
    print('%.1f pictures a second, %d cycles each (two frames: %d)' % (50 * n / frames, sum(c.values()) // n, 2 * FRAME))
    for k, v in sorted(c.items(), key=lambda x: -x[1])[:32]:
        print('%-18s %6d' % (k, v // n))
