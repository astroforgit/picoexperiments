#!/usr/bin/env python3
"""Headless test runs: a robot flies the river; prints speed and events,
saves pictures.   play.py OUTDIR [--frames N] [--shots a,b,c] [--section N]
[--god]  (--god: crashes are ignored)"""
import argparse
import sys
from pathlib import Path
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from atari_emu import Atari, load_labels  # noqa: E402

XB, YB = 48, 56


def font(a):
    """The emulator has no ROM: a rough character set at $E000."""
    from PIL import Image, ImageDraw, ImageFont
    f = ImageFont.load_default(9)
    for i in range(64):
        im = Image.new('1', (8, 8))
        ImageDraw.Draw(im).text((1, -2), chr(32 + i), 1, font=f)
        for y in range(8):
            a.mem.ram[0xE000 + i * 8 + y] = sum(128 >> x for x in range(8) if im.getpixel((x, y)))


class Robot:
    """Steers to the middle of the free water ahead, shoots what is in line."""
    def __init__(self, a, L, throttle=''):
        self.a, self.L = a, L
        self.mask = {'': 15, 'up': 14, 'down': 13}[throttle]

    def __call__(self, frame):
        r, L = self.a.mem.ram, self.L
        if r[L['WAITING']]:
            return dict(stick=14)
        kx, top = r[L['KX']], r[L['RINGTOP']]
        lo, hi = 0, 255
        for sy in range(100, 176, 6):
            y = (top + sy) & 255
            a, b = r[L['XL'] + y], r[L['XR'] + y]
            if r[L['IL'] + y]:
                il, ir = r[L['IL'] + y], r[L['IR'] + y]
                a, b = (a, il) if kx < (il + ir) // 2 else (ir, b)
            lo, hi = max(lo, a), min(hi, b)
        goal = (lo + hi) // 2
        best = -1
        for i in range(6, 16):
            t, x, y = (r[L[n] + i] for n in ('OTYPE', 'OX', 'OY'))
            if t == 4 and YB < y < 225 and y > best and lo + 6 < x < hi - 6:
                goal, best = x, y
        s, fire = 15, 1
        for i in range(6, 16):
            t, x, y = (r[L[n] + i] for n in ('OTYPE', 'OX', 'OY'))
            if t == 4 and abs(x - kx) < 10 and y < 206:
                fire = 0
        if kx < goal - 1:
            s &= ~8
        elif kx > goal + 1:
            s &= ~4
        return dict(stick=s & self.mask, trig=fire)


def boot():
    a = Atari(ROOT / 'bikini-ace.xex')
    L = load_labels(ROOT / 'gen' / 'kestrel.lab')
    a.boot()
    font(a)
    return a, L


def main():
    p = argparse.ArgumentParser()
    p.add_argument('out')
    p.add_argument('--frames', type=int, default=1500)
    p.add_argument('--shots', default='')
    p.add_argument('--section', type=int, default=0)
    p.add_argument('--god', action='store_true')
    p.add_argument('--throttle', default='', choices=['', 'up', 'down'])
    g = p.parse_args()
    out = Path(g.out)
    out.mkdir(parents=True, exist_ok=True)
    a, L = boot()
    r = a.mem.ram
    a.run_frames(60)
    a.screenshot(out / 'title.png')
    a.run_frames(5, lambda f: dict(trig=1))
    if g.section:
        a.run_frames(40)
        r[L['SECTION']] = g.section
        r[L['KSTATE']] = 2
        r[L['LIVES']] += 1
        a.run_frames(60)
    if g.god:
        r[L['CRASH']] = 0x60            # RTS
    robot = Robot(a, L, g.throttle)
    shots = {int(s) for s in g.shots.split(',') if s}
    last, t0 = None, r[L['TICK']]
    steps = 0
    for f in range(g.frames):
        a.run_frames(1, robot)
        steps += (r[L['TICK']] - t0) & 255
        t0 = r[L['TICK']]
        now = (r[L['LIVES']], r[L['SECTION']])
        if now != last:
            score = ''.join(f'{r[L["SCORE"] + i]:02x}' for i in range(3))
            print(f'frame {f}: lives {now[0]} section {now[1]} score {score} fuel {r[L["FUEL1"]]}')
            last = now
        if f in shots:
            a.screenshot(out / f'f{f}.png')
    print(f'{steps} game steps in {g.frames} TV frames')


if __name__ == '__main__':
    main()
