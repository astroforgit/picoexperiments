#!/usr/bin/env python3
"""Play short scenes of grapple.xex in muted Altirra and check the outcome.

    python3 tools/check.py [scene ...]
"""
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


def cell(x, y):
    """Address of the 8x8 cell at map pixel x, y, through the row table at $B000."""
    xex = (A.ROOT / 'gen/game.xex').read_bytes()
    i = xex.index(b'\x00\xb0\xff\xbf') + 4 + (y + 128) // 8 * 2
    return f'{int.from_bytes(xex[i:i + 2], "little") + x // 8:X}'


THW3 = f"{A.labels()['th_s'] + 3:X}"             # the block in the left shaft
DEAD = f"{A.labels()['adead']:X}"
HIGH = f"{A.labels()['ay'] + 2:X}"              # 256 lines each; the entrance is in 1
STATE = 'log=ticks:1 log=adead:1 log=late:1 log=flag_now:1'
# Two bats reach an idle hero at flag 6, as in the web game.
JOBS = {f'flag{f}': (f'start={f}{" god" * (f == 6)} wait=230 {STATE}', lambda v, f=f: v[1] == 0 and v[2] < 100 and v[3] == f)
        for f in range(11)}
JOBS.update({
    'entrance': (f'start=e wait=230 {STATE}', lambda v: v[1] == 0 and v[3] == 255),
    'ntsc': (f'ntsc start=2 wait=230 {STATE}', lambda v: v[1] == 0 and v[3] == 2),
    # The intro waits for a key, then the game loads over it and shows its title.
    'intro': ('intro wait=300 log=b000:4 log=600:1 poke=b003:1 wait=300 log=title_on:1',
              lambda v: v == [0x4C, 4, 0xB0, 0, 0, 1]),
    # Title: Start begins a game; up from there must not leave the world.
    'title': ('wait=150 log=title_on:1 joy=S wait=4 joy=- wait=60 joy=U wait=60 joy=- wait=20 '
              'log=title_on:1 log=adead:1 log=ax:5', lambda v: v[:3] == [1, 0, 0] and v[4] == 72 and v[6:] == [112, 1]),
    'credits': ('wait=150 joy=U wait=4 joy=- wait=8 joy=S wait=4 joy=- wait=100 log=menu_i:1 log=title_on:1 log=page:1 '
                + 'joy=S wait=4 joy=- wait=30 ' * 2 + 'wait=80 log=title_on:1 log=page:1',
                lambda v: v == [3, 0, 1, 1, 0]),
    # Choosing the mode line turns hard mode on, its page closes, then Start.
    'mode': ('wait=150 joy=D wait=4 joy=- wait=8 joy=S wait=4 joy=- wait=60 joy=S wait=4 joy=- wait=30 joy=S wait=4 '
             'joy=- wait=90 log=title_on:1 log=hardmode:1 joy=U wait=4 joy=- wait=8 joy=S wait=4 joy=- wait=60 '
             'log=title_on:1 log=hardmode:1', lambda v: v == [1, 1, 0, 1]),
    # checkpoint.ts: the used flag and all above it go; dying again without a
    # new one leads back to the entrance, with every flag in place.
    'hard': (f'start=2 wait=110 poke=hardmode:1 poke={DEAD}:1 wait=130 log=flag_now:1 log=gone_flags:4 log={HIGH}:1 '
             f'poke={DEAD}:1 wait=130 log=flag_now:1 log=gone_flags:4 log={HIGH}:1',
             lambda v: v == [255, 1, 1, 1, 0, 3, 255, 0, 0, 0, 0, 1]),
    'spikes': ('start=0 wait=110 joy=R wait=24 log=adead:1', lambda v: v[0] == 1),
    'reload': ('start=0 wait=110 joy=R wait=24 joy=- wait=110 log=adead:1 log=flag_now:1', lambda v: v == [0, 0]),
    'thwomp': (f'start=2 god wait=110 {at(24, 640)} wait=20 log={THW3}:1 wait=70 log={THW3}:1', lambda v: v[0] == 1),
    # Blocks that charged to the right wall must be gone after a restart.
    'leftover': (f'start=1 wait=110 {at(136, 575)} wait=176 '
                 + ' '.join(f'log={cell(x, y)}:1' for y in (532, 548, 564, 580) for x in (104, 136)),
                 lambda v: all(v[0::2]) and not any(v[1::2])),
    'passage': ('start=1 wait=110 joy=L wait=28 joy=- wait=16 joy=U wait=24 joy=- wait=15 joy=R wait=24 '
                'joy=D wait=62 joy=- wait=5 joy=L wait=40 log=adead:1 log=flag_now:1', lambda v: v == [0, 2]),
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
        for name, ok, values, said in pool.map(one, [j for j in JOBS.items() if j[0] in sys.argv[1:] or not sys.argv[1:]]):
            failed += not ok
            print('ok  ' if ok else 'FAIL', name, values, said)
    shutil.rmtree(out)
    sys.exit(bool(failed))


if __name__ == '__main__':
    main()
