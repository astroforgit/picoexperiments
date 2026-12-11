#!/usr/bin/env python3
"""Run the original DOS kx.exe as a reference (unicorn x86 + a small DOS).

Emulates just enough of a 386 PC for Knights of Xentar: DOS file, memory
and time services, BIOS keyboard/video, the PIT timer and keyboard IRQs and
a VGA (mode 12h, 640x480x16 planar) so screenshots can be taken.

    from pcref import PC
    pc = PC(); pc.run(seconds=5); pc.screenshot('x.png')

unicorn/capstone: pip install --target <dir> unicorn capstone, then put
<dir> on PYTHONPATH (see tools/README or the memory notes).
"""
import os
import struct
import sys
import time
from pathlib import Path

from unicorn import (Uc, UC_ARCH_X86, UC_MODE_16, UC_HOOK_INTR, UC_HOOK_CODE,
                     UC_HOOK_INSN, UcError)
from unicorn.x86_const import (UC_X86_REG_AX, UC_X86_REG_BX, UC_X86_REG_CX,
                               UC_X86_REG_DX, UC_X86_REG_SI, UC_X86_REG_DI,
                               UC_X86_REG_BP, UC_X86_REG_SP, UC_X86_REG_CS,
                               UC_X86_REG_DS, UC_X86_REG_ES, UC_X86_REG_SS,
                               UC_X86_REG_IP, UC_X86_REG_FLAGS, UC_X86_INS_IN,
                               UC_X86_INS_OUT, UC_X86_REG_AL, UC_X86_REG_AH,
                               UC_X86_REG_DL, UC_X86_REG_DH, UC_X86_REG_EAX,
                               UC_X86_REG_EIP)

GAME = Path(__file__).resolve().parents[1]
STUB = 0xF000                   # BIOS segment: vector n -> F000:n (an IRET)
LOAD = 0x1000                   # program segment (PSP at LOAD-0x10)
TOP = 0x9FFF                    # last paragraph of conventional memory

R = {'ax': UC_X86_REG_AX, 'bx': UC_X86_REG_BX, 'cx': UC_X86_REG_CX,
     'dx': UC_X86_REG_DX, 'si': UC_X86_REG_SI, 'di': UC_X86_REG_DI,
     'bp': UC_X86_REG_BP, 'sp': UC_X86_REG_SP, 'cs': UC_X86_REG_CS,
     'ds': UC_X86_REG_DS, 'es': UC_X86_REG_ES, 'ss': UC_X86_REG_SS,
     'ip': UC_X86_REG_IP, 'flags': UC_X86_REG_FLAGS}

# PC scancodes for keys the game uses
SCAN = {'esc': 0x01, 'enter': 0x1C, 'space': 0x39, 'up': 0x48, 'down': 0x50,
        'left': 0x4B, 'right': 0x4D, 'y': 0x15, 'n': 0x31, 'f1': 0x3B,
        'f2': 0x3C, 'tab': 0x0F, 'bksp': 0x0E}
ASCII = {'esc': 27, 'enter': 13, 'space': 32, 'tab': 9, 'bksp': 8}


