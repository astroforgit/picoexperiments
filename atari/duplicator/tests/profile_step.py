#!/usr/bin/env python3
"""Where does the time of a step go?  Cycles of each routine for the last move.   python3 tests/profile_step.py [level path]"""
import sys
args = sys.argv[1:] or ['10', 'RRRR']
sys.argv = ['x', '--view']
sys.path.insert(0, __file__.rsplit('/', 1)[0] if '/' in __file__ else '.')
from rules_6502 import *
start(int(args[0]))
for c in args[1][:-1]:
    call('TURN', 'UDLR'.index(c))
names = {L(n): n for n in ('SNAPSHOT', 'TICK', 'SCAN', 'LOOK', 'SHOWTICK', 'ANIMATE', 'REFRESH', 'PUSHUNDO', 'BUILDSLOTS', 'PLACESLOTS', 'BLIT', 'DRAWFRAME', 'WAITFRAME', 'TK_MOVE')}
cpu.sp, cpu.a, cpu.pc = 0xfd, 'UDLR'.index(args[1][-1]), L('TURN')
mem[0x1fe], mem[0x1ff] = 0xfe, 0x02
t0, stack, frames = cpu.processorCycles, [], []
while cpu.pc != 0x02ff:
    if cpu.pc in names:
        stack.append((names[cpu.pc], cpu.sp, cpu.processorCycles))
        if cpu.pc == L('WAITFRAME'): frames.append(cpu.processorCycles - t0)
    cpu.step()
    while stack and cpu.sp > stack[-1][1]:
        n, _, t = stack.pop()
        if n not in ('BLIT', 'WAITFRAME'): print('  ' * len(stack) + n, cpu.processorCycles - t)
print('whole turn', cpu.processorCycles - t0, 'frames shown after', frames)
