#!/usr/bin/env python3
"""Runs the move and rule code of the XEX in a 6502 emulator (py65) over ../tests/traces.json, whose boards
were checked against the official PuzzleScript engine.   python3 tools/test_rules.py [level ...]"""
import json, subprocess, sys, tempfile
from pathlib import Path
from py65.devices.mpu6502 import MPU
HERE = Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run(['mads', 'main.asm', '-o:%s/t.xex' % tmp, '-t:%s/t.lab' % tmp], cwd=HERE, check=True, stdout=subprocess.DEVNULL)
    xex = (Path(tmp) / 't.xex').read_bytes()
    lab = {p[2]: int(p[1], 16) for p in (l.split() for l in open(tmp + '/t.lab')) if len(p) == 3 and len(p[1]) == 4}
# entity numbers of main.asm -> rules.js
ENT = {0: 0, 1: 1, 2: 2, 4: 3, 6: 4, 17: 5, 19: 6, 12: 7, 13: 8, 14: 9, 22: 10, 24: 11, 7: 12, 8: 13, 9: 14}
DIR = {'U': 0, 'D': 1, 'L': 2, 'R': 3}

mem, i = [0] * 65536, 2
while i < len(xex):
    a, b = xex[i] | xex[i + 1] << 8, xex[i + 2] | xex[i + 3] << 8
    if a == 0xffff:
        i += 2
        continue
    mem[a:b + 1] = xex[i + 4:i + 5 + b - a]
    i += 5 + b - a
for name in ('DRAWBOARD', 'SETGAMEDISPLAY', 'DRAWAFTERMOVE', 'TONE', 'LEVELWON'):
    mem[lab[name]] = 0x60                              # RTS: no picture, no sound
cpu = MPU(memory=mem)


def call(name, a=0):
    """Runs a routine; returns True when it went through LEVELWON."""
    cpu.sp, cpu.a, cpu.pc, won = 0xfd, a, lab[name], False
    mem[0x1fe], mem[0x1ff] = 0xfe, 0x02                # returns to $02FF
    while cpu.pc != 0x02ff:
        won |= cpu.pc == lab['LEVELWON']
        cpu.step()
    return won


bad = done = 0
only = set(map(int, sys.argv[1:]))
for t in json.load(open(HERE.parent / 'tests/traces.json')):
    if only and t['level'] not in only:
        continue
    mem[lab['LEVEL_NO']] = t['level'] - 1
    call('RESETLEVEL')
    won = False
    for c in t['path']:
        won = call('TRYMOVE', DIR[c])
        if won:
            break
    grid = mem[lab['ENTITY_GRID']:lab['ENTITY_GRID'] + 338]
    board = ''.join('%x' % ENT.get(e, 15) for e in grid)
    want = t['board'].replace('/', '')
    done += 1
    if board != want or won != t['won']:
        bad += 1
        k = next((k for k in range(338) if board[k] != want[k]), 0)
        print('level %d (%s) %s: cell %d,%d is %s, should be %s%s' % (t['level'], t['kind'], t['path'], k % 26, k // 26,
              board[k], want[k], '' if won == t['won'] else ', won %s' % won))
print('%d of %d traces good' % (done - bad, done))
sys.exit(bool(bad))
