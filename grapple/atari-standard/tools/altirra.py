#!/usr/bin/env python3
"""Run grapple.xex on a stock 64K PAL 800XL in Altirra (from WSL), muted.

    python3 tools/altirra.py OUTDIR name='steps' [name='steps' ...]

Each name is one emulator; they run side by side. Steps, separated by spaces:
    start=N   begin at flag N (0..10), start=e at the entrance (without it: the title)
    god       nothing kills the hero
    wait=N    run N PAL frames        shot=NAME   save OUTDIR/NAME.png
    intro     begin with the dance animation (without it only the game is loaded)
    ntsc      run an NTSC machine
    joy=KEYS  hold L R U D F S keys, joy=- lets go (S is pause)
    cmd=X     any debugger command, _ for a space (-v prints the raw log)
    log=LABEL:N  dump N bytes          poke=LABEL:VALUE

Altirra gets its own portable profile in %TEMP%; yours is not touched.
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REPO = ROOT.parents[1]
FRAME = 35568
EMULATOR = r'$env:USERPROFILE\OneDrive\Desktop\atari\emulator\Altirra64.exe'


def shell(cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout.strip()


def labels():
    return {p[2].lower(): int(p[1], 16) for line in (ROOT / 'gen/grapple.lab').read_text().splitlines()
            if len(p := line.split()) == 3 and len(p[1]) == 4}


def patch(xex, address, value):
    i = 0
    while i < len(xex):
        first = int.from_bytes(xex[i:i+2], 'little')
        if first == 0xFFFF:
            i += 2
            continue
        last = int.from_bytes(xex[i+2:i+4], 'little')
        i += 4
        if first <= address <= last:
            xex[i + address - first] = value
            return
        i += last - first + 1
    raise SystemExit(f'${address:04X} is not in the file')


def run(temp, out, name, steps):
    lab = labels()
    address = lambda s: lab[s.lower()] if s.lower() in lab else int(s, 16)
    win = f'{temp}\\grapple-std-{name}'
    here = Path(shell(['wslpath', win]))
    here.mkdir(parents=True, exist_ok=True)
    for f in [*here.glob('*.png'), *here.glob('debug.log')]:
        f.unlink()
    whole = 'intro' in steps.split()
    xex = bytearray((ROOT / ('grapple.xex' if whole else 'gen/game.xex')).read_bytes())
    cmds, frames = [f'.logopen "{win}\\debug.log"'], 0
    tv = '/pal'
    for step in steps.split():
        op, _, arg = step.partition('=')
        if op == 'start':
            patch(xex, lab['dbg_start'], 255 if arg == 'e' else int(arg) + 1)
        elif op == 'god':
            patch(xex, lab['dbg_god'], 1)
        elif op == 'intro':
            pass
        elif op == 'ntsc':
            tv = '/ntsc'
        elif op == 'wait':
            frames += int(arg)
            cmds.append(f'gcr ${int(arg) * FRAME:X}')
        elif op == 'shot':
            cmds.append(f'.autotest_saveimage "{win}\\{arg}.png"')
        elif op == 'joy':
            value = 0x80 if arg != 'F' else 0
            for key, bit in zip('LRUDSF', (1, 2, 4, 8, 0x40, 0x10)):
                value |= bit if key in arg else 0
            cmds.append(f'e {lab["dbg_joy"]:04X} {value:02X}')
        elif op == 'log':
            label, count = arg.split(':')
            cmds.append(f'db {address(label):04X} L{int(count):X}')
        elif op == 'cmd':           # any debugger command, spaces as _
            cmds.append(arg.replace('_', ' '))
        elif op == 'poke':
            label, value = arg.split(':')
            cmds.append(f'e {address(label):04X} {int(value, 0):02X}')
        else:
            raise SystemExit(f'unknown step {step}')
    cmds += ['.logclose', '.autotest_exit']
    (here / 'game.xex').write_bytes(xex)
    ini = (REPO / 'atari/babajaga/altirra-standard.ini').read_text()
    ini = ini.replace('"Pause when inactive" = 1', '"Pause when inactive" = 0')
    ini = ini.replace('"Audio: Mute" = 0', '"Audio: Mute" = 1')
    ini = re.sub(r'"Audio: Volume" = \d+', '"Audio: Volume" = 0', ini)
    assert '"Audio: Mute" = 1' in ini
    (here / 'altirra.ini').write_text(ini)
    args = ['/nosi', '/w', '/portablealt', f'"{win}\\altirra.ini"', '/noautoprofile', '/hardware', '800xl',
            '/memsize', '64K', tv, '/nobasic', '/nostereo', '/run', f'"{win}\\game.xex"', '/autotest', '/debug']
    args += ['/debugcmd:"' + c.replace('"', '\\"') + '"' for c in cmds]
    quoted = ','.join("'" + a.replace("'", "''") + "'" for a in args)
    limit = 20000 + frames * 25
    (here / 'run.ps1').write_text(
        f'$p=Start-Process -FilePath "{EMULATOR}" -ArgumentList @({quoted}) -PassThru\n'
        f'if(!$p.WaitForExit({limit})){{$p.Kill(); "timeout"}}\n')
    said = shell(['powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', win + '\\run.ps1'])
    for f in here.glob('*.png'):
        (out / f.name).write_bytes(f.read_bytes())
    log = here / 'debug.log'
    if '-v' in sys.argv:
        print(log.read_text(errors='replace'))
    lines = re.findall(r'^([0-9A-Fa-f:]+: +(?:[0-9A-Fa-f]{2}[ -]?)+)', log.read_text(errors='replace') if log.exists() else '', re.M)
    return name, said, lines


def main():
    out = Path(sys.argv[1]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    temp = shell(['powershell.exe', '-NoProfile', '-Command', '$env:TEMP'])
    jobs = [a.partition('=')[::2] for a in sys.argv[2:] if a != '-v']
    with ThreadPoolExecutor(5) as pool:
        for name, said, lines in pool.map(lambda j: run(temp, out, *j), jobs):
            print(name, said or 'ok')
            for line in lines:
                print('   ', line)


if __name__ == '__main__':
    main()
