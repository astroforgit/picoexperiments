#!/usr/bin/env python3
"""Run the cartridge's 6502 VM in the headless emulator and answer every
host call that has no 6502 routine yet from a reference trace
(tools/pctrace.py), checking the call sequence like tools/kxcheck.py does
for the Python model.  Host calls that have a routine run it, and are
checked too (their results stand).

    python3 tools/vmtest.py gen/trace1.txt [frames [call ...]]
(screenshots gen/vm_<call>.png before the given host calls)
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from emu import Atari, load_labels      # noqa: E402
import kxcheck                          # noqa: E402

G_BASE = 0xD800
LOOSE = {0xE8, 0x7B}       # E8: no KX.CRD file; 7B: save handles differ
HDS, GOFF = kxcheck.HDS, kxcheck.GOFF


class Replay:
    def __init__(self, a, lab, trace):
        self.a, self.lab, self.trace = a, lab, trace
        self.pos = 0
        self.sbase = {}
        self.shadow = bytearray(0x10000)
        self.log = []
        self.err = None
        self.done = False
        self.halted = False
        self.shots = set()
        self.keys = []

    def zp(self, a, n=1):
        r = self.a.mem.ram
        return int.from_bytes(r[a:a + n], 'little')

    def cur_script(self):
        ctxsp = self.zp(self.lab['CTXSP'])
        return self.a.mem.ram[0x0300 + ctxsp - 16]

    def on_call(self, a):
        """host_call entry: check every call; implemented ones run."""
        L = self.lab
        n = self.zp(L['HNUM'], 2)
        if n in self.impl:
            if not self.check(a, n):
                return self.stop()
            self.feed(n)
            self.pos += 1
        return False

    def feed(self, n):
        """Queue the key presses that give the PC's result."""
        t, fn, pargs, ret, gd = self.trace[self.pos]
        g = dict(gd)
        self.a.mem.ram[self.lab['DBG_KEY']] = 0x10 if n == 0x93 else 0   # accept the name
        if n == 0x6A:
            sel = g.get(GOFF + 0x132A, pargs[4] & 0xFF)
            first = pargs[4] & 0xFF
            q = [0, 0]
            if sel != 0xFF:
                for _ in range((sel - first) % 16):
                    q += [2, 0]
            q += [(ret or 0) & 0xFF, 0, 0]
            self.keys = q
        elif 0xC8 <= n <= 0xCC:             # dialogue: Enter for every page
            self.keys = [0, 0, 0x10, 0, 0] * 40
        elif n in (0x66, 0x6E, 0x6F):
            self.keys = [(ret or 0) & 0xFF, 0]

    def on_key(self, a):
        k = self.keys.pop(0) if self.keys else 0
        a.cpu.a = k
        a.cpu.p = (a.cpu.p & 0x7D) | (0 if k else 2) | (k & 0x80)   # as lda
        a.cpu.pc = a.cpu.stPopWord() + 1        # rts
        return True

    def check(self, a, n):
        L = self.lab
        argc = self.zp(L['HARGC'])
        args = [self.zp(L['HA'] + 2 * i, 2) for i in range(min(argc, 12))]
        idx = self.cur_script()
        if self.pos >= len(self.trace):
            self.done = True
            return False
        t, fn, pargs, ret, gd = self.trace[self.pos]
        ok = fn == n and len(pargs) == argc and (n in LOOSE or all(
            kxcheck.arg_ok(va, pa) for va, pa in zip(args, pargs[:12])))
        if not ok:
            self.err = (f'MISMATCH at call {self.pos} (script {idx}, frame {a.frame}):\n'
                        f'  vm  {n:#x} {[hex(x) for x in args]}\n'
                        f'  pc  {fn:#x} {[hex(x) for x in pargs]}')
            return False
        self.log.append(f'{self.pos} script {idx} {n:x}' + (' *' if n in self.impl else ''))
        if self.pos in self.shots:
            a.screenshot(str(ROOT / 'gen' / f'vm_{self.pos}.png'), scale=1)
        return True

    def on_host(self, a):
        L = self.lab
        n = self.zp(L['HNUM'], 2)
        argc = self.zp(L['HARGC'])
        args = [self.zp(L['HA'] + 2 * i, 2) for i in range(min(argc, 12))]
        idx = self.cur_script()
        if not self.check(a, n):
            return self.stop()
        t, fn, pargs, ret, gd = self.trace[self.pos]
        self.pos += 1
        ram = a.mem.ram
        sb = self.zp(L['SB'], 2)
        shp = self.zp(L['SHP'], 2)
        for va, pa in zip(args, pargs):
            if (pa >> 16) == HDS and sb <= va < shp:
                self.sbase[idx] = (pa & 0xFFFF) - (va - sb)
        base = self.sbase.get(idx)
        for o, v in gd:
            self.shadow[o] = v
            if GOFF <= o < GOFF + 0x1500:
                ram[G_BASE + o - GOFF] = v
            elif base is not None and base <= o < base + shp - sb:
                ram[sb + o - base] = v
        if n == 0x63:
            name = bytes(ram[args[0]:ram.index(0, args[0])]).decode('latin-1')
            f = ROOT / name
            if f.exists():
                p = args[3] | (args[4] << 16)
                d = f.read_bytes()[p:p + args[5]]
                ram[args[2]:args[2] + len(d)] = d
        r = (ret or 0) & 0xFFFF
        if n in kxcheck.RET_TEXT:
            e = self.shadow.index(0, r)
            ram[kxcheck.TEXTBUF:kxcheck.TEXTBUF + e - r + 1] = self.shadow[r:e + 1]
            r = kxcheck.TEXTBUF
        ram[L['HRET']] = r & 0xFF
        ram[L['HRET'] + 1] = r >> 8
        a.cpu.pc = a.cpu.stPopWord() + 1        # rts
        return True

    def stop(self):
        self.a.cpu.pc = self.lab['VM_HALT']
        self.halted = True
        return True


