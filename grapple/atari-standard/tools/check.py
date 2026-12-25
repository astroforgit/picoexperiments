#!/usr/bin/env python3
"""Play short scenes of grapple.xex in muted Altirra and check the outcome."""
import re
import shutil
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import altirra as A


def at(x, y):
    """Put the hero at map pixel x, feet y, standing still."""
    y += 128
    return f'poke=2b:{x} poke=2d:{y & 255} poke=2e:{y >> 8} poke=30:0 poke=31:0'


STATE = 'log=ticks:1 log=adead:1 log=late:1 log=flag_now:1'
# Two bats reach an idle hero at flag 6, as in the web game.
JOBS = {f'flag{f}': (f'start={f}{" god" * (f == 6)} wait=230 {STATE}', lambda v, f=f: v[1] == 0 and v[2] < 100 and v[3] == f)
        for f in range(11)}
JOBS.update({
    'entrance': (f'start=e wait=230 {STATE}', lambda v: v[1] == 0 and v[3] == 255),
    'ntsc': (f'ntsc start=2 wait=230 {STATE}', lambda v: v[1] == 0 and v[3] == 2),
    'spikes': ('start=0 wait=110 joy=R wait=24 log=adead:1', lambda v: v[0] == 1),
    'reload': ('start=0 wait=110 joy=R wait=24 joy=- wait=110 log=adead:1 log=flag_now:1', lambda v: v == [0, 0]),
    'thwomp': (f'start=2 god wait=110 {at(24, 640)} wait=20 log=5CE:1 wait=70 log=5CE:1', lambda v: v[0] == 1),
    'bat': (f'start=3 god wait=110 {at(60, 860)} wait=60 log=bt_s:1', lambda v: v[0] == 1),
    'pause': ('start=2 wait=120 joy=S wait=4 joy=- wait=10 joy=U wait=20 log=ghook:1 log=ay:3 joy=- wait=3 '
              'joy=S wait=4 joy=- wait=4 joy=U wait=20 log=ay:3',
              lambda v: v[0] == 0 and v[2] | v[3] << 8 > (v[5] | v[6] << 8) + 8),
    'boss': (f'start=10 god wait=100 {at(120, 3572)} wait=60 poke=seenboss:1 wait=100 log=story:1 log=boss_act:1',
             lambda v: v == [2, 0]),
})


def main():
    out = Path(tempfile.mkdtemp())
    temp = A.shell(['powershell.exe', '-NoProfile', '-Command', '$env:TEMP'])
    A.labels()

    def one(item):
        name, (steps, good) = item
        sizes = [int(s.rpartition(':')[2]) for s in steps.split() if s.startswith('log=')]
        _, said, lines = A.run(temp, out, 'check-' + name, steps)
        rows = [[int(b, 16) for b in re.split('[ -]+', l.split(':', 1)[1].strip())] for l in lines]
        values = [b for n, row in zip(sizes, rows) for b in row[:n]]
        return name, len(rows) == len(sizes) and good(values), values, said

    failed = 0
    with ThreadPoolExecutor(5) as pool:
        for name, ok, values, said in pool.map(one, JOBS.items()):
            failed += not ok
            print('ok  ' if ok else 'FAIL', name, values, said)
    shutil.rmtree(out)
    sys.exit(bool(failed))


if __name__ == '__main__':
    main()
