#!/usr/bin/env python3
"""Plays random games and the solutions in the assembled 6502 code (py65) and in tests/model.c, which was compared with the
official engine.   python3 tests/rules_6502.py [--view] [seed [games]]
--view: with all animations; afterwards the screen must be the same as if the board were drawn anew.
seed "solutions": the games of tests/solutions.txt"""
import subprocess, sys
from pathlib import Path
from py65.devices.mpu6502 import MPU
ROOT = Path(__file__).resolve().parent.parent
xex = (ROOT / 'bin/kwantowe-atari.xex').read_bytes()
lab = {p[2]: int(p[1], 16) for p in (l.split() for l in open(ROOT / 'bin/kwantowe.lab')) if len(p) == 3 and len(p[1]) == 4}
mem, i, rom = [0] * 65536, 2, {}
while i < len(xex):
    a, b = xex[i] | xex[i + 1] << 8, xex[i + 2] | xex[i + 3] << 8
    if a == 0xffff:
        i += 2
        continue
    data = xex[i + 4:i + 5 + b - a]
    if a != 0x2e2:
        mem[a:b + 1] = list(data)
    i += 5 + b - a
maps = (ROOT / 'gen/levels.bin').read_bytes()
VIEW = '--view' in sys.argv
if VIEW:
    sys.argv.remove('--view')
    mem[lab['WAITFRAME']:lab['WAITFRAME'] + 3] = [0xe6, lab['FCNT'], 0x60]
    mem[lab['EVENTSOUND']] = 0x60
    mem[0x278], mem[0xd20f] = 15, 255      # nothing is held
    low = (ROOT / 'gen/gaps_low.bin').read_bytes()
    for r in range(6):
        mem[0x4280 + 1024 * r:0x4400 + 1024 * r] = list(low[384 * r:384 * r + 384])
else:
    mem[lab['SHOWTICK']] = 0x60
cpu = MPU(memory=mem)
L = lambda n: lab[n]


def call(name, a=0):
    cpu.sp, cpu.a, cpu.pc = 0xfd, a, L(name)
    mem[0x1fe], mem[0x1ff] = 0xfe, 0x02
    n = cpu.processorCycles
    while cpu.pc != 0x02ff:
        cpu.step()
        assert cpu.processorCycles - n < 3000000, name + ' hangs'
    return cpu.processorCycles - n


def board():
    s = ''
    for y in range(11):
        for x in range(17):
            c = (y + 1) * 19 + x + 1
            o, k = mem[L('OBJ') + c], mem[L('KIND') + c] & 31
            pad = [n for n in (0, 1) if mem[L('HOLE') + n] == c]
            s += ' PCKED'[o] if o else 'G' if mem[L('BLK') + c] == 1 else 'o' if pad and not mem[L('ON') + pad[0]] else '#' if 1 <= k <= 4 else '.'
    return s


def start(level):
    mem[0x600:0x700] = list(maps[(level - 1) * 256:level * 256])
    for n in ('UCOUNT', 'UPTR'):
        mem[L(n)] = mem[L(n) + 1] = 0
    call('RESETBOARD')
    call('SCAN')
    if VIEW:
        for n in ('MAKETABLES', 'MAKESCREEN', 'NETS', 'MARGINS', 'SCAN'):
            call(n)
        for n in ('DTID', 'DOBJ', 'BUFOF'):
            mem[L(n):L(n) + 256] = [0xff] * 256
        for n in ('CLOCK', 'CLK6', 'IDLE'):
            mem[L(n)] = 0
        call('BUILDSLOTS')
        call('DRAWALL')
        mem[L('FACING')] = 1


def screen():
    return mem[0x4000:0x4000 + 0x2c00] + mem[L('SCREEN'):L('SCREEN') + 880]


def check_view(what):
    call('BUILDSLOTS')
    call('REFRESH')
    old = screen()
    call('DRAWALL')
    new = screen()
    diff = [i for i in range(len(old)) if old[i] != new[i]]
    if diff:
        i = diff[0]
        print(what, f'{len(diff)} bytes of the screen differ, first', f'row {i // 1024} column {i % 1024 // 32}' if i < 0x2c00 else f'name {i - 0x2c00}')
    return bool(diff)



def main():
    bad = slow = 0
    seed, games = (sys.argv[1:] + ['1', '52'][len(sys.argv) - 1:])[:2]
    if seed == 'solutions':
        lines = Path(sys.argv[2] if len(sys.argv) > 2 else ROOT / 'tests/solutions.txt').read_text()
    else:
        lines = subprocess.run([ROOT / 'bin/model', 'random', seed, games], capture_output=True, text=True).stdout
    want = subprocess.run([ROOT / 'bin/model', 'play'], input=lines, capture_output=True, text=True).stdout.splitlines()
    for line in want:
        level, path, *boards = line.split()
        start(int(level))
        seen = [board()]
        for n, c in enumerate(path[:len(boards)]):
            if n >= len(boards) or boards[n] == 'won':
                break
            slow = max(slow, call('TURN', 'UDLR'.index(c)))
            got = board()
            won = n + 1 < len(boards) and boards[n + 1] == 'won'
            if got != boards[n] or bool(mem[L('WON')]) != won:
                bad += 1
                print(f'level {level} after {path[:n + 1]}, won {mem[L("WON")]} {won}')
                for y in range(0, 187, 17):
                    print('  ', seen[-1][y:y + 17], got[y:y + 17], boards[n][y:y + 17])
                break
            if VIEW and check_view(f'level {level} after {path[:n + 1]}:'):
                bad += 1
                break
            if got != seen[-1]:
                seen.append(got)
        else:
            for k in range(min(len(seen) - 1, 30)):               # and all the way back
                call('UNDOTURN')
                if board() != seen[-2 - k]:
                    bad += 1
                    print(f'level {level} {path}: undo {k + 1} is wrong')
                    break
        if bad > 3:
            break
    print(f'{len(want)} games, {bad} bad, longest turn {slow} cycles')
    sys.exit(bool(bad))


if __name__ == '__main__':
    main()
