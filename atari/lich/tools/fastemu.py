"""tools/emu.py with its processor and blitter in C (tools/fastemu.c, built with gcc on first use).

Same memory, pictures and timing; run_frames is some hundred times faster.  Loading still runs
in Python.  `python3 tools/fastemu.py` plays the same input on both and compares all memory.
"""
import ctypes
import struct
import subprocess
import sys
import tempfile
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from emu import FRAME_CYCLES, Atari, load_labels

HERE = Path(__file__).resolve().parent
P8 = ctypes.POINTER(ctypes.c_ubyte)


class Machine(ctypes.Structure):
    _fields_ = [(n, ctypes.c_int64) for n in ('cycles', 'next_frame', 'blit_until', 'frame')] + [
        (n, ctypes.c_int32) for n in ('pc', 'a', 'x', 'y', 'sp', 'p', 'bank', 'memc', 'csel', 'psel', 'random',
                                      'skstat', 'kbcode', 'in_vbi', 'error', 'stop_pc', 'cart')] + [
        (n, P8) for n in ('ram', 'vram', 'vregs', 'palette', 'rom')]


def library():
    src = HERE / 'fastemu.c'
    out = Path(tempfile.gettempdir()) / f'fastemu-{src.stat().st_mtime_ns}.so'
    if not out.exists():
        part = out.with_suffix(f'.{np.random.randint(1 << 30)}')
        subprocess.run(['gcc', '-O2', '-w', '-shared', '-fPIC', '-o', str(part), str(src)], check=True)
        part.replace(out)
    return ctypes.CDLL(str(out))


class FastAtari(Atari):
    m = None

    def boot(self, car=None):
        """Load the program, or start the cartridge file car."""
        rom = None
        if car:
            rom = bytearray(Path(car).read_bytes()[16:])
            run, _, _, init = struct.unpack('<HBBH', rom[127 * 8192 + 0x1ffa:][:6])
            self.set_input()
            assert rom[127 * 8192 + init - 0xa000] == 0x60      # (nothing to do before the start)
            self.cpu.sp, self.cpu.pc = 0xff, run
            self.next_frame = self.cpu.processorCycles + FRAME_CYCLES
        else:
            super().boot()
        cpu, m = self.cpu, Machine()
        as_c = lambda buf: ctypes.cast((ctypes.c_ubyte * len(buf)).from_buffer(buf), P8)
        m.ram, m.vregs = as_c(self.mem.ram), as_c(self.vregs)
        m.vram, m.palette = (x.ctypes.data_as(P8) for x in (self.vram, self.palette))
        for n in ('pc', 'a', 'x', 'y', 'sp', 'p'):
            setattr(m, n, getattr(cpu, n))
        for n in ('bank', 'memc', 'csel', 'psel', 'random', 'frame', 'next_frame'):
            setattr(m, n, getattr(self, n))
        m.cycles, m.blit_until, m.in_vbi, m.stop_pc = cpu.processorCycles, self.blit_busy_until, self.in_vbi, -1
        m.cart = 127 if car else 255
        if rom:
            m.rom = as_c(rom)
            self.rom = rom
        self.m, self.lib = m, library()

    def run_frames(self, n, inputs=None):
        m = self.m
        for _ in range(n if inputs else 1):
            if inputs:
                self.set_input(**inputs(self.frame))
            m.skstat, m.kbcode = self.skstat, self.kbcode
            err = self.lib.frames(ctypes.byref(m), 1 if inputs else n)
            self.frame, self.bank = m.frame, m.bank
            self.cpu.pc = m.pc
            if err:
                raise AssertionError(f'machine stopped: {err:#x} pc=${m.pc:04x}')


if __name__ == '__main__':
    import time
    import shot
    xex = HERE.parent / 'lich.xex'
    pair, spent = [], []
    for cls in (Atari, FastAtari):
        a = cls(xex)
        a.cpu.cycletime = list(a.cpu.cycletime)
        a.cpu.cycletime[0xCE] = 6           # DEC abs: py65 counts 3
        a.boot()
        t = time.time()
        for st in '80,f,90,f,20,f,20,f,20,f,20,f,20,f,20,r3,d3,l3,u3,f,20,l,20,r4,_,20,l'.split(','):
            shot.step(a, st)
        spent.append(time.time() - t)
        pair.append(a)
    a, b = pair
    assert a.frame == b.frame and abs(a.cpu.processorCycles - b.m.cycles) < 40, (a.cpu.processorCycles, b.m.cycles)     # (within the last instructions)
    top = b.m.sp                        # what lies below the stack pointer is left over from calls
    odd = [i for i in range(65536) if a.mem.ram[i] != b.mem.ram[i] and not 0x100 <= i <= 0x100 + top]
    assert not odd, [(hex(i), a.mem.ram[i], b.mem.ram[i]) for i in odd[:12]]
    assert (a.vram == b.vram).all() and (a.palette == b.palette).all()
    print(f'PASS both machines agree after {a.frame} frames; {spent[0]:.1f} s and {spent[1]:.2f} s')
