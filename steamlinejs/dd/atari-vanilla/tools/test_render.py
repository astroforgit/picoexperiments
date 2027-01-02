#!/usr/bin/env python3
"""The renderer draws only what has changed. Here every picture of a fight is
compared with the same picture drawn from nothing: what the display list
shows, line by line, the players and the colours.
test_render.py [mission section [pictures [frames before]]]"""
import random
import sys
from cycles import LEGAL, Mem, machine
from py65.devices.mpu6502 import MPU


def copy(m):
    n = Mem(m)
    n.bank = m.bank
    return n


def shown(m, L, scr):
    """Everything the television gets from screen SCR."""
    out, p, line = [], 0x2000 + scr * 0x800, 0
    dl = []
    at = 0
    while True:
        op = m[p]
        p += 1
        if op == 0x41:
            break
        if op & 15 == 0:
            dl.append((op, b''))
            continue
        old = at
        if op & 0x40:
            at = m[p] | m[p + 1] << 8
            p += 2
        n = 40 if op & 0x10 else 32
        assert op & 0x40 or old == at and op & 0x1F == 0x1E or len(dl) > 190, 'lines are 40 bytes apart'
        dl.append((op & 0xBF, bytes(m[at + 3:at + 36] if n == 40 else m[at:at + n])))     # (the rest is beside the picture)
        at += n
    assert not any(x[0] & y[0] & 0x80 for x, y in zip(dl, dl[1:])), 'two colour changes on lines next to each other'
    pm = [bytes(m[0x2400 + scr * 0x800 + 256 * k:][:256]) for k in range(4)]
    bands = m[L['rowband'] + 4 * (m[L['r_rows']] - 1)] + 1
    col = [bytes(m[base + scr * 32:][:bands]) for base in (0x3F00, 0x3F40, 0x3F80)]
    return dl, pm, col, bytes(m[L['hpos'] + 4 * scr:][:4]), m[L['hscr'] + scr]


def call(m, pc, nmi=None, rnd=None):
    """A subroutine; with NMI the vertical blank and the colour changes
    interrupt it at random places."""
    c = MPU(memory=m)
    c.sp = 0xA0
    m[0x1A1], m[0x1A2] = 0xFF, 0x0A
    c.pc = pc
    c.p = 0x30
    due = rnd.randrange(800) if nmi else 1 << 60
    extra = 0
    while c.pc != 0x0B00:
        c.step()
        if c.processorCycles > due:
            t, back = c.processorCycles, c.pc
            m[0xD40F] = rnd.choice((0x40, 0x80))
            for v in (back >> 8, back & 255, c.p):
                m[0x100 + c.sp] = v
                c.sp -= 1
            c.pc = nmi
            sp = c.sp
            while not (m[c.pc] == 0x40 and c.sp == sp):
                assert m[c.pc] in LEGAL, f'illegal opcode at ${c.pc:04x}, bank {m.bank}'
                c.step()
            c.step()
            extra += c.processorCycles - t
            due = c.processorCycles + rnd.randrange(1500)
    return c.processorCycles - extra


def main():
    arg = [int(v) for v in sys.argv[1:]]
    ms, sc, pics, before = arg + [0, 0, 150, 120][len(arg):]
    a, c, m, L, tick = machine(ms, sc, before)
    n = bad = 0
    rnd = random.Random(7)
    layouts, worst = set(), 0
    idle = 0
    skip = 2                                    # the pictures the snapshot has cut in two
    while n < pics and idle < 400:              # (400 ticks without a picture)
        idle += tick()
        if c.pc == 0xA000 and m.bank == 21 and skip:
            skip -= 1
        elif c.pc == 0xA000 and m.bank == 21:
            old = copy(m)
            b = m[L['back']]
            old[L['b_ok'] + b] = 0
            old[L['t_back']] = 9
            for x in range(256):
                old[L['dirty0'] + 256 * b + x] = 255
            for x in range(64):
                old[L['rowd0'] + 64 * b + x] = 3
            old[L['col_dirty']] = 3
            new = copy(m)
            plain = copy(m)
            worst = max(worst, call(plain, 0xA000))
            call(new, 0xA000, L['nmi'], rnd)
            call(old, 0xA000)
            x, y = shown(new, L, b), shown(old, L, b)
            layouts.add((new[L['r_top']], new[L['r_x']], new[L['r_fy']]))
            if x != y:
                bad += 1
                what = [('display', 'players', 'colours', 'hpos', 'hscrol')[k] for k in range(5) if x[k] != y[k]]
                lines = [k for k, (p, q) in enumerate(zip(x[0], y[0])) if p != q]
                print(f'picture {n}: differs in {what} lines {lines[:12]}')
                for k in lines[:3]:
                    print('   ', *(f'byte {i}: {p} not {q}' for i, (p, q) in enumerate(zip(x[0][k][1], y[0][k][1])) if p != q))
                if bad > 5:
                    break
            n += 1
            idle = 0
    print(f'level {ms}-{sc}: {n} pictures, {len(layouts)} scroll places, slowest {worst} cycles, {bad} wrong')
    return bad


if __name__ == '__main__':
    sys.exit(bool(main()))
