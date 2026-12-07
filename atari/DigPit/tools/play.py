#!/usr/bin/env python3
"""Drive the hero with a stick script and log/save what happens.

    python3 tools/play.py [--level N] [--at X,Y] "R60 DR20 U40 W25 F5" [--every N]

Commands: a direction (U D L R UL UR DL DR) or W (wait) followed by frames;
F = fire.  Saves gen/shots/play_NNN.png at the end of each command.
"""
import argparse, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from atari_emu import Atari, load_labels

BITS = {'U': 1, 'D': 2, 'L': 4, 'R': 8}
STATES = ['ground', 'air', 'ladder', 'rope', 'rslide', 'dead']


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('script')
    ap.add_argument('--level', type=int, default=0)
    ap.add_argument('--at')
    ap.add_argument('--every', type=int, default=0)
    ap.add_argument('--quiet', action='store_true')
    ap.add_argument('--poke', action='append', default=[], help='LABEL=value')
    args = ap.parse_args()
    L = load_labels(ROOT / 'gen' / 'dig.lab')
    a = Atari(ROOT / 'digpit.xex')
    a.boot()
    a.mem.ram[load_labels(ROOT / 'gen' / 'dig.lab')['SKIPTITLE']] = 1
    r = a.mem.ram
    r[L['STARTLV']] = args.level
    a.run_frames(90)
    if args.at:
        x, y = map(int, args.at.split(','))
        r[L['HX0']], r[L['HX1']], r[L['HY0']], r[L['HY1']] = x & 255, x >> 8, y & 255, y >> 8
        r[L['HSTATE']] = 1
        a.run_frames(60)                # the cache catches up with the camera
    for pk in args.poke:
        k, v = pk.split('=')
        r[L[k.upper()]] = int(v, 0)
    shots = ROOT / 'gen' / 'shots'
    shots.mkdir(parents=True, exist_ok=True)

    def info():
        return 'x=%d y=%d %s anim=%d vy=%d.%02x en=%d gold=%d' % (
            r[L['HX0']] + 256 * r[L['HX1']], r[L['HY0']] + 256 * r[L['HY1']],
            STATES[r[L['HSTATE']]] if r[L['HSTATE']] < 6 else r[L['HSTATE']],
            r[L['HANIM']], r[L['HVY1']], r[L['HVY0']], r[L['HENERGY']], r[L['HGOLD']])
    n = 0
    for cmd in args.script.split():
        d = cmd.rstrip('0123456789')
        frames = int(cmd[len(d):] or 1)
        stick = 15
        trig = 0
        for ch in d:
            if ch in BITS:
                stick &= ~BITS[ch]
            if ch == 'F':
                trig = 1
        for f in range(frames):
            a.run_frames(1, lambda _: {'stick': stick, 'trig': trig})
            if args.every and a.frame % args.every == 0 and not args.quiet:
                print('  f%d %s' % (a.frame, info()))
        a.set_input()
        a.screenshot(shots / ('play_%03d.png' % n), 2)
        print('%-6s -> %s   (play_%03d.png)' % (cmd, info(), n))
        n += 1


if __name__ == '__main__':
    main()
