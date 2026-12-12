#!/usr/bin/env python3
"""Headless Atari + VBXE emulator for the Knights of Xentar port
(from atari/DigPit/tools/atari_emu.py: + MegaCart 4MB cartridge, MEMAC
window anywhere, HR overlay lines in screenshots).

py65 runs the 6502; this module emulates just enough of the machine:
the OS vertical blank (RTCLOK, deferred VBI vector, XITVBV), joystick
shadow registers, POKEY writes, and VBXE's MEMAC window, palette,
blitter (modes 0/1, steps, flips) and XDL for screenshots.

    from emu import Atari
    a = Atari('celeste.xex'); a.boot()
    a.run_frames(100); a.screenshot('shot.png')
"""
from pathlib import Path
import numpy as np
from py65.devices.mpu6502 import MPU

FRAME_CYCLES = 32760        # PAL frame minus refresh with ANTIC DMA off
XITVBV = 0xE462
SETVBV = 0xE45C
CIOV = 0xE456
SIOV = 0xE459


class Mem:
    def __init__(self, atari):
        self.a = atari
        self.ram = bytearray(65536)

    def __getitem__(self, addr):
        a = self.a
        if a.memac_on() and (addr & 0xF000) == a.memw:
            return int(a.vram[(a.bank & 0x7f) * 4096 + (addr & 0xFFF)])
        if 0x8000 <= addr < 0xC000 and a.cart is not None and a.cbank != 0xFF:
            return a.cart[a.cbank * 0x4000 + addr - 0x8000]
        if 0xD000 <= addr < 0xD800:
            return self.a.io_read(addr)
        return self.ram[addr]

    def __setitem__(self, addr, value):
        a = self.a
        if a.memac_on() and (addr & 0xF000) == a.memw:
            a.vram[(a.bank & 0x7f) * 4096 + (addr & 0xFFF)] = value
            return
        if 0x8000 <= addr < 0xC000 and a.cart is not None and a.cbank != 0xFF:
            return                      # ROM
        if 0xD000 <= addr < 0xD800:
            self.a.io_write(addr, value)
            return
        self.ram[addr] = value


