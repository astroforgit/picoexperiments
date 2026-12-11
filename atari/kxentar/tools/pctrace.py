#!/usr/bin/env python3
"""Run the original game (tools/pcref.py) with a pcplay script and save the
host function trace: one line per call, 'time fn args -> ret {G bytes changed}' (hex).
  pctrace.py OUT.txt 'wait 8; key enter; ...'
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from pcref import PC        # noqa: E402
import pcplay               # noqa: E402


def main():
    out, script = sys.argv[1], sys.argv[2]
    pc = PC(trace=True)
    pcplay.play(str(Path(out).parent / 'pc'), script, pc)
    with open(out, 'w') as f:
        for t, fn, args, ret, g in pc.hosts:
            a = ' '.join('%x' % (x & 0xFFFFFFFF) for x in args)
            r = '-' if ret is None else '%x' % ret
            gd = '' if not isinstance(g, list) else ' '.join('%x=%02x' % x for x in g)
            f.write(f'{t} {fn:x} [{a}] -> {r} {{{gd}}}\n')
    Path(out + '.g0').write_bytes(pc.g0)
    print(len(pc.hosts), 'calls')


if __name__ == '__main__':
    main()
