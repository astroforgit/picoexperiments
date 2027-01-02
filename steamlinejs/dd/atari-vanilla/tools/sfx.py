#!/usr/bin/env python3
"""Record the game's sound effects as POKEY register streams (data/effects.json).

The original effect driver (bank 5) and the 2A03 -> POKEY converter of the VBXE
version run in its CPU model; the stock Atari only plays the recorded values.
Needs ../atari-full/double-dragon.xex. sfx.py [PART PARTS] records a share of
the effects; without arguments the shares run side by side.
"""
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FULL = ROOT.parent / 'atari-full'
OUT = ROOT / 'data/effects.json'
PARTS = 4


def record(part):
    sys.path.insert(0, str(FULL / 'tools'))
    from atari_emu import Atari, load_labels
    a = Atari(FULL / 'double-dragon.xex', pal=True)
    a.boot()
    a.run_frames(60)
    a.nmien = a.memb = 0
    a.mems = 0x94
    lab, r = load_labels(FULL / 'gen/runtime.lab'), a.mem.ram
    out = {}
    for command in range(1 + part, 0x20, PARTS):
        for c in (0, 255):
            a.cpu.a = c
            a.call(0x8000)
            a.call(lab['CONVERT_AUDIO'])
        a.cpu.a = command
        a.call(0x8000)
        prio, frames = r[0x70B], []
        for t in range(400):
            if t:
                a.call(0x8003)
            a.call(lab['CONVERT_AUDIO'])
            own = [bool(r[0x711 + c]) for c in range(4)]
            if not any(own):
                break
            frames.append([[a.pokey[2 * c], a.pokey[2 * c + 1]] if own[c] else None for c in range(4)])
        out[command] = {'priority': prio, 'frames': frames}
    return out


if __name__ == '__main__':
    if len(sys.argv) > 1:
        print(json.dumps(record(int(sys.argv[1]))))
    else:
        jobs = [subprocess.Popen([sys.executable, __file__, str(i)], stdout=subprocess.PIPE, text=True) for i in range(PARTS)]
        effects = {}
        for j in jobs:
            effects.update(json.loads(j.communicate()[0].splitlines()[-1]))
            assert j.returncode == 0
        OUT.write_text(json.dumps(dict(sorted(effects.items(), key=lambda e: int(e[0])))).replace('}, ', '},\n') + '\n')
        print({int(k): (v['priority'], len(v['frames'])) for k, v in effects.items()})
