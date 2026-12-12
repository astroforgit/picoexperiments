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
import media    # noqa: E402

FIRST_SCRIPT = 138          # OPEN.ICC

# G as the scripts first see it: the exe image plus what kx.exe's start-up
# (KX.CFG, video / sound detection) writes; 0x14A9 = 1 skips the code-wheel
# check (WHEEL.ICC); 0x8 = 0: no opening (OPEN.ICC), it is a separate XEX
# (tools/intro.py), the cartridge starts at the title; 0x1482 = 1 lets a
# key skip the opening (OPEN.ICC fn_0a7c; else only OMAKE.ICC, the bonus
# gallery, reads it: all its entries unlocked).  Taken from a tools/pctrace.py run.
G_PATCH = {0x0: 0x00, 0x1: 0x00, 0x3: 0x07, 0x4: 0x01, 0x5: 0x01, 0x6: 0x01, 0x8: 0x00, 0x10: 0x00, 0x1a: 0x00, 0x1c: 0x01, 0x1d: 0x02, 0x1e: 0x09, 0x1f: 0x02, 0x7d8: 0x8a, 0x7d9: 0x00, 0x800: 0x28, 0x804: 0x50, 0x806: 0x04, 0x808: 0x04, 0x80f: 0x00, 0x131e: 0xc9, 0x131f: 0x33, 0x1354: 0x05, 0x1368: 0xff, 0x1369: 0xff, 0x1440: 0x01, 0x1442: 0x01, 0x1444: 0x09, 0x1457: 0x23, 0x1482: 0x01, 0x1483: 0x01, 0x14a9: 0x01, 0x14cc: 0x12, 0x14cd: 0x3c, 0x14ce: 0x52, 0x14cf: 0x5b, 0x14d6: 0x12, 0x14d7: 0x30, 0x14d8: 0x12, 0x14d9: 0x35}


def ginit():
    g = bytearray(kxvm.gdata())
    for o, v in G_PATCH.items():
        g[o] = v
    return bytes(g)


# Byte patches to the original scripts: {script: [(code offset, old, new)]}.
# "Exit to MSDOS" becomes "Credits" (texts 0x15f5 / 0x1617 / 0x1a2e in
# tools/media.py): SETUP.ICC fn_0520 calls e0 (nothing) in place of f0
# (exit) after its popup; START.ICC's title menu calls f2 (the credits
# popup, src/hosts.asm) and goes back to the menu.  Script 67 (the tavern
# attack) shows picture 245 (KXPIC3 entry 0, the attack) only when G[9]
# (set by kx.exe for the J / S versions; the English release skips it):
# its "if not G[9] goto" goes on to the picture either way here.
SCRIPT_PATCH = {
    67: [(0x2465, 'eacc24', 'e96824')],
    147: [(0x555, 'f0', 'e0')],
    139: [(0x37e, 'e0c51961f0bd6100c6bc', 'e0c51961f2c6bce3b103')],
}
# ... and in their data: {script: [(offset, old, new)]}.  SETUP.ICC's
# item -> action table for no sound card (G[0x1A] = 0) sends the last
# item, after Message Font, to Message Font again: to case 9 (fn_0520).
DATA_PATCH = {
    147: [(0x38, '08', '09')],
}


def patched(i, s):
    if i not in SCRIPT_PATCH and i not in DATA_PATCH:
        return s
    x = bytearray(s.d)
    for o, old, new in SCRIPT_PATCH.get(i, ()):
        old, new = bytes.fromhex(old), bytes.fromhex(new)
        p = s.code + o
        assert x[p:p + len(old)] == old and len(old) == len(new), (i, hex(o))
        x[p:p + len(old)] = new
    s = icp.Script(bytes(x), s.name)
    data = s.data_init[0]
    for o, old, new in DATA_PATCH.get(i, ()):
        old, new = bytes.fromhex(old), bytes.fromhex(new)
        assert data[o:o + len(old)] == old, (i, hex(o))
        data[o:o + len(old)] = new
    return s


def pack(cart, first_bank):
    """Place directory + scripts; returns (dir_bank, bytes used)."""
    comp = [kxc.compile_script(patched(i, s)) for i, s in icp.load_all()]
    dir_bank = next(b for b in range(first_bank, 256) if cart.fill[b] == 0)
    # the VM reads it at $8000; media.place puts its directories in the same
    # bank (media.PIC_DIR .. DIR_END): no script code before that end
    assert 16 * len(comp) <= media.PIC_DIR
    cart.fill[dir_bank] = media.DIR_END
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
