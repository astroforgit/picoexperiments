"""tools/atari_emu.py with its processor and blitter in C (tools/fastemu.c, built with gcc on first use).

Same memory, pictures and timing; run_frames is some hundred times faster.
From atari/do-domu/tools; here the blitter runs beside the processor and knows modes 0 to 5.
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


def font():
    """A stand-in for the letters of the system ROM (which is not in this repository)."""
    from PIL import Image, ImageDraw, ImageFont
    f, out = ImageFont.load_default(), bytearray(1024)
    for c in range(32, 127):
        im = Image.new('1', (8, 11))
        ImageDraw.Draw(im).text((1, 0), chr(c), fill=1, font=f)
        a = np.array(im)[2:10]
        code = c - 32 if c < 96 else c
        out[code * 8:code * 8 + 8] = np.packbits(a, axis=1).tobytes()
    return bytes(out)


FONT = font()


class Machine(ctypes.Structure):
    _fields_ = [(n, ctypes.c_int64) for n in ('cycles', 'next_frame', 'blit_time', 'frame', 'blit_clocks', 'blit_blocks')] + [
        (n, ctypes.c_int32) for n in ('pc', 'a', 'x', 'y', 'sp', 'p', 'bank', 'memc', 'csel', 'psel', 'random',
                                      'skstat', 'kbcode', 'in_vbi', 'error', 'stop_pc', 'cart', 'consol', 'frame_len', 'blit_on', 'blit_addr')] + [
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
        """Start the cartridge file car, or load the program as DOS does; the INI routines run on the C processor."""
        cpu, m = self.cpu, Machine()
        as_c = lambda buf: ctypes.cast((ctypes.c_ubyte * len(buf)).from_buffer(buf), P8)
        ram = self.mem.ram
        m.ram, m.vregs = as_c(ram), as_c(self.vregs)
        m.vram, m.palette = (x.ctypes.data_as(P8) for x in (self.vram, self.palette))
        m.cart, m.p, m.stop_pc = 255, 0x30, -1
        m.frame_len = FRAME_CYCLES if self.pal else 262 * (114 - 9)    # without refresh, ANTIC DMA off
        m.next_frame = m.frame_len
        self.m, self.lib = m, library()
        ram[0x224:0x226] = b'\x62\xe4'
        ram[0xe000:0xe400] = FONT
        self.set_input()
        if car:
            self.rom = bytearray(Path(car).read_bytes()[16:])
            m.rom, m.cart, m.sp = as_c(self.rom), 127, 0xff
            m.pc = int.from_bytes(self.rom[128 * 8192 - 6:][:2], 'little')
            return
        d, p, run = self.xex, 0, None
        while p < len(d):
            s = int.from_bytes(d[p:p + 2], 'little'); p += 2
            if s == 0xffff:
                continue
            e = int.from_bytes(d[p:p + 2], 'little'); p += 2
            chunk = d[p:p + e - s + 1]; p += e - s + 1
            if s == 0x2e2:
                self.call(int.from_bytes(chunk, 'little'))
            elif s == 0x2e0:
                run = int.from_bytes(chunk, 'little')
            else:
                ram[s:e + 1] = chunk
        m.sp, m.pc = 0xff, run

    def call(self, addr, limit=3000):
        """One subroutine, until it returns; interrupts run as they come.  Returns its cycles."""
        m, ram = self.m, self.mem.ram
        keep = m.pc, m.sp
        ram[0x1fe:0x200] = b'\xfe\xff'
        m.sp, m.pc, m.stop_pc, start = 0xfd, addr, 0xffff, m.cycles
        for _ in range(limit):
            self.run_frames(1)
            if m.pc == 0xffff:
                break
        else:
            raise AssertionError(f'${addr:04x} does not return')
        m.stop_pc = -1
        m.pc, m.sp = keep
        return m.cycles - start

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

