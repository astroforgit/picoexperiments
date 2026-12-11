#!/usr/bin/env python3
"""Python model of the KX bytecode VM (the 6502 VM in src/vm.asm does the
same).  Used to check the compiler against the original game.

Memory is a 64 KB bytearray (the Atari address space as the VM sees it).
"""
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kxc   # noqa: E402
from kxc import OPS, LBIAS, G_BASE   # noqa: E402

M32 = 0xFFFFFFFF
SHEAP = 0xED00          # script data
FSTACK = 0xFA00         # frames
FSTACK_END = 0xFE00


def s32(v):
    v &= M32
    return v - (1 << 32) if v >> 31 else v


def norm(v, tc):
    if tc == 'c':
        v &= 0xFF
        return v - 256 if v & 0x80 else v
    if tc == 'uc':
        return v & 0xFF
    if tc == 's':
        v &= 0xFFFF
        return v - 65536 if v & 0x8000 else v
    if tc == 'us':
        return v & 0xFFFF
    return s32(v)


GAME = Path(__file__).resolve().parent.parent
G_SIZE = 0x1500
HOST_DS = 0x136F        # kx.exe data segment (image paragraphs)
G_OFF = 0x0ED2          # game data in it


def exe_image():
    d = (GAME / 'kx.exe').read_bytes()
    return d[struct.unpack_from('<H', d, 8)[0] * 16:]


def gdata():
    """Initial contents of the game data (G space) from kx.exe."""
    img = exe_image()
    a = HOST_DS * 16 + G_OFF
    return img[a:a + G_SIZE].ljust(G_SIZE, b'\0')


class Halt(Exception):
    pass


class Frame:
    def __init__(self, script, sb, ret_ip, fp, fsp, params):
        self.script, self.sb, self.ret_ip, self.fp, self.fsp = script, sb, ret_ip, fp, fsp
        self.params = params


