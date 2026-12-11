#!/usr/bin/env python3
"""Drive the reference PC game (tools/pcref.py) with a script.

    python3 tools/pcplay.py OUTDIR "wait 8; key enter; wait 3; shot a"

ops: wait SECONDS | key NAME [NAME...] | shot NAME | log | poke GOFF BYTE.. (hex, G space)
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pcref import PC   # noqa: E402


def play(outdir, script, pc=None):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    pc = pc or PC()
    for cmd in script.replace('\n', ';').split(';'):
        a = cmd.split()
        if not a:
            continue
        if a[0] == 'wait':
            pc.run(float(a[1]))
        elif a[0] == 'key':
            for k in a[1:]:
                pc.press(k)
                pc.run(0.4)
        elif a[0] == 'hold':                # hold KEY MS
            pc.press(a[1], int(a[2]))
            pc.run(int(a[2]) / 1000 + 0.2)
        elif a[0] == 'shot':
            pc.screenshot(str(out / (a[1] + '.png')))
        elif a[0] == 'poke':
            from pcref import LOAD
            pc.wr(LOAD + pc.GDS, pc.GOFF + int(a[1], 16), bytes(int(v, 16) for v in a[2:]))
        elif a[0] == 'log':
            for l in pc.log:
                print(l)
            pc.log.clear()
        if pc.exit_code is not None:
            print('exit', pc.exit_code)
            break
    return pc


if __name__ == '__main__':
    play(sys.argv[1], sys.argv[2])
