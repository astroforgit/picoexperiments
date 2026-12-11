#!/usr/bin/env python3
"""Pack the compiled scripts for the cartridge (used by tools/build.py).

Every script's bytecode sits whole in one bank with its code references made
absolute; its data (+ pointer offset list) likewise.  The directory bank
holds 16 bytes per script:
  code bank, entry (word), data bank, data address (word), data length
  (word), pointer count, 7 spare
"""
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icp      # noqa: E402
import kxc      # noqa: E402
import kxvm     # noqa: E402

FIRST_SCRIPT = 138          # OPEN.ICC

# G as the scripts first see it: the exe image plus what kx.exe's start-up
# (KX.CFG, video / sound detection) writes; 0x14A9 = 1 skips the code-wheel
# check (WHEEL.ICC).  Taken from a tools/pctrace.py run.
G_PATCH = {0x0: 0x00, 0x1: 0x00, 0x3: 0x07, 0x4: 0x01, 0x5: 0x01, 0x6: 0x01, 0x8: 0x00, 0x10: 0x00, 0x1a: 0x00, 0x1c: 0x01, 0x1d: 0x02, 0x1e: 0x09, 0x1f: 0x02, 0x7d8: 0x8a, 0x7d9: 0x00, 0x800: 0x28, 0x804: 0x50, 0x806: 0x04, 0x808: 0x04, 0x80f: 0x00, 0x131e: 0xc9, 0x131f: 0x33, 0x1354: 0x05, 0x1368: 0xff, 0x1369: 0xff, 0x1440: 0x01, 0x1442: 0x01, 0x1444: 0x09, 0x1457: 0x23, 0x1483: 0x01, 0x14a9: 0x01, 0x14cc: 0x12, 0x14cd: 0x3c, 0x14ce: 0x52, 0x14cf: 0x5b, 0x14d6: 0x12, 0x14d7: 0x30, 0x14d8: 0x12, 0x14d9: 0x35}


def ginit():
    g = bytearray(kxvm.gdata())
    for o, v in G_PATCH.items():
        g[o] = v
    return bytes(g)


def pack(cart, first_bank):
    """Place directory + scripts; returns (dir_bank, bytes used)."""
    comp = [kxc.compile_script(s) for _, s in icp.load_all()]
    dir_bank = next(b for b in range(first_bank, 256) if cart.fill[b] == 0)
    cart.fill[dir_bank] = 16 * len(comp)          # the VM reads it at \$8000
    d = bytearray(16 * len(comp))
    used = 0
    for i, c in enumerate(comp):
        bank, addr = cart.reserve(len(c['code']), first_bank)
        code, entry = kxc.relocate(c, addr)
        cart.fill_at(bank, addr, code)
        assert len(c['ptrs']) < 256
        blob = c['data'] + b''.join(struct.pack('<H', p) for p in c['ptrs'])
        dbank, daddr = cart.add_whole(blob or b'\0', first_bank)
        struct.pack_into('<BHBHHB', d, 16 * i, bank, entry, dbank, daddr, len(c['data']),
                         len(c['ptrs']))
        used += len(code) + len(blob)
    cart.fill_at(dir_bank, 0x8000, d)
    return dir_bank, used + len(d)