class VGA:
    """Planar VGA memory with the sequencer/graphics controller logic."""
    def __init__(self):
        self.planes = [bytearray(65536) for _ in range(4)]
        self.seq = bytearray(8)
        self.gc = bytearray(9)
        self.seq[2] = 15
        self.gc[8] = 0xFF
        self.si = self.gi = 0
        self.latch = [0, 0, 0, 0]
        self.dac = [(0, 0, 0)] * 256
        self.dac_w = 0
        self.dac_r = 0
        self.dac_tmp = []
        self.attr = list(range(16))
        self.attr_flip = False
        self.attr_i = 0
        self.mode = 3
        self.retrace = 0

    def read(self, off):
        self.latch = [p[off] for p in self.planes]
        if self.gc[5] & 8:                      # read mode 1: colour compare
            cc, dc = self.gc[2], self.gc[7]
            r = 0xFF
            for i in range(4):
                if dc >> i & 1:
                    want = 0xFF if cc >> i & 1 else 0
                    r &= ~(self.latch[i] ^ want) & 0xFF
            return r
        return self.latch[self.gc[4] & 3]

    def write(self, off, v):
        mode = self.gc[5] & 3
        mask = self.seq[2]
        bm = self.gc[8]
        rot = self.gc[3] & 7
        fn = (self.gc[3] >> 3) & 3
        if mode == 1:
            for i in range(4):
                if mask >> i & 1:
                    self.planes[i][off] = self.latch[i]
            return
        if rot:
            v = ((v >> rot) | (v << (8 - rot))) & 0xFF
        for i in range(4):
            if not mask >> i & 1:
                continue
            if mode == 0:
                if self.gc[1] >> i & 1:
                    d = 0xFF if self.gc[0] >> i & 1 else 0
                else:
                    d = v
                m = bm
            elif mode == 2:
                d = 0xFF if v >> i & 1 else 0
                m = bm
            else:                               # mode 3
                d = 0xFF if self.gc[0] >> i & 1 else 0
                m = bm & v
            l = self.latch[i]
            if fn == 1:
                d &= l
            elif fn == 2:
                d |= l
            elif fn == 3:
                d ^= l
            self.planes[i][off] = (d & m) | (l & ~m & 0xFF)

    def port_out(self, port, v):
        if port == 0x3C4:
            self.si = v & 7
        elif port == 0x3C5:
            self.seq[self.si] = v
        elif port == 0x3CE:
            self.gi = v % 9
        elif port == 0x3CF:
            self.gc[self.gi] = v
        elif port == 0x3C8:
            self.dac_w = v
            self.dac_tmp = []
        elif port == 0x3C7:
            self.dac_r = v
            self.dac_tmp = []
        elif port == 0x3C9:
            self.dac_tmp.append(v & 63)
            if len(self.dac_tmp) == 3:
                self.dac[self.dac_w] = tuple(self.dac_tmp)
                self.dac_w = (self.dac_w + 1) & 255
                self.dac_tmp = []
        elif port == 0x3C0:
            if not self.attr_flip:
                self.attr_i = v & 0x1F
            elif self.attr_i < 16:
                self.attr[self.attr_i] = v & 63
            self.attr_flip = not self.attr_flip

    def port_in(self, port):
        if port == 0x3DA:
            self.attr_flip = False
            self.retrace ^= 9
            return self.retrace
        if port == 0x3C9:
            if not self.dac_tmp:
                self.dac_tmp = list(self.dac[self.dac_r])
            v = self.dac_tmp.pop(0)
            if not self.dac_tmp:
                self.dac_r = (self.dac_r + 1) & 255
            return v
        if port == 0x3C5:
            return self.seq[self.si]
        if port == 0x3CF:
            return self.gc[self.gi]
        return 0

    def image(self):
        import numpy as np
        from PIL import Image
        p = [np.frombuffer(bytes(pl[:38400]), dtype=np.uint8) for pl in self.planes]
        bits = [np.unpackbits(x) for x in p]
        idx = bits[0] | (bits[1] << 1) | (bits[2] << 2) | (bits[3] << 3)
        pal = np.array([[c * 255 // 63 for c in self.dac[self.attr[i]]] for i in range(16)],
                       dtype=np.uint8)
        return Image.fromarray(pal[idx.reshape(480, 640)], 'RGB')

    def indices(self):
        import numpy as np
        p = [np.frombuffer(bytes(pl[:38400]), dtype=np.uint8) for pl in self.planes]
        bits = [np.unpackbits(x) for x in p]
        return (bits[0] | (bits[1] << 1) | (bits[2] << 2) | (bits[3] << 3)).reshape(480, 640)


class PC:
    def __init__(self, exe='kx.exe', workdir=None, trace=False):
        self.u = Uc(UC_ARCH_X86, UC_MODE_16)
        u = self.u
        u.mem_map(0, 0xA0000)
        u.mem_map(0xB0000, 0x50000)
        self.vga = VGA()
        u.mmio_map(0xA0000, 0x10000, self._vread, None, self._vwrite, None)
        # BIOS stubs: IRET at F000:n for every vector n
        u.mem_write(STUB * 16, b'\xCF' * 256)
        for n in range(256):
            u.mem_write(n * 4, struct.pack('<HH', n, STUB))
        u.mem_write(0x400 + 0x10, struct.pack('<H', 0x0022))   # equipment
        self.work = Path(workdir) if workdir else GAME / 'gen' / 'pcwork'
        self.work.mkdir(parents=True, exist_ok=True)
        self.files = {}
        self.next_handle = 5
        self.mem_blocks = {}
        self.ascii_of = {}
        self.wr(0x40, 0x1A, struct.pack('<HH', 0x1E, 0x1E))
        self.irq_keys = []          # (time in ticks, scancode)
        self.kbd_port = 0
        self.ticks = 0
        self.timer_div = 65536
        self.pit_lo = None
        self.pic_mask = 0
        self.dta = 0
        self.exit_code = None
        self.log = []
        self.calls = {}             # host function hooks
        self.trace = trace
        self._load(GAME / exe)
        # code wheel protection (WHEEL.ICC) counts as passed, as on the Atari
        self.wr(LOAD + 0x136F, 0x0ED2 + 0x14A9, b'\1')
        u.hook_add(UC_HOOK_INTR, self._intr)
        u.hook_add(UC_HOOK_CODE, self._stub, begin=STUB * 16, end=STUB * 16 + 255)
        self.hosts = []             # traced host calls (tick, fn, args)
        if trace:
            # interpreter's host call: both tables go through image 0xFBC5,
            # and return at 0xFBFC
            a = LOAD * 16 + 0xFBC5
            u.hook_add(UC_HOOK_CODE, self._host, begin=a, end=a)
            a = LOAD * 16 + 0xFBFC
            u.hook_add(UC_HOOK_CODE, self._hostret, begin=a, end=a)
            self._gprev = None
        u.hook_add(UC_HOOK_INSN, self._in, None, 1, 0, UC_X86_INS_IN)
        u.hook_add(UC_HOOK_INSN, self._out, None, 1, 0, UC_X86_INS_OUT)

    # ------------------------------------------------------------ registers
    def r(self, n):
        return self.u.reg_read(R[n])

    def w(self, n, v):
        self.u.reg_write(R[n], v & 0xFFFF)

    def lin(self, seg, off):
        return (seg << 4) + off

    def rd(self, seg, off, n):
        return bytes(self.u.mem_read(self.lin(seg, off), n))

    def wr(self, seg, off, b):
        self.u.mem_write(self.lin(seg, off), bytes(b))

    def asciiz(self, seg, off):
        out = b''
        while True:
            c = self.rd(seg, off + len(out), 1)
            if c == b'\0':
                return out.decode('latin-1')
            out += c

    # ------------------------------------------------------------ loading
    def _load(self, path):
        d = path.read_bytes()
        cblp, cp, crlc, hdr, mina, maxa, ss, sp, _, ip, cs, rel = struct.unpack_from('<12H', d, 2)
        size = cp * 512 - (512 - cblp if cblp else 0) - hdr * 16
        img = bytearray(d[hdr * 16:hdr * 16 + size])
        for i in range(crlc):
            o, s = struct.unpack_from('<HH', d, rel + 4 * i)
            a = s * 16 + o
            struct.pack_into('<H', img, a, (struct.unpack_from('<H', img, a)[0] + LOAD) & 0xFFFF)
        self.u.mem_write(LOAD * 16, bytes(img))
        psp = LOAD - 0x10
        self.psp = psp
        env = 0x0F00
        self.u.mem_write(env * 16, b'PATH=C:\\\0COMSPEC=C:\\COMMAND.COM\0\0\x01\0C:\\KX.EXE\0')
        p = bytearray(256)
        p[0:2] = b'\xCD\x20'
        struct.pack_into('<H', p, 2, TOP + 1)
        struct.pack_into('<H', p, 0x2C, env)
        p[0x80] = 0
        p[0x81] = 0x0D
        self.u.mem_write(psp * 16, bytes(p))
        end = LOAD + (len(img) + 15) // 16 + mina
        self.mem_blocks = {psp: TOP + 1 - psp}
        self.img_end = end
        for n, v in (('cs', cs + LOAD), ('ip', ip), ('ss', ss + LOAD), ('sp', sp),
                     ('ds', psp), ('es', psp)):
            self.w(n, v)
        self.dta = psp * 16 + 0x80

    def _host(self, uc, addr, size, data):
        fn = self.r('ax')
        n = self.r('cx') // 4 - 1
        es, di = self.r('es'), self.r('di')
        args = struct.unpack('<%di' % n, self.rd(es, di + 4, 4 * n)) if n > 0 else ()
        g = self.gmem()
        if not self.hosts:
            self.g0 = g[self.GOFF:self.GOFF + self.GSIZE]   # G as the scripts first see it
        self.hosts.append([round(self.ticks / 18.2065, 2), fn, args, None, g])
        self._hstack = getattr(self, '_hstack', [])
        self._hstack.append(self.hosts[-1])

    GDS, GOFF, GSIZE = 0x136F, 0x0ED2, 0x1500

    def gmem(self):
        """The whole data segment (G is at GOFF in it)."""
        return self.rd(LOAD + self.GDS, 0, 0x10000)

    def _hostret(self, uc, addr, size, data):
        if getattr(self, '_hstack', None):
            h = self._hstack.pop()
            h[3] = self.r('ax') | (self.r('dx') << 16)
            g = self.gmem()
            prev = h[4]
            d = []
            for c in range(0, 0x10000, 256):
                if g[c:c + 256] != prev[c:c + 256]:
                    d += [(i, g[i]) for i in range(c, c + 256) if g[i] != prev[i]]
            h[4] = d

    # ------------------------------------------------------------ memory io
    def _vread(self, uc, off, size, data):
        v = 0
        for i in range(size):
            v |= self.vga.read(off + i) << (8 * i)
        return v

    def _vwrite(self, uc, off, size, value, data):
        for i in range(size):
            self.vga.write(off + i, (value >> (8 * i)) & 0xFF)

    # ------------------------------------------------------------ interrupts
    def push(self, v):
        sp = (self.r('sp') - 2) & 0xFFFF
        self.w('sp', sp)
        self.wr(self.r('ss'), sp, struct.pack('<H', v))

    def vector(self, n, ret_ip=None):
        seg_off = struct.unpack('<HH', bytes(self.u.mem_read(n * 4, 4)))
        self.push(self.r('flags'))
        self.push(self.r('cs'))
        self.push(self.r('ip') if ret_ip is None else ret_ip)
        self.w('flags', self.r('flags') & ~0x300)     # IF, TF off
        self.w('cs', seg_off[1])
        self.w('ip', seg_off[0])

    def _intr(self, uc, intno, data):
        # INT n executed: vector through the IVT (our stubs or the game's)
        self.vector(intno)

    def stack_flags(self, set_=0, clear=0):
        sp = self.r('sp')
        ss = self.r('ss')
        f = struct.unpack('<H', self.rd(ss, sp + 4, 2))[0]
        f = (f | set_) & ~clear & 0xFFFF
        self.wr(ss, sp + 4, struct.pack('<H', f))

    def cf(self, err=None):
        if err is None:
            self.stack_flags(clear=1)
        else:
            self.w('ax', err)
            self.stack_flags(set_=1)

    def _stub(self, uc, addr, size, data):
        n = addr - STUB * 16
        try:
            if n == 0x21:
                self.dos()
            elif n == 0x10:
                self.bios_video()
            elif n == 0x16:
                self.bios_kbd()
            elif n == 0x1A:
                t = int(self.ticks)
                self.w('cx', t >> 16)
                self.w('dx', t)
                self.w('ax', 0)
            elif n == 0x33:
                self.w('ax', 0)                    # no mouse
            elif n == 0x2F:
                pass
            elif n == 0x15:
                self.cf(0x86)
            elif n == 0x08:                        # BIOS timer: tick count
                t = struct.unpack('<I', self.rd(0x40, 0x6C, 4))[0] + 1
                self.wr(0x40, 0x6C, struct.pack('<I', t))
            elif n == 0x09:                        # BIOS keyboard IRQ
                sc = self.kbd_port
                if not sc & 0x80:
                    self.kb_put(sc, self.ascii_of.get(sc, 0))
            elif n == 0x1C:
                pass
            elif n == 0x20:
                self.exit_code = 0
                uc.emu_stop()
        except _Exit:
            uc.emu_stop()

    def _in(self, uc, port, size, data):
        if 0x3C0 <= port <= 0x3DF:
            return self.vga.port_in(port)
        if port == 0x60:
            return self.kbd_port
        if port == 0x64:
            return 0x14
        if port == 0x21:
            return self.pic_mask
        if port == 0x61:
            return 0x20
        return 0xFF

    def _out(self, uc, port, size, value, data):
        if 0x3C0 <= port <= 0x3DF:
            if size == 2:
                self.vga.port_out(port, value & 0xFF)
                self.vga.port_out(port + 1, value >> 8)
            else:
                self.vga.port_out(port, value & 0xFF)
        elif port == 0x40:
            if self.pit_lo is None:
                self.pit_lo = value
            else:
                d = self.pit_lo | (value << 8)
                self.timer_div = d or 65536
                self.pit_lo = None
        elif port == 0x21:
            self.pic_mask = value
        elif port in (0x388, 0x389, 0x220, 0x221, 0x222, 0x226, 0x22C):
            pass

    # ------------------------------------------------------------ DOS
    def host(self, name):
        n = name.replace('/', '\\').upper()
        n = n.split(':')[-1].lstrip('\\')
        n = n.split('\\')[-1]
        w = self.work / n
        if w.exists():
            return w
        if n.startswith('KR') and n.endswith('.VOL'):
            return w                    # X-rated variants: use the KX files
        if n in ('KX.CRD', 'KX.ADV'):
            return w                    # bonus cards / adult mode: as on the Atari
        for f in GAME.iterdir():
            if f.name.upper() == n:
                return f
        return w

    def dos(self):
        ah = self.r('ax') >> 8
        al = self.r('ax') & 255
        ds = self.r('ds')
        dx = self.r('dx')
        if ah == 0x30:
            self.w('ax', 0x0005)
            self.w('bx', 0)
            self.w('cx', 0)
        elif ah == 0x25:
            self.wr(0, al * 4, struct.pack('<HH', dx, ds))
        elif ah == 0x35:
            o, s = struct.unpack('<HH', self.rd(0, al * 4, 4))
            self.w('bx', o)
            self.w('es', s)
        elif ah == 0x4A:
            es = self.r('es')
            want = self.r('bx')
            nxt = min([s for s in self.mem_blocks if s > es] + [TOP + 1])
            if es + want > nxt:
                self.w('bx', nxt - es)
                return self.cf(8)
            self.mem_blocks[es] = want
            self.cf()
        elif ah == 0x48:
            want = self.r('bx')
            seg = self._alloc(want)
            if seg is None:
                self.w('bx', self._largest())
                return self.cf(8)
            self.w('ax', seg)
            self.cf()
        elif ah == 0x49:
            self.mem_blocks.pop(self.r('es'), None)
            self.cf()
        elif ah == 0x3D or ah == 0x3C or ah == 0x5B:
            name = self.asciiz(ds, dx)
            path = self.host(name)
            try:
                if ah == 0x3D:
                    if (al & 3) == 0:
                        f = open(path, 'rb')
                    else:
                        if path.parent != self.work:
                            w = self.work / path.name
                            w.write_bytes(path.read_bytes())
                            path = w
                        f = open(path, 'r+b')
                else:
                    path = self.work / path.name
                    f = open(path, 'w+b')
            except OSError:
                self.log.append(('open fail', name))
                return self.cf(2)
            h = self.next_handle
            self.next_handle += 1
            self.files[h] = f
            self.log.append(('open', name, h))
            self.w('ax', h)
            self.cf()
        elif ah == 0x3E:
            f = self.files.pop(self.r('bx'), None)
            if f:
                f.close()
            self.cf()
        elif ah == 0x3F:
            bx, cx = self.r('bx'), self.r('cx')
            if bx == 0:
                self.w('ax', 0)
                return self.cf()
            f = self.files.get(bx)
            if not f:
                return self.cf(6)
            b = f.read(cx)
            self.wr(ds, dx, b)
            self.w('ax', len(b))
            self.cf()
        elif ah == 0x40:
            bx, cx = self.r('bx'), self.r('cx')
            b = self.rd(ds, dx, cx)
            if bx in (1, 2):
                self.log.append(('stdout', b))
            elif bx in self.files:
                self.files[bx].write(b)
            self.w('ax', cx)
            self.cf()
        elif ah == 0x42:
            f = self.files.get(self.r('bx'))
            if not f:
                return self.cf(6)
            off = (self.r('cx') << 16) | dx
            if off >= 0x80000000:
                off -= 1 << 32
            f.seek(off, al)
            p = f.tell()
            self.w('ax', p)
            self.w('dx', p >> 16)
            self.cf()
        elif ah == 0x44:
            if al == 0:
                self.w('dx', 0x80 if self.r('bx') < 3 else 0)
            self.cf()
        elif ah == 0x4C:
            self.exit_code = al
            raise _Exit()
        elif ah in (0x51, 0x62):
            self.w('bx', self.psp)
        elif ah == 0x19:
            self.w('ax', (self.r('ax') & 0xFF00) | 2)
        elif ah == 0x0E:
            self.w('ax', (self.r('ax') & 0xFF00) | 26)
        elif ah == 0x47:
            self.wr(ds, self.r('si'), b'\0')
            self.cf()
        elif ah == 0x3B:
            self.cf()
        elif ah == 0x36:
            self.w('ax', 64)
            self.w('bx', 0xFFFF)
            self.w('cx', 512)
            self.w('dx', 0xFFFF)
        elif ah == 0x1A:
            self.dta = ds * 16 + dx
        elif ah == 0x2F:
            self.w('es', self.dta >> 4)
            self.w('bx', self.dta & 15)
        elif ah in (0x4E, 0x4F):
            self.cf(18)                            # no saved games yet
        elif ah == 0x2C:
            t = self.ticks / 18.2065
            self.w('cx', (int(t // 3600) % 24) << 8 | int(t // 60) % 60)
            self.w('dx', int(t % 60) << 8 | int(t * 100) % 100)
        elif ah == 0x2A:
            self.w('cx', 1994)
            self.w('dx', 0x0101)
        elif ah == 0x43:
            p = self.host(self.asciiz(ds, dx))
            if p.exists():
                self.w('cx', 0x20)
                self.cf()
            else:
                self.cf(2)
        elif ah == 0x41:
            p = self.work / self.host(self.asciiz(ds, dx)).name
            if p.exists():
                p.unlink()
            self.cf()
        elif ah == 0x09:
            s = b''
            p = dx
            while self.rd(ds, p, 1) != b'$':
                s += self.rd(ds, p, 1)
                p += 1
            self.log.append(('print', s))
        elif ah == 0x06 and (dx & 255) == 0xFF:
            if self.kb_peek():
                s_, a = self.kb_get()
                self.w('ax', (self.r('ax') & 0xFF00) | a)
                self.stack_flags(clear=0x40)
            else:
                self.w('ax', self.r('ax') & 0xFF00)
                self.stack_flags(set_=0x40)
        elif ah in (0x02, 0x06):
            self.log.append(('char', dx & 255))
        elif ah == 0x0B:
            self.w('ax', (self.r('ax') & 0xFF00) | (0xFF if self.kb_peek() else 0))
        elif ah in (0x07, 0x08, 0x01):
            k = self.kb_get() or (0, 13)
            self.w('ax', (self.r('ax') & 0xFF00) | k[1])
        elif ah == 0x0D or ah == 0x29 or ah == 0x33 or ah == 0x58:
            self.cf()
        else:
            self.log.append(('dos?', hex(ah)))
            self.cf(1)

    def _alloc(self, want):
        segs = sorted(self.mem_blocks.items())
        start = segs[0][0]
        prev_end = None
        for s, n in segs:
            if prev_end is not None and s - prev_end >= want:
                self.mem_blocks[prev_end] = want
                return prev_end
            prev_end = s + n
        if TOP + 1 - prev_end >= want:
            self.mem_blocks[prev_end] = want
            return prev_end
        return None

    def _largest(self):
        segs = sorted(self.mem_blocks.items())
        best = 0
        for (s, n), nx in zip(segs, segs[1:] + [(TOP + 1, 0)]):
            best = max(best, nx[0] - (s + n))
        return best

    def bios_video(self):
        ah = self.r('ax') >> 8
        al = self.r('ax') & 255
        if ah == 0:
            self.vga.mode = al & 0x7F
            if al == 0x12:
                ega = [0, 1, 2, 3, 4, 5, 0x14, 7, 0x38, 0x39, 0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x3F]
                self.vga.attr = ega[:]
                std = [(0, 0, 0), (0, 0, 42), (0, 42, 0), (0, 42, 42), (42, 0, 0), (42, 0, 42),
                       (42, 21, 0), (42, 42, 42)]
                for i in range(64):
                    r = ((i >> 2) & 1) * 42 + ((i >> 5) & 1) * 21
                    g = ((i >> 1) & 1) * 42 + ((i >> 4) & 1) * 21
                    b = (i & 1) * 42 + ((i >> 3) & 1) * 21
                    self.vga.dac[i] = (r, g, b)
        elif ah == 0x0F:
            self.w('ax', 80 << 8 | self.vga.mode)
            self.w('bx', 0)
        elif ah == 0x10:
            if al == 0:
                bl = self.r('bx') & 255
                self.vga.attr[bl & 15] = (self.r('bx') >> 8) & 63
            elif al == 2:
                b = self.rd(self.r('es'), self.r('dx'), 17)
                self.vga.attr = list(b[:16])
            elif al == 0x10:
                bx = self.r('bx')
                self.vga.dac[bx & 255] = ((self.r('dx') >> 8) & 63, (self.r('cx') >> 8) & 63,
                                          self.r('cx') & 63)
            elif al == 0x12:
                start, n = self.r('bx'), self.r('cx')
                b = self.rd(self.r('es'), self.r('dx'), n * 3)
                for i in range(n):
                    self.vga.dac[(start + i) & 255] = tuple(x & 63 for x in b[3 * i:3 * i + 3])
            elif al == 0x1A:
                self.w('bx', 0)
        elif ah == 0x12:
            self.w('bx', 0x0003)                   # EGA/VGA, 256K
            self.w('cx', 0x0009)
        elif ah == 0x1A:
            self.w('ax', 0x001A)
            self.w('bx', 0x0008)                   # VGA colour
        elif ah == 0x11 and al == 0x30:
            self.w('es', 0xF000)
            self.w('bp', 0)
            self.w('cx', 16)

    def bios_kbd(self):
        ah = self.r('ax') >> 8
        if ah in (0, 0x10):
            if not self.kb_peek():
                # nothing pressed: let time pass and come back
                self.wait_key = True              # retry the INT 16h
                sp, ss = self.r('sp'), self.r('ss')
                ip = struct.unpack('<H', self.rd(ss, sp, 2))[0]
                self.wr(ss, sp, struct.pack('<H', ip - 2))
                return
            s, a = self.kb_get()
            self.w('ax', s << 8 | a)
        elif ah in (1, 0x11):
            if self.kb_peek():
                s, a = self.kb_peek()
                self.w('ax', s << 8 | a)
                self.stack_flags(clear=0x40)
            else:
                self.stack_flags(set_=0x40)
        elif ah == 2:
            self.w('ax', self.r('ax') & 0xFF00)

    # ------------------------------------------------------------ BIOS keys
    def kb_put(self, scan, asc):
        head, tail = struct.unpack('<HH', self.rd(0x40, 0x1A, 4))
        nt = tail + 2 if tail + 2 < 0x3E else 0x1E
        if nt == head:
            return
        self.wr(0x40, tail, bytes([asc, scan]))
        self.wr(0x40, 0x1C, struct.pack('<H', nt))

    def kb_peek(self):
        head, tail = struct.unpack('<HH', self.rd(0x40, 0x1A, 4))
        if head == tail:
            return None
        a, s = self.rd(0x40, head, 2)
        return s, a

    def kb_get(self):
        k = self.kb_peek()
        if k:
            head = struct.unpack('<H', self.rd(0x40, 0x1A, 2))[0]
            nh = head + 2 if head + 2 < 0x3E else 0x1E
            self.wr(0x40, 0x1A, struct.pack('<H', nh))
        return k

    # ------------------------------------------------------------ running
    def press(self, key, hold_ms=150):
        """Queue a key: delivered by IRQ 1 (make + break) and int 16h."""
        s = SCAN.get(key, None)
        if s is None:
            ch = key
            a = ord(ch)
            s = {'a': 0x1E, 'b': 0x30, 'c': 0x2E, 'd': 0x20, 'e': 0x12, 'f': 0x21, 'g': 0x22,
                 'h': 0x23, 'i': 0x17, 'j': 0x24, 'k': 0x25, 'l': 0x26, 'm': 0x32, 'n': 0x31,
                 'o': 0x18, 'p': 0x19, 'q': 0x10, 'r': 0x13, 's': 0x1F, 't': 0x14, 'u': 0x16,
                 'v': 0x2F, 'w': 0x11, 'x': 0x2D, 'y': 0x15, 'z': 0x2C}.get(ch.lower(), 0x39)
        else:
            a = ASCII.get(key, 0)
        self.ascii_of[s] = a
        hold = hold_ms / 1000 * 18.2065
        t = max([self.ticks] + [at for at, _ in self.irq_keys])
        self.irq_keys.append((t, s))
        self.irq_keys.append((t + hold, s | 0x80))

    irq_keys = None
    wait_key = False

    def run(self, seconds=1.0, keys_at=None):
        """Run emulated time; timer IRQ0 at the PIT rate, keys as IRQ1."""
        u = self.u
        end_ticks = self.ticks + seconds * 18.2065
        slice_insns = 20000
        while self.ticks < end_ticks and self.exit_code is None:
            try:
                cs, ip = self.r('cs'), self.r('ip')
                u.emu_start(cs * 16 + ip, 0xFFFFF, count=slice_insns)
            except UcError as e:
                cs, ip = self.r('cs'), self.r('ip')
                raise RuntimeError(f'CPU error {e} at {cs:04x}:{ip:04x}')
            if self.exit_code is not None:
                break
            # time: one slice ~ 1/100 s of a 386
            rate = 1193182 / self.timer_div
            self.ticks += 18.2065 / 100
            self._irq_time = getattr(self, '_irq_time', 0) + rate / 100
            if self.r('flags') & 0x200:
                if self.irq_keys and self.irq_keys[0][0] <= self.ticks and not self.pic_mask & 2:
                    _, s = self.irq_keys.pop(0)
                    self.kbd_port = s
                    self.vector(9)
                elif self._irq_time >= 1 and not self.pic_mask & 1:
                    self._irq_time -= 1
                    self.vector(8)

    def screenshot(self, path=None):
        im = self.vga.image()
        if path:
            im.save(path)
        return im


class _Exit(Exception):
    pass


if __name__ == '__main__':
    pc = PC()
    secs = float(sys.argv[1]) if len(sys.argv) > 1 else 3
    pc.run(secs)
    print('cs:ip %04x:%04x exit %s' % (pc.r('cs'), pc.r('ip'), pc.exit_code))
    for l in pc.log[-30:]:
        print(l)
    pc.screenshot(str(GAME / 'gen' / 'pc.png'))
