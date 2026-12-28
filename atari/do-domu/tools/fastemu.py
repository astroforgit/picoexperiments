"""tools/atari_emu.py with its processor and blitter in C (tools/fastemu.c, built with gcc on first use).

Same memory, pictures and timing; run_frames is some hundred times faster.
Copied from atari/lich/tools.
"""
import ctypes
import struct
import subprocess
import sys
import tempfile
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np
from atari_emu import FRAME_CYCLES, Atari, load_labels

HERE = Path(__file__).resolve().parent
P8 = ctypes.POINTER(ctypes.c_ubyte)


class Machine(ctypes.Structure):
    _fields_ = [(n, ctypes.c_int64) for n in ('cycles', 'next_frame', 'blit_until', 'frame')] + [
        (n, ctypes.c_int32) for n in ('pc', 'a', 'x', 'y', 'sp', 'p', 'bank', 'memc', 'csel', 'psel', 'random',
                                      'skstat', 'kbcode', 'in_vbi', 'error', 'stop_pc', 'cart', 'consol', 'frame_len')] + [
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
            self.mem.ram[0x224:0x226] = b'\x62\xe4'                # the OS's own deferred interrupt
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
        m.frame_len = FRAME_CYCLES if self.pal else 262 * (114 - 9)    # without refresh, ANTIC DMA off
        if rom:
            m.rom = as_c(rom)
            self.rom = rom
        self.m, self.lib = m, library()

    def run_frames(self, n, inputs=None):
        m = self.m
        for _ in range(n if inputs else 1):
            if inputs:
                self.set_input(**inputs(self.frame))
            m.skstat, m.kbcode, m.consol = self.skstat, self.kbcode, self.consol
            self.mem.ram[0x278], self.mem.ram[0x284] = self.in_stick, self.in_trig0    # the OS's shadows
            err = self.lib.frames(ctypes.byref(m), 1 if inputs else n)
            self.frame, self.bank = m.frame, m.bank
            self.cpu.pc = m.pc
            if err:
                raise AssertionError(f'machine stopped: {err:#x} pc=${m.pc:04x}')