class VM:
    def __init__(self, scripts, host):
        """scripts: list of compiled dicts by ICP index; host(vm, n, args)
        returns a value (or raises to stop)."""
        self.scripts = scripts
        self.host = host
        self.mem = bytearray(65536)
        self.mem[G_BASE:G_BASE + G_SIZE] = gdata()
        self.stack = []
        self.acc = 0
        self.ctx = []           # script contexts (nested intr 01)
        self.calls = []         # return stack inside a script
        self.sheap = SHEAP
        self.fsp = FSTACK
        self.fp = FSTACK
        self.steps = 0
        self.rng = 0x1234
        self.trace = None

    # ------------------------------------------------------------ memory
    def rd(self, a, n):
        return int.from_bytes(self.mem[a:a + n], 'little')

    def cstr(self, a):
        a &= 0xFFFF
        e = self.mem.index(0, a)
        return bytes(self.mem[a:e])

    def wr(self, a, n, v):
        self.mem[a:a + n] = (v & ((1 << (8 * n)) - 1)).to_bytes(n, 'little')

    # ------------------------------------------------------------ scripts
    def start(self, idx, arg=0):
        """Enter script idx (its main gets arg)."""
        c = self.scripts[idx]
        sb = self.sheap
        self.mem[sb:sb + len(c['data'])] = c['data']
        for p in c['ptrs']:
            self.wr(sb + p, 2, self.rd(sb + p, 2) + sb)
        self.sheap = sb + len(c['data'])
        self.ctx.append(dict(idx=idx, sb=sb, code=c['code'], ret_ip=None,
                             calls=self.calls, depth=len(self.stack), heap=sb,
                             fp=self.fp, fsp=self.fsp))
        self.calls = []
        self.code = c['code']
        self.sb = sb
        self.idx = idx
        self.stack.append(arg)
        # call main: return address None = end of script
        self.calls.append((None, self.fp, self.fsp, 1))
        self.ip = c['entry']

    def end_script(self, value):
        ctx = self.ctx.pop()
        self.sheap = ctx['heap']
        self.calls = ctx['calls']
        del self.stack[ctx['depth']:]
        self.fp, self.fsp = ctx['fp'], ctx['fsp']
        if not self.ctx:
            raise Halt(value)
        top = self.ctx[-1]
        self.code = top['code']
        self.sb = top['sb']
        self.idx = top['idx']
        self.ip = ctx['ret_ip']
        self.stack.append(value)

    # ------------------------------------------------------------ running
    def pop(self):
        return self.stack.pop()

    def push(self, v):
        self.stack.append(s32(v))

    def b(self):
        v = self.code[self.ip]
        self.ip += 1
        return v

    def w(self):
        v = struct.unpack_from('<H', self.code, self.ip)[0]
        self.ip += 2
        return v

    def addr(self, mode):
        if mode == 'G':
            return self.w()
        if mode == 'S':
            return (self.sb + self.w()) & 0xFFFF
        return (self.fp + self.b() - LBIAS) & 0xFFFF

    def run(self, max_steps=10_000_000):
        for _ in range(max_steps):
            self.step()

    def step(self):
        self.steps += 1
        op = OPS[self.b()]
        if op.startswith('LDI'):
            tc = op[3:]
            a = self.pop() & 0xFFFF
            self.push(norm(self.rd(a, {'c': 1, 'uc': 1, 's': 2, 'us': 2, 'l': 4}[tc]), tc))
        elif op.startswith('LD'):
            tc, mode = op[2:-1], op[-1]
            a = self.addr(mode)
            self.push(norm(self.rd(a, {'c': 1, 'uc': 1, 's': 2, 'us': 2, 'l': 4}[tc]), tc))
        elif op.startswith('STI'):
            n = {'b': 1, 'w': 2, 'l': 4}[op[3]]
            v = self.pop()
            a = self.pop() & 0xFFFF
            self.wr(a, n, v)
            self.push(v)
        elif op.startswith('ST'):
            n = {'b': 1, 'w': 2, 'l': 4}[op[2]]
            a = self.addr(op[3])
            v = self.stack[-1]
            self.wr(a, n, v)
        elif op.startswith('LEA'):
            self.push(self.addr(op[3]))
        elif op == 'P8':
            self.push(self.b())
        elif op == 'P8S':
            v = self.b()
            self.push(v - 256 if v & 0x80 else v)
        elif op == 'P16':
            self.push(self.w())
        elif op == 'P16S':
            v = self.w()
            self.push(v - 65536 if v & 0x8000 else v)
        elif op == 'P32':
            self.push(self.w() | (self.w() << 16))
        elif op == 'DUP':
            self.push(self.stack[-1])
        elif op == 'DROP':
            self.pop()
        elif op == 'SWAP':
            self.stack[-1], self.stack[-2] = self.stack[-2], self.stack[-1]
        elif op in BIN:
            r = self.pop()
            l = self.pop()
            self.push(BIN[op](l, r))
        elif op == 'NEG':
            self.push(-self.pop())
        elif op == 'NOT':
            self.push(~self.pop())
        elif op == 'LNOT':
            self.push(0 if self.pop() else 1)
        elif op.startswith('CAST'):
            self.push(norm(self.pop(), op[4:]))
        elif op == 'INCI':
            t = self.b()
            d = self.w()
            d = d - 65536 if d & 0x8000 else d
            tc = kxc.TYPES[t & 0x7F]
            n = {'c': 1, 'uc': 1, 's': 2, 'us': 2, 'l': 4}[tc]
            a = self.pop() & 0xFFFF
            old = norm(self.rd(a, n), tc)
            new = norm(old + d, tc)
            self.wr(a, n, new)
            self.push(old if t & 0x80 else new)
        elif op == 'JMP':
            self.ip = self.w()
        elif op == 'JZ':
            t = self.w()
            if not self.pop():
                self.ip = t
        elif op == 'JNZ':
            t = self.w()
            if self.pop():
                self.ip = t
        elif op == 'ACC':
            self.acc = self.pop()
        elif op == 'ACCW':
            self.acc = self.pop() & 0xFFFF
        elif op == 'ACC0':
            self.acc = 0
        elif op == 'JACCZ':
            t = self.w()
            if not self.acc:
                self.ip = t
        elif op == 'JACCNZ':
            t = self.w()
            if self.acc:
                self.ip = t
        elif op == 'SWITCH':
            n = self.b()
            size = self.b()
            vals = [self.w() for _ in range(n)]
            tg = [self.w() for _ in range(n)]
            dflt = self.w()
            v = self.acc & (0xFF if size == 1 else 0xFFFF)
            self.ip = dflt
            for x, t in zip(vals, tg):
                if (x & (0xFF if size == 1 else 0xFFFF)) == v:
                    self.ip = t
                    break
        elif op == 'CALL':
            t = self.w()
            argc = self.b()
            self.calls.append((self.ip, self.fp, self.fsp, argc))
            self.ip = t
        elif op == 'ENTER':
            p = self.b()
            l = self.b()
            argc = self.calls[-1][3]
            args = self.stack[len(self.stack) - argc:] if argc else []
            del self.stack[len(self.stack) - argc:]
            # the original keeps the arguments on its operand stack and
            # FP is the top: argument i at FP - 4 * (argc - i)
            self.fp = self.fsp + max(p, 4 * argc)
            for i, a in enumerate(args):
                self.wr(self.fp - 4 * (argc - i), 4, a)
            self.fsp = self.fp + ((l + 3) & ~3)
            assert self.fsp < FSTACK_END, 'frame stack overflow'
        elif op == 'RET':
            ip, fp, fsp, _ = self.calls.pop()
            self.fp, self.fsp = fp, fsp
            if ip is None:
                self.end_script(self.acc)
            else:
                self.ip = ip
                self.push(self.acc)
        elif op == 'HOST':
            n = self.w()
            argc = self.b()
            args = self.stack[len(self.stack) - argc:] if argc else []
            del self.stack[len(self.stack) - argc:]
            self.push((self.host(self, n, args) or 0) & 0xFFFF)
        elif op == 'INTR':
            i = self.b()
            argc = self.b()
            args = self.stack[len(self.stack) - argc:] if argc else []
            del self.stack[len(self.stack) - argc:]
            self.intr(i, args)
        else:
            raise RuntimeError(f'op {op}')

    def intr(self, i, a):
        if i == 0x01:                   # run script a[1] (arg a[2]), returns
            ret = self.ip
            self.start(a[1] & 0xFFFF, a[2] if len(a) > 2 else 0)
            self.ctx[-1]['ret_ip'] = ret
        elif i == 0x03:                 # chain to script a[1]
            ctx = self.ctx.pop()
            self.sheap = ctx['heap']
            self.calls = ctx['calls']
            del self.stack[ctx['depth']:]
            self.fp, self.fsp = ctx['fp'], ctx['fsp']
            self.start(a[1] & 0xFFFF, a[2] if len(a) > 2 else 0)
            self.ctx[-1]['ret_ip'] = ctx['ret_ip']
            if self.trace:
                self.trace(('chain', a[1] & 0xFFFF))
        elif i == 0x50:                 # random 0..n-1
            self.rng = (self.rng * 0x015A4E35 + 1) & M32
            self.push(((self.rng >> 16) * (a[0] & 0xFFFF)) >> 16)
        elif i == 0x51:                 # strcpy
            d, s = a[0] & 0xFFFF, a[1] & 0xFFFF
            while True:
                c = self.mem[s]
                self.mem[d] = c
                if not c:
                    break
                d += 1
                s += 1
            self.push(d)
        elif i == 0x52:                 # strcat
            d, s = a[0] & 0xFFFF, a[1] & 0xFFFF
            while self.mem[d]:
                d += 1
            while True:
                c = self.mem[s]
                self.mem[d] = c
                if not c:
                    break
                d += 1
                s += 1
            self.push(d)
        elif i == 0x53:                 # strlen
            s = a[0] & 0xFFFF
            n = 0
            while self.mem[s + n]:
                n += 1
            self.push(n)
        elif i == 0x54:                 # strcmp
            p, q = a[0] & 0xFFFF, a[1] & 0xFFFF
            while self.mem[p] == self.mem[q] and self.mem[p]:
                p += 1
                q += 1
            self.push((self.mem[p] > self.mem[q]) - (self.mem[p] < self.mem[q]))
        elif i == 0x55:                 # strchr
            s, ch = a[0] & 0xFFFF, a[1] & 0xFF
            while self.mem[s] and self.mem[s] != ch:
                s += 1
            self.push(s if self.mem[s] == ch else 0)
        elif i == 0x56:                 # memcpy
            d, s, n = a[0] & 0xFFFF, a[1] & 0xFFFF, a[2] & 0xFFFF
            self.mem[d:d + n] = self.mem[s:s + n]
            self.push(d)
        elif i == 0x57:                 # memset
            d, c, n = a[0] & 0xFFFF, a[1] & 0xFF, a[2] & 0xFFFF
            self.mem[d:d + n] = bytes([c]) * n
            self.push(d)
        else:
            self.push(0)