class Atari:
    def __init__(self, image, pal=True, vbxe_page=0xD6):
        data = Path(image).read_bytes()
        self.cart = None
        self.cbank = 0
        if data[:4] == b'CART':
            self.cart = data[16:]
            self.xex = None
        else:
            self.xex = data
        self.mem = Mem(self)
        self.cpu = MPU(memory=self.mem)
        # real VBXE memory powers up with junk; so does Altirra's
        self.vram = np.random.default_rng(1).integers(0, 256, 512 * 1024, dtype=np.uint8)
        self.vregs = bytearray(256)
        self.vbxe_page = vbxe_page
        self.bank = 0
        self.memc = 0
        self.palette = np.zeros((4, 256, 3), dtype=np.uint8)
        self.csel = 0
        self.psel = 0
        self.pal = pal
        self.pokey = bytearray(16)
        self.mem.ram[0xD301] = 0xFF        # PORTB: OS ROM on
        self.pokey_log = []
        self.frame = 0
        self.next_frame = FRAME_CYCLES
        self.in_vbi = False
        self.blits = 0
        self.blit_pixels = 0
        self.frame_blits = 0
        self.consol = 7
        self.skstat = 0xFF
        self.kbcode = 0xFF
        self.random = 0x5A
        self.xdl_writes = []
        self.blit_busy_until = 0
        self.blit_model = True
        self.potgo_at = 0  # VBXE memory: 1 access per 14.18 MHz clock
        self.hooks = {}    # pc -> f(atari); True = it moved the pc itself
        self.disk = None   # D1: ATR image (bytearray) for SIOV, None: no drive

    @classmethod
    def from_snapshot(cls, path):
        """An Atari at the moment of a save state from play (tools/bugstate.py):
        RAM, VBXE memory, CPU registers, cartridge bank and MEMAC bank (the
        game keeps them in cbank / vbank), the XDL and palette 1 (pal_cur).
        Labels of that build: .lab"""
        d = np.load(path)
        a = cls(Path(str(d['car'])))
        a.lab = load_labels(Path(str(d['lab'])))
        ram = d['ram']
        for i in range(0x10000):
            if not 0xD000 <= i < 0xD800:
                a.mem.ram[i] = int(ram[i])
        a.mem.ram[0xD301] = int(ram[0xD301])       # PORTB (the OS off)
        a.mem.ram[0xD40E] = 0x40                    # NMIEN: VBI
        a.vram[:] = d['vram']
        a.cbank = a.mem.ram[0x96]                   # cbank
        a.memc = a.vregs[0x5E] = 0x78               # MEMC_ON
        a.bank = a.vregs[0x5F] = a.mem.ram[0x84]    # vbank
        a.vregs[0x40] = 0x05
        a.vregs[0x41], a.vregs[0x42], a.vregs[0x43] = 0x00, 0xF0, 0x07   # V_XDL
        pc = a.lab.get('PAL_CUR')
        if pc:
            a.palette[1, :16] = np.frombuffer(bytes(a.mem.ram[pc:pc + 48]), np.uint8).reshape(16, 3)
        # POKEY is not in the dump: a sound effect playing goes on at its rate
        a.pokey[0] = a.lab.get('SFX_AUDF', 0)
        cpu = a.cpu
        cpu.pc, cpu.a, cpu.x, cpu.y, cpu.sp, cpu.p = (int(v) for v in d['regs'])
        a.set_input()
        a.next_frame = cpu.processorCycles + FRAME_CYCLES
        return a

    # ------------------------------------------------------------ I/O
    def memac_on(self):
        return (self.memc & 0x08) and (self.bank & 0x80)

    @property
    def memw(self):
        return (self.memc & 0xF0) << 8

    def io_read(self, addr):
        page = addr >> 8
        if page == self.vbxe_page:
            reg = addr & 0xFF
            if reg == 0x40:
                return 0x10                 # FX core
            if reg == 0x53:
                return 1 if self.cpu.processorCycles < self.blit_busy_until else 0
            return self.vregs[reg]
        if addr == 0xD40F:
            return 0x40                     # NMIST: vertical blank
        if addr == 0xD014:
            return 1 if self.pal else 15
        if addr == 0xD01F:
            return self.consol
        if addr == 0xD20A:
            self.random = (self.random * 73 + 41) & 0xFF
            return self.random
        if addr == 0xD20F:
            return self.skstat
        if addr == 0xD209:
            return self.kbcode
        if addr in (0xD200, 0xD201):
            # the counter runs one step per line after POTGO until it reaches
            # the paddle's value (a read during the scan sees the count)
            lines = (self.cpu.processorCycles - self.potgo_at) // 114
            return min(self.in_pot[addr & 1], lines, 228)
        if addr == 0xD010:
            return self.in_trig0
        if addr == 0xD011:
            return self.in_trig1
        if addr == 0xD300:
            return self.in_stick | (self.in_stick1 << 4)
        return self.mem.ram[addr]

    def io_write(self, addr, value):
        page = addr >> 8
        if page == self.vbxe_page:
            reg = addr & 0xFF
            self.vregs[reg] = value
            if reg == 0x5E:
                self.memc = value
            elif reg == 0x5F:
                self.bank = value
            elif reg == 0x44:
                self.csel = value
            elif reg == 0x45:
                self.psel = value & 3
            elif reg in (0x46, 0x47, 0x48):
                self.palette[self.psel, self.csel, reg - 0x46] = value
                if reg == 0x48:
                    self.csel = (self.csel + 1) & 0xFF
            elif reg == 0x53 and value & 1:
                self.run_blitter()
            elif reg in (0x41, 0x42, 0x43):
                self.xdl_writes.append((self.frame, reg, value))
            return
        if 0xD500 <= addr < 0xD600:
            self.cbank = value              # MegaCart: bank = value
            return
        if 0xD200 <= addr < 0xD210:
            self.pokey[addr & 15] = value
            if addr == 0xD20B:
                self.potgo_at = self.cpu.processorCycles
            return
        self.mem.ram[addr] = value

    # ------------------------------------------------------------ blitter
    def run_blitter(self):
        accesses = self.blit_list()
        if self.blit_model:
            # 8 VBXE clocks per 1.77 MHz CPU cycle
            self.blit_busy_until = self.cpu.processorCycles + accesses // 8

    def blit_list(self):
        """Execute the list; return the number of VBXE memory accesses."""
        accesses = 0
        v = self.vregs
        addr = v[0x50] | (v[0x51] << 8) | ((v[0x52] & 7) << 16)
        vram = self.vram
        while True:
            b = vram[addr:addr + 21].astype(np.int64)
            src = int(b[0] | (b[1] << 8) | ((b[2] & 7) << 16))
            ssy = int(b[3] | (b[4] << 8)); ssy = ssy if ssy < 32768 else ssy - 65536
            ssx = int(b[5]); ssx = ssx - 256 if ssx >= 128 else ssx
            dst = int(b[6] | (b[7] << 8) | ((b[8] & 7) << 16))
            dsy = int(b[9] | (b[10] << 8)); dsy = dsy if dsy < 32768 else dsy - 65536
            dsx = int(b[11]); dsx = dsx - 256 if dsx >= 128 else dsx
            w = int(b[12] | ((b[13] & 1) << 8)) + 1
            h = int(b[14]) + 1
            andm, xorm = int(b[15]), int(b[16])
            zoom = int(b[18])
            ctrl = int(b[20])
            mode = ctrl & 7
            assert int(b[19]) == 0, f'pattern not implemented at ${addr:05x}'
            zx, zy = (zoom & 7) + 1, ((zoom >> 4) & 7) + 1
            ys = np.arange(h)[:, None]
            xs = np.arange(w)[None, :]
            si = (src + ys * ssy + xs * ssx) & 0x7FFFF
            di = (dst + np.arange(h * zy)[:, None] * dsy + np.arange(w * zx)[None, :] * dsx) & 0x7FFFF
            s = (vram[si] & andm) ^ xorm
            if zoom:
                s = s.repeat(zy, axis=0).repeat(zx, axis=1)
            accesses += 21
            if mode == 0:
                vram[di] = s
                accesses += w * h * zy * (zx + bool(andm))
            elif mode == 1:
                m = s != 0
                vram[di[m]] = s[m]
                accesses += (w * h * zy if andm else 0) + int(m.sum())
            elif mode == 3:                 # OR (source 0: no write)
                m = s != 0
                vram[di[m]] = vram[di[m]] | s[m]
                accesses += (w * h * zy if andm else 0) + 2 * int(m.sum())
            elif mode == 4:                 # AND (always writes)
                vram[di] = vram[di] & s
                accesses += (w * h * zy if andm else 0) + 2 * w * h * zy * zx
            elif mode == 5:                 # XOR (source 0: no write)
                m = s != 0
                vram[di[m]] = vram[di[m]] ^ s[m]
                accesses += (w * h * zy if andm else 0) + 2 * int(m.sum())
            elif mode == 6:                 # HR: transparency per nibble
                m = s != 0
                d = vram[di[m]]
                sv = s[m]
                hi = np.where(sv & 0xF0, sv & 0xF0, d & 0xF0)
                lo = np.where(sv & 0x0F, sv & 0x0F, d & 0x0F)
                vram[di[m]] = hi | lo
                accesses += (w * h * zy if andm else 0) + 2 * int(m.sum())
            else:
                raise AssertionError(f'blitter mode {mode} not emulated')
            self.blits += 1
            self.frame_blits += 1
            self.blit_pixels += w * h
            if not ctrl & 8:
                break
            addr += 21
        return accesses

    # ------------------------------------------------------------ loading
    def call(self, addr, limit=5_000_000):
        cpu = self.cpu
        cpu.sp = 0xFF
        cpu.stPushWord(0xFFFF - 1)       # RTS lands at $FFFF
        cpu.pc = addr
        for _ in range(limit):
            if cpu.pc == 0xFFFF:
                return
            self.step()
        raise AssertionError(f'call ${addr:04x} did not return (pc=${cpu.pc:04x})')

    def boot_cart(self):
        """Start like the OS does: JMP ($BFFA) of the selected bank."""
        self.set_input()
        self.mem.ram[0xD301] = 0xFF
        cpu = self.cpu
        cpu.sp = 0xFF
        cpu.pc = self.mem[0xBFFA] | (self.mem[0xBFFB] << 8)
        self.next_frame = cpu.processorCycles + FRAME_CYCLES

    def boot(self):
        if self.cart is not None:
            return self.boot_cart()
        d = self.xex
        p = 0
        run = None
        ram = self.mem.ram
        # OS defaults a loaded program relies on
        ram[0x0224] = XITVBV & 255
        ram[0x0225] = XITVBV >> 8
        self.set_input()                # sticks centred, triggers released
        while p < len(d):
            s = int.from_bytes(d[p:p + 2], 'little'); p += 2
            if s == 0xFFFF:
                continue
            e = int.from_bytes(d[p:p + 2], 'little'); p += 2
            chunk = d[p:p + e - s + 1]; p += e - s + 1
            if s == 0x2E2:
                self.call(int.from_bytes(chunk, 'little'))
            elif s == 0x2E0:
                run = int.from_bytes(chunk, 'little')
            else:
                for i, b in enumerate(chunk):
                    self.mem[s + i] = b
        assert run is not None
        cpu = self.cpu
        cpu.sp = 0xFF
        cpu.pc = run
        self.next_frame = cpu.processorCycles + FRAME_CYCLES

    # ------------------------------------------------------------ running
    def step(self):
        cpu = self.cpu
        pc = cpu.pc
        h = self.hooks.get(pc)
        if h is not None and h(self):
            return
        if pc == SETVBV:
            ram = self.mem.ram
            if cpu.a == 7:
                ram[0x224] = cpu.y
                ram[0x225] = cpu.x
            else:
                ram[0x222] = cpu.y
                ram[0x223] = cpu.x
            cpu.pc = cpu.stPopWord() + 1
            return
        if pc == CIOV:
            cpu.pc = cpu.stPopWord() + 1
            return
        if pc == SIOV and self.mem.ram[0xD301] & 1:
            self.sio()
            cpu.pc = cpu.stPopWord() + 1
            return
        if pc == XITVBV:
            cpu.y = cpu.stPop()
            cpu.x = cpu.stPop()
            cpu.a = cpu.stPop()
            cpu.p = cpu.stPop()
            cpu.pc = cpu.stPopWord()
            self.in_vbi = False
            return
        cpu.step()

    def sio(self):
        """SIOV for D1: (128-byte sectors of self.disk): R / W / P; Y = DSTATS."""
        ram = self.mem.ram
        dev, cmd = ram[0x300] + ram[0x301] - 1, ram[0x302]
        buf = ram[0x304] | ram[0x305] << 8
        n = ram[0x308] | ram[0x309] << 8
        sec = ram[0x30A] | ram[0x30B] << 8
        st = 0x8A                               # timeout: no drive
        if self.disk is not None and dev == 0x31 and 1 <= sec <= 720 and n == 128:
            o = 16 + (sec - 1) * 128
            if cmd == 0x52:
                ram[buf:buf + 128] = self.disk[o:o + 128]
                st = 1
            elif cmd in (0x57, 0x50):
                self.disk[o:o + 128] = ram[buf:buf + 128]
                st = 1
        self.sio_log = getattr(self, 'sio_log', []) + [(chr(cmd), sec, st)]
        ram[0x303] = st
        self.cpu.y = st
        self.cpu.p = (self.cpu.p & ~0x82) | (0x80 if st & 0x80 else 0)

    def vblank(self):
        """OS VBI: RTCLOK, then the deferred vector (if the CPU allows)."""
        ram = self.mem.ram
        self.frame += 1
        cpu = self.cpu
        os_off = not (ram[0xD301] & 1)
        if not os_off:                  # the OS VBI counts frames (RTCLOK)
            ram[0x14] = (ram[0x14] + 1) & 255
            if ram[0x14] == 0:
                ram[0x13] = (ram[0x13] + 1) & 255
        if os_off:
            if self.mem.ram[0xD40E] & 0x40 == 0:
                return
            vec = ram[0xFFFA] | (ram[0xFFFB] << 8)
            cpu.stPushWord(cpu.pc)
            cpu.stPush(cpu.p)
            cpu.p |= 0x04
            cpu.pc = vec
            self.pokey_log.append(bytes(self.pokey))
            return
        vec = ram[0x224] | (ram[0x225] << 8)
        if self.in_vbi or vec == 0:
            return
        self.in_vbi = True
        cpu.stPushWord(cpu.pc)
        cpu.stPush(cpu.p)
        cpu.stPush(cpu.a)
        cpu.stPush(cpu.x)
        cpu.stPush(cpu.y)
        cpu.pc = vec
        self.pokey_log.append(bytes(self.pokey))

    def timer_irq(self):
        """POKEY timer 1 (64 kHz clock, AUDF1): an IRQ when it runs out."""
        cpu = self.cpu
        per = (self.pokey[0] + 1) * 28
        nxt = getattr(self, 'irq_at', 0)
        if cpu.processorCycles < nxt:
            return
        self.irq_at = max(nxt + per, cpu.processorCycles - per)
        self.irq_count = getattr(self, 'irq_count', 0) + 1
        ram = self.mem.ram
        cpu.stPushWord(cpu.pc)
        cpu.stPush(cpu.p & ~0x10)
        cpu.p |= 0x04
        cpu.pc = ram[0xFFFE] | (ram[0xFFFF] << 8)

    def run_frames(self, n, inputs=None):
        """Run n TV frames. inputs(frame) -> dict(stick=0..15, trig=0/1, dash=0/1)."""
        cpu = self.cpu
        end = self.frame + n
        while self.frame < end:
            if inputs:
                self.set_input(**inputs(self.frame))
            target = self.next_frame
            while cpu.processorCycles < target:
                self.step()
                if self.pokey[14] & 1 and not cpu.p & 4:
                    self.timer_irq()
            self.next_frame += FRAME_CYCLES
            self.vblank()

    def set_input(self, stick=15, trig=0, dash=0, pot=0, trig1=0, stick1=15, consol=7):
        ram = self.mem.ram
        self.in_stick1 = stick1
        self.consol = consol
        # (kept outside RAM: with the OS off, page 2 belongs to the game)
        self.in_stick = stick
        self.in_trig0 = 0 if trig else 1
        self.in_trig1 = 0 if trig1 else 1
        # POT 0 / POT 1: 228 at rest, 1 while button 2 / 3 is pressed (Joy2B+)
        self.in_pot = [1 if pot & 1 else 228, 1 if pot & 2 else 228]
        self.skstat = 0xF7 if dash else 0xFF   # dash = SHIFT

    # ------------------------------------------------------------ video
    def screenshot(self, path=None, scale=2):
        """Render the XDL display (LR/SR graphics lines) to an RGB image."""
        from PIL import Image
        v = self.vregs
        xdl = v[0x41] | (v[0x42] << 8) | ((v[0x43] & 7) << 16)
        vram = self.vram
        lines = []
        ov_on = False
        addr = step = 0
        lr = False
        hires = False
        width = 320
        p = xdl
        for _ in range(256):
            c0, c1 = int(vram[p]), int(vram[p + 1]); p += 2
            rpt = 0
            if c0 & 0x20:
                rpt = int(vram[p]); p += 1
            if c0 & 0x40:
                addr = int(vram[p]) | int(vram[p + 1]) << 8 | (int(vram[p + 2]) & 7) << 16
                step = int(vram[p + 3]) | (int(vram[p + 4]) & 15) << 8
                p += 5
            if c0 & 0x80:
                p += 2
            if c1 & 0x01:
                p += 1
            if c1 & 0x02:
                p += 5
            if c1 & 0x04:
                p += 4
            if c1 & 0x08:
                w = int(vram[p]) & 3
                width = {0: 256, 1: 320, 2: 336}[w]
                p += 2
            if c0 & 0x02:
                ov_on = True
                lr = bool(c1 & 0x20)
                hires = bool(c1 & 0x10)
            if c0 & 0x04:
                ov_on = False
            for _ in range(rpt + 1):
                if ov_on:
                    n = width // 2 if lr else width
                    row = vram[(addr + np.arange(n)) & 0x7FFFF]
                    if lr:
                        row = np.repeat(row, 2)
                    if hires:                   # 2 pixels per byte
                        row = np.stack([row >> 4, row & 15], 1).reshape(-1)
                    lines.append(row)
                    addr += step
                else:
                    lines.append(np.zeros(width * 2 if hires else width, dtype=np.uint8))
            if c1 & 0x80 or len(lines) >= 240:
                break
        maxw = max(len(r) for r in lines)
        img = np.zeros((len(lines), maxw), dtype=np.uint8)
        for y, r in enumerate(lines):
            img[y, (maxw - len(r)) // 2:(maxw - len(r)) // 2 + len(r)] = r
        rgb = self.palette[1][img]
        if not self.vregs[0x40] & 4:         # VCTL no_trans clear
            rgb[img == 0] = 0                # transparent -> COLBAK black
        im = Image.fromarray(rgb, 'RGB')
        if scale > 1:
            im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        if path:
            im.save(path)
        return im

    def label(self, name, labels):
        return labels[name.upper()]


def load_labels(path):
    labels = {}
    for line in Path(path).read_text().splitlines():
        parts = line.split()
        if len(parts) == 3:
            try:
                labels[parts[2].upper()] = int(parts[1], 16)
            except ValueError:
                pass
    return labels
