#!/usr/bin/env python3
"""The cartridge: it starts whichever bank is switched on (also after RESET), loads the same as the XEX, byte by byte, and the
game flies with the route in the cartridge.   test_cart.py"""
import struct, sys
from pathlib import Path
import numpy as np
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from atari_emu import load_labels
from fastemu import FastAtari
L = load_labels(ROOT / 'gen' / 'kosmotronik.lab')
data = (ROOT / 'kosmotronik.car').read_bytes()
rom = data[16:]
assert len(rom) == 1 << 20 and data[:8] == b'CART\0\0\0\x2a' and int.from_bytes(data[8:12], 'big') == sum(rom)
# what the video memory must hold
s, want, p = (ROOT / 'gen' / 'stream.bin').read_bytes(), np.full(1 << 19, -1), 0
while p < len(s):
    kind, lo, hi, n = struct.unpack_from('<BHBH', s, p)
    at = lo | hi << 16
    if kind == 1:
        want[at:at + n] = np.frombuffer(s[p + 6:p + 6 + n], np.uint8); p += 6 + n
    else:
        to = s[p + 7] | s[p + 8] << 8 | s[p + 9] << 16
        for i in range(s[p + 6] + 1): want[to + i * n:to + i * n + n] = want[at:at + n]
        p += 10


def at_start(a):
    a.m.stop_pc = L['START']
    for n in range(400):
        if a.m.pc == L['START']: break
        a.run_frames(1)
    else: raise SystemExit(f'it does not start, ${a.m.pc:04x}')
    a.m.stop_pc = -1
    v = np.asarray(a.vram).astype(int)
    assert (v[want >= 0] == want[want >= 0]).all(), 'the video memory is wrong'
    return n


xex, p, program = (ROOT / 'kosmotronik.xex').read_bytes(), 2, []       # (the gaps between its pieces do not matter)
while p < len(xex):
    lo, hi = struct.unpack_from('<HH', xex, p)
    program.append((lo, xex[p + 4:p + 5 + hi - lo])); p += 5 + hi - lo
last = max(i for i, (lo, _) in enumerate(program) if lo == 0x2e2)
program = [(lo, d) for lo, d in program[last + 1:] if 0x2000 <= lo < 0x8c00]
assert sum(len(d) for _, d in program) > 20000
x = FastAtari(ROOT / 'kosmotronik.xex'); x.boot(); at_start(x)
for bank in (127, 0, 1):
    a = FastAtari(ROOT / 'kosmotronik.xex'); a.boot(ROOT / 'kosmotronik.car')
    a.m.cart = bank
    assert rom[bank * 8192 + 0x1ffc] == 0, 'no cartridge for the OS'
    a.m.pc = int.from_bytes(rom[bank * 8192 + 0x1ffa:][:2], 'little')
    n, r = at_start(a), a.mem.ram
    assert a.m.cart == 1 and all(r[i:i + len(d)] == d for i, d in program)
    route = L['ROUTE_END_'] - 0xa000
    assert rom[8192:8192 + route] == bytes(x.mem.ram[0xa000:0xa000 + route])
    a.run_frames(300); r[L['JUMPTO']] = 2; a.run_frames(1500)
    print(f'bank {bank}: loaded after {n} frames, memory the same; flight: mode {r[L["MODE"]]}, obstacle {r[L["RUN_IDX"]]}')
    assert r[L['MODE']] == 1 and r[L['RUN_IDX']] >= 10 and a.m.cart == 1
    # the easy level: a bank here, the other half changes places in the program file
    size = L['RT_LEVEL_END'] - 0xa000
    both = []
    for m in (a, x):
        q = m.mem.ram
        for level in (1, 0, 1):
            m.m.in_vbi = 1; q[L['LEVEL']] = level; m.call(L['COURSE_SET']); m.m.in_vbi = 0
        now = rom[m.m.cart * 8192:][:route] if m is a else bytes(q[0xa000:0xa000 + route])
        both.append(now)
        m.m.in_vbi = 1; q[L['LEVEL']] = 0; m.call(L['COURSE_SET']); m.m.in_vbi = 0
    assert a.m.cart == 1 and both[0] == both[1] and both[0][size:] == rom[8192 + size:8192 + route] and both[0][:size] != rom[8192:8192 + size]
    assert bytes(x.mem.ram[0xa000:0xa000 + route]) == rom[8192:8192 + route]
