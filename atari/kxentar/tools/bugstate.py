#!/usr/bin/env python3
"""A bug found while playing -> the headless emulator (tools/emu.py).

    python3 tools/bugstate.py NAME        (NAME.altstate in %TEMP%\\kxplay,
                                           or any path to a save state)
    python3 tools/bugstate.py --build PATH  (a state of the current build)

While playing (./run.sh), Altirra's File > Save State... into the folder
run.sh prints (%TEMP%\\kxplay).  This loads the state in Altirra (muted,
debugger), dumps the 64K of RAM, the 512K of VBXE memory and the CPU
registers, and writes gen/bugs/NAME.npz, plus NAME.car / NAME.lab: the
cartridge and labels of the build that was played.  Then:

    from emu import Atari
    a = Atari.from_snapshot('gen/bugs/NAME.npz')     # labels: a.lab
    a.run_frames(50)
"""
import re
import shutil
import subprocess
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


def main():
    args = [x for x in sys.argv[1:] if x != '--build']
    cur = '--build' in sys.argv           # (the state is from the current build)
    name = args[0]
    temp = run(['powershell.exe', '-NoProfile', '-Command', '$env:TEMP'])
    play = Path(run(['wslpath', temp + '\\kxplay']))
    work_w = temp + '\\kxentar'
    work = Path(run(['wslpath', work_w]))
    src = Path(name)
    if not src.exists():
        src = Path(run(['wslpath', name])) if '\\' in name else play / name
    for ext in ('.atstate2', '.altstate'):         # (Altirra 4: .atstate2)
        if not src.exists() and src.suffix not in ('.atstate2', '.altstate'):
            if src.with_name(src.name + ext).exists():
                src = src.with_name(src.name + ext)
    if not src.exists():
        sys.exit(f'no save state {name} (looked in {play})')
    stem = src.stem
    out = ROOT / 'gen' / 'bugs'
    out.mkdir(parents=True, exist_ok=True)
    car = out / (stem + '.car')
    lab = out / (stem + '.lab')
    played = (play / 'game.car').exists() and (play / 'main.lab').exists() and not cur
    shutil.copy(play / 'game.car' if played else ROOT / 'kxentar.car', car)
    shutil.copy(play / 'main.lab' if played else ROOT / 'gen' / 'main.lab', lab)
    work.mkdir(parents=True, exist_ok=True)
    shutil.copy(src, work / ('bug' + src.suffix))
    for f in ('ram.bin', 'vram.bin'):
        (work / f).unlink(missing_ok=True)
    script = (f'raw .loadstate "{work_w}\\bug{src.suffix}"\n'
              f'raw r\n'
              f'raw .writemem "{work_w}\\ram.bin" 0 L10000\n'
              f'raw .writemem "{work_w}\\vram.bin" v:0 L80000\n')
    import os
    env = dict(os.environ, KX_CART=str(car))
    dbg = out / (stem + '.alt')
    subprocess.run([sys.executable, str(ROOT / 'tools' / 'altirra.py'), str(dbg)],
                   input=script, text=True, env=env, check=True)
    log = (dbg / 'debug.log').read_text(errors='replace')
    m = re.search(r'A=([0-9A-F]{2}) X=([0-9A-F]{2}) Y=([0-9A-F]{2}) S=([0-9A-F]{2}) '
                  r'P=([0-9A-F]{2}).*?\s([0-9A-F]{4}):', log)
    if not m:
        sys.exit('no registers in ' + str(dbg / 'debug.log'))
    a, x, y, s, p, pc = (int(v, 16) for v in m.groups())
    ram = np.frombuffer((work / 'ram.bin').read_bytes(), np.uint8)
    vram = np.frombuffer((work / 'vram.bin').read_bytes(), np.uint8)
    assert len(ram) == 0x10000 and len(vram) == 0x80000
    np.savez_compressed(out / (stem + '.npz'), ram=ram, vram=vram,
                        regs=np.array([pc, a, x, y, s, p]), car=str(car), lab=str(lab))
    print(f'{out / (stem + ".npz")}: PC ${pc:04X} A ${a:02X} X ${x:02X} Y ${y:02X} '
          f'S ${s:02X} P ${p:02X}')


if __name__ == '__main__':
    main()
