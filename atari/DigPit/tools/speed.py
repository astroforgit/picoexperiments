#!/usr/bin/env python3
"""Ticks per second while the hero runs (25 = every second frame) and the
CPU time of one tick.

    python3 tools/speed.py [--level N] [--at X,Y] [--stick R]
"""
import argparse, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from atari_emu import Atari, load_labels, FRAME_CYCLES

ap = argparse.ArgumentParser()
ap.add_argument('--level', type=int, default=0)
ap.add_argument('--at')
ap.add_argument('--stick', default='R')
ap.add_argument('--frames', type=int, default=200)
args = ap.parse_args()
L = load_labels(ROOT / 'gen' / 'dig.lab')
a = Atari(ROOT / 'digpit.xex'); a.boot()
a.mem.ram[load_labels(ROOT / 'gen' / 'dig.lab')['SKIPTITLE']] = 1
r = a.mem.ram
r[L['STARTLV']] = args.level
a.run_frames(100)
if args.at:
    x, y = map(int, args.at.split(','))
    r[L['HX0']], r[L['HX1']], r[L['HY0']], r[L['HY1']] = x & 255, x >> 8, y & 255, y >> 8
    r[L['HSTATE']] = 1
    a.run_frames(80)
bits = {'U': 1, 'D': 2, 'L': 4, 'R': 8}
stick = 15
for c in args.stick:
    stick &= ~bits.get(c, 0)
ticks = 0
busy = 0
cpu = a.cpu
loop = L['GAME_LOOP']
wait = L['GAME_LOOP_PACE']
start = None
worst = 0
for f in range(args.frames):
    a.set_input(stick=stick)
    t = a.next_frame
    while cpu.processorCycles < t:
        pc = cpu.pc
        if pc == loop:
            ticks += 1
            if start is not None:
                worst = max(worst, cpu.processorCycles - start)
            start = cpu.processorCycles
        a.step()
    a.next_frame += FRAME_CYCLES
    a.vblank()
print('%d ticks in %d frames (%.1f per second); longest tick %d cycles (%.2f frames)' % (
    ticks, args.frames, ticks * 50 / args.frames, worst, worst / FRAME_CYCLES))