def page_png(a, base, path):
    """An HR page of VRAM (640x200, 2 pixels a byte) as an image."""
    import numpy as np
    from PIL import Image
    b = np.array(a.vram[base:base + 64000], dtype=np.uint8).reshape(200, 320)
    img = np.stack([b >> 4, b & 15], axis=2).reshape(200, 640)
    Image.fromarray(a.palette[1][img], 'RGB').save(path)


def implemented():
    import vmgen
    return vmgen.hosts()[1]


def main():
    trace = kxcheck.load_trace(sys.argv[1])
    frames = int(sys.argv[2]) if len(sys.argv) > 2 else 400
    a = Atari(ROOT / 'kxentar.car')
    lab = load_labels(ROOT / 'gen' / 'main.lab')
    rp = Replay(a, lab, trace)
    a.hooks[lab['HOST_NONE']] = rp.on_host
    a.hooks[lab['HOST_CALL']] = rp.on_call
    a.hooks[lab['KEY_CODE']] = rp.on_key
    rp.impl = implemented()
    rp.shots = {int(x) for x in sys.argv[3:]}       # screenshots before these calls
    a.boot()
    for f in range(frames):
        a.run_frames(1)
        if rp.halted:
            break
        if a.cpu.pc == lab['VM_HALT'] or (lab['VM_HALT'] <= a.cpu.pc < lab['VM_HALT'] + 3):
            print('vm halted (scripts ended)')
            break
    if rp.err:
        print(rp.err)
    print(f'matched {rp.pos} of {len(trace)} host calls in {a.frame} frames')
    for l in rp.log[-6:]:
        print(' ', l)
    for pg in (2, 3):
        page_png(a, pg << 16, ROOT / 'gen' / f'vm_page{pg}.png')
    shot = ROOT / 'gen' / 'vmtest.png'
    a.screenshot(str(shot), scale=1)
    print(shot)


if __name__ == '__main__':
    main()