def _div(l, r, signed):
    if r == 0:
        return 0
    if signed:
        q = abs(l) // abs(r)
        return q if (l < 0) == (r < 0) else -q
    return (l & M32) // (r & M32)


def _mod(l, r, signed):
    if r == 0:
        return 0
    if signed:
        m = abs(l) % abs(r)
        return -m if l < 0 else m
    return (l & M32) % (r & M32)


BIN = {
    'ADD': lambda l, r: l + r, 'SUB': lambda l, r: l - r, 'MUL': lambda l, r: l * r,
    'DIVS': lambda l, r: _div(l, r, True), 'DIVU': lambda l, r: _div(l, r, False),
    'MODS': lambda l, r: _mod(l, r, True), 'MODU': lambda l, r: _mod(l, r, False),
    'SHL': lambda l, r: l << min(r & 0xFF, 32), 'SHRS': lambda l, r: s32(l) >> min(r & 0xFF, 32),
    'SHRU': lambda l, r: (l & M32) >> min(r & 0xFF, 32),
    'AND': lambda l, r: l & r, 'OR': lambda l, r: l | r, 'XOR': lambda l, r: l ^ r,
    'EQ': lambda l, r: int((l & M32) == (r & M32)), 'NE': lambda l, r: int((l & M32) != (r & M32)),
    'LTS': lambda l, r: int(s32(l) < s32(r)), 'LTU': lambda l, r: int((l & M32) < (r & M32)),
    'LES': lambda l, r: int(s32(l) <= s32(r)), 'LEU': lambda l, r: int((l & M32) <= (r & M32)),
    'GTS': lambda l, r: int(s32(l) > s32(r)), 'GTU': lambda l, r: int((l & M32) > (r & M32)),
    'GES': lambda l, r: int(s32(l) >= s32(r)), 'GEU': lambda l, r: int((l & M32) >= (r & M32)),
    'LAND': lambda l, r: int(bool(l) and bool(r)), 'LOR': lambda l, r: int(bool(l) or bool(r)),
}
