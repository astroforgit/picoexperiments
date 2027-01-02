#!/usr/bin/env python3
"""Exact cost of every routine: the emulator plays into a fight, then a 6502
model goes on from there without interrupts and counts cycles.
cycles.py [mission section [pictures [lines]]]"""
import bisect
import random
import re
import sys
from collections import Counter
from py65.devices.mpu6502 import MPU
from bot import Bot
from build import B, BANK, GEN, OUT
import ctypes as C

rom = OUT.read_bytes()[16:]


LEGAL = {op for op, (name, _) in enumerate(MPU.disassemble) if name != '???'}


class Mem(bytearray):
    def __setitem__(self, a, v):
        if isinstance(a, slice) or not 0xA000 <= a < 0xC000 and a >> 8 != 0xD5:
            bytearray.__setitem__(self, a, v)
        elif a >> 8 == 0xD5:
            n = a & 127
            self.bank = n
            bytearray.__setitem__(self, slice(0xA000, 0xC000), rom[n * BANK:(n + 1) * BANK])


def names(lst, lo, hi):
    out = {}
    for line in (GEN / lst).read_text(errors='ignore').splitlines():
        m = re.match(r'\s*\d+ ([0-9A-F]{4})[0-9A-F ]*\t+(\w+)(?:\s|$)', line)
        if m and lo <= int(m[1], 16) < hi and '=' not in line:
            out.setdefault(int(m[1], 16), m[2])
    return out


def far_read(m, c):
    """Code of bank 7 must not read the lower half of a PRG bank directly:
    only bank 6 is in RAM there."""
    op, pc = m[c.pc], c.pc
    if op & 0x1F == 0x11:
        z = m[pc + 1]
        at = (m[z] | m[z + 1 & 255] << 8) + c.y
    elif op & 0x1F in (0x19, 0x1D, 0x0D) or op in (0xAE, 0xAC, 0xBC, 0xBE):
        at = (m[pc + 1] | m[pc + 2] << 8) + (c.y if op & 0x1F == 0x19 or op == 0xBE else 0 if op & 0x10 == 0 else c.x)
    else:
        return
    if 0x8000 <= at < 0xA000 and m[0x104] & 7 != 6 and B['PRG_LOW'] <= m.bank < B['BANK_RAM']:
        raise AssertionError(f'direct read of ${at:04x} at ${pc:04x}, NES bank {m[0x104]}')


def machine(ms, sc, frames=200):
    """A bot plays for some frames, then the model takes over: the emulator,
    the CPU, its memory, the labels and a function for one instruction."""
    a = Bot()
    a.start(ms, sc)
    a.fight(frames)
    L, c, m = a.lab, None, None
    reg = lambda r: C.c_ubyte.in_dll(a.lib, f'CPU_reg{r}').value
    while c is None or L['nmi'] <= c.pc < L['run_nmi'] or c.p & 4:      # not inside an interrupt
        a.step()
        m = Mem(a.bytes(0, 65536))
        m[0xD500 + a['hwb']] = 0
        c = MPU(memory=m)
        c.a, c.x, c.y, c.sp, c.p, c.pc = reg('A'), reg('X'), reg('Y'), reg('S'), reg('P') | 0x30, a.pc
    pa_1 = L['pa_1']
    rnd = random.Random(ms * 10 + sc)

    def tick():
        """One instruction; where the game waits for time, there is a new frame."""
        new = c.pc == pa_1
        if new:
            m[L['owed']] = 1
            if m[L['pending']]:
                m[L['pending']] = m[L['stale']] = 0
                m[L['back']] ^= 1
            m[0x3B4], m[0x505] = 64, 0x99
            if rnd.random() < .06:
                m[L['nes_buttons']] = rnd.choice((0, 1, 1, 1, 9, 5, 8, 4, 2, 0x40, 0x80, 0x81))
        assert m[c.pc] in LEGAL, f'illegal opcode {m[c.pc]:02x} at ${c.pc:04x}, bank {m.bank}'
        far_read(m, c)
        c.step()
        return new
    return a, c, m, L, tick


def main():
    arg = [int(v) for v in sys.argv[1:]]
    ms, sc, pics, lines = arg + [0, 0, 24, 45][len(arg):]
    a, c, m, L, step = machine(ms, sc)
    cost, subs, calls = Counter(), set(), Counter()
    drawn, tick = m[L['drawn']], 0
    todo = pics + 1
    while todo:
        pc = c.pc
        t = c.processorCycles
        if m[pc] == 0x20:
            to = m[pc + 1] | m[pc + 2] << 8
            subs.add((m.bank if 0xA000 <= to < 0xC000 else -1, to))
            calls[m.bank if 0xA000 <= to < 0xC000 else -1, to] += 1
        tick += step()
        cost[m.bank if 0xA000 <= pc < 0xC000 else -1, pc] += c.processorCycles - t
        if m[L['drawn']] != drawn:
            drawn = m[L['drawn']]
            if todo == pics + 1:
                cost.clear(), calls.clear()
                tick = 0
            todo -= 1
    ram = names('ram.lst', 0x1000, 0x10000)
    lists = [(B['BANK_SPR'], names('spr.lst', 0xB900, 0xC000)), (B['BANK_BG'], names('bg.lst', 0xB600, 0xC000)),
             (B['BANK_META'], names('meta.lst', 0xBE00, 0xC000)), (B['BANK_SYS'], names('sys.lst', 0xA000, 0xC000))]
    def table(bank):
        for first, t in lists:
            if bank >= first:
                return first, t
        t = {to: f'nes_{to:04x}' for b, to in subs if b == bank}
        if bank == -1:
            t.update(ram)
        return bank, t
    per, tabs = Counter(), {}
    for (bank, pc), n in cost.items():
        if bank not in tabs:
            f, t = table(bank)
            tabs[bank] = f, sorted(t), t
        f, k, t = tabs[bank]
        i = bisect.bisect_right(k, pc) - 1
        per[f, k[i] if i >= 0 else 0, t[k[i]] if i >= 0 else '?'] += n
    total = sum(cost.values())
    print(f'{pics} pictures, {tick} ticks, {total // pics} cycles a picture')
    group = Counter()
    for (f, _, _), n in per.items():
        group[next((k for k, v in sorted(B.items(), key=lambda e: -e[1]) if f >= v), 'resident')] += n
    print(', '.join(f'{k} {n // pics}' for k, n in group.most_common()))
    at_bank = Counter()
    for (bank, to), n in calls.items():
        f, k, t = tabs.get(bank, (bank, [], {}))
        at_bank[f, to] += n
    for (f, at, name), n in per.most_common(lines):
        print(f'  {n // pics:6d}  {f:3d} ${at:04x} {name:12s} {str(at_bank[f, at] / pics or "")[:5]}')


if __name__ == '__main__':
    main()
