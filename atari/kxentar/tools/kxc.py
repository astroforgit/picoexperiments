#!/usr/bin/env python3
"""Compile ICP scripts (tools/icp.py ASTs) to KX bytecode for the 6502 VM.

The VM (src/vm.asm, model in tools/kxvm.py) is a stack machine with 32-bit
entries.  Memory: G (game data) at G_BASE, S (script data) at SB, L (frame)
at FP; all three are plain Atari addresses, so pointers are addresses.
ACC holds the value of the last expression statement (the original keeps
it on its operand stack for if / switch / return).

Opcodes (operands little endian):
  LD{T}{M} a     push value     T: c uc s us l   M: G abs16, S off16, L off8+0x40
  ST{T}{M} a     store, keep value on the stack (T: b w l)
  LEA{M} a       push address
  LDI{T}         pop address, push value
  STI{T}         pop value, pop address, store, push value
  P8 n  P8S n  P16 n  P16S n  P32 n   constants (zero / sign extended)
  DUP DROP SWAP
  ADD SUB MUL DIVS DIVU MODS MODU SHL SHRS SHRU AND OR XOR
  NEG NOT LNOT  EQ NE LTS LTU LES LEU GTS GTU GES GEU LAND LOR
  CAST{T}        normalise the top value to type T
  INCI T d16 post   pop address; add d (signed) to the T at it; push new or old
  JMP a  JZ a  JNZ a          (a = code offset; JZ/JNZ pop, 32-bit test)
  ACC  ACCW                   pop into ACC (ACCW: only the low word counts)
  ACC0                        ACC = 0
  JACCZ a  JACCNZ a           branch on ACC
  SWITCH n w  v.. a.. dflt    branch on ACC (w: 1 byte values, 2 word values)
  CALL a argc  ENTER P L  RET  call / function entry / return ACC
  HOST n16 argc   INTR id argc     (HOST pushes a zero-extended 16-bit result)
"""
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icp   # noqa: E402

G_BASE = 0xD800
LBIAS = 0x40

OPS = []


def _op(name):
    OPS.append(name)
    return len(OPS) - 1


TYPES = ['c', 'uc', 's', 'us', 'l']
for _t in TYPES:
    for _m in 'GSL':
        _op(f'LD{_t}{_m}')
for _t in ('b', 'w', 'l'):
    for _m in 'GSL':
        _op(f'ST{_t}{_m}')
for _m in 'GSL':
    _op(f'LEA{_m}')
for _t in TYPES:
    _op(f'LDI{_t}')
for _t in ('b', 'w', 'l'):
    _op(f'STI{_t}')
for _n in ('P8', 'P8S', 'P16', 'P16S', 'P32', 'DUP', 'DROP', 'SWAP', 'ADD', 'SUB', 'MUL',
           'DIVS', 'DIVU', 'MODS', 'MODU', 'SHL', 'SHRS', 'SHRU', 'AND', 'OR', 'XOR',
           'NEG', 'NOT', 'LNOT', 'EQ', 'NE', 'LTS', 'LTU', 'LES', 'LEU', 'GTS', 'GTU',
           'GES', 'GEU', 'LAND', 'LOR', 'CASTc', 'CASTuc', 'CASTs', 'CASTus', 'INCI',
           'JMP', 'JZ', 'JNZ', 'ACC', 'ACCW', 'ACC0', 'JACCZ', 'JACCNZ', 'SWITCH',
           'CALL', 'ENTER', 'RET', 'HOST', 'INTR'):
    _op(_n)
OP = {n: i for i, n in enumerate(OPS)}
assert len(OPS) < 256


class CompileError(Exception):
    pass


# ------------------------------------------------------------ static types
class T:
    """size 1/2/4, signed, elem: None or (elem type 0..7, far)."""
    def __init__(self, size, signed, elem=None):
        self.size, self.signed, self.elem = size, signed, elem

    @property
    def ptr(self):
        return self.elem is not None

    def esize(self):
        return icp.CSIZE[self.elem[0]] if self.elem else 1


def vtype(t):
    """Type of a variable / cast with ICP type code t (0..31)."""
    t &= 31
    if t < 8:
        return T(icp.CSIZE[t], not t & 1)
    if t < 16:
        return T(2, False, (t & 7, False))
    if t < 24:
        return T(4, False, (t & 7, True))
    return T(2, False, (t & 7, False))          # arrays: their address


def tcode(ty):
    """Load/store type letter."""
    if ty.size == 1:
        return 'c' if ty.signed else 'uc'
    if ty.size == 2:
        return 's' if ty.signed else 'us'
    return 'l'


def scode(size):
    return {1: 'b', 2: 'w', 4: 'l'}[size]


class Emitter:
    def __init__(self):
        self.code = bytearray()
        self.fix = []           # (pos, label)
        self.labels = {}

    def op(self, name, *args):
        self.code.append(OP[name])
        for a in args:
            self.code += a

    def b(self, v):
        return bytes([v & 0xFF])

    def w(self, v):
        return struct.pack('<H', v & 0xFFFF)

    def ref(self, label):
        self.fix.append((len(self.code) + 1, label))
        return b'\0\0'

    def here(self, label):
        self.labels[label] = len(self.code)


class Compiler:
    def __init__(self, script):
        self.s = script
        self.e = Emitter()
        self.nlab = 0

    def label(self):
        self.nlab += 1
        return ('L', self.nlab)

    # -------------------------------------------------------- lvalues
    def lvalue(self, n):
        """Returns (mode, operand, type): mode G/S/L (no code) or I (address
        pushed)."""
        k = n.kind
        if k == 'paren':
            return self.lvalue(n.a)
        if k == 'var':
            ty = vtype(n.type)
            if n.space == 2:
                return ('G', G_BASE + n.off, ty, n.type)
            if n.space == 1:
                return ('S', n.off, ty, n.type)
            if n.space == 0:
                return ('L', n.off, ty, n.type)
            raise CompileError('constant as lvalue')
        if k == 'un' and n.op == '*':
            pt = self.expr(n.a)
            if not pt.ptr:
                raise CompileError('deref of non pointer')
            return ('I', None, vtype(pt.elem[0]), pt.elem[0])
        if k == 'index':
            return self.index_addr(n)
        if k == 'cast':
            # (type)lvalue as assignment target: reinterpret
            m = self.lvalue(n.a)
            return (m[0], m[1], vtype(n.type), n.type)
        raise CompileError(f'not an lvalue: {k}')

    def index_addr(self, n):
        a = n.a
        while a.kind == 'paren':
            a = a.a
        if a.kind == 'var' and (a.type & 31) < 8:
            # scalar variable used as an array: address + i * size
            ty = vtype(a.type)
            self.lea(a)
            self.scaled(n.b, ty.size)
            self.e.op('ADD')
            return ('I', None, ty, a.type)
        if a.kind == 'var' and (a.type & 31) >= 24:
            # tables of near pointers to type t & 7 (all 9 uses in the
            # scripts: relocated pointer words in the script data)
            pc = 8 + (a.type & 7)
            ety = vtype(pc)
            self.lea(a)
            self.scaled(n.b, ety.size)
            self.e.op('ADD')
            return ('I', None, ety, pc)
        if a.kind == 'index':
            # x[i][j] on a scalar: both indexes scale by the element size
            m = self.index_addr(a)
            self.scaled(n.b, m[2].size)
            self.e.op('ADD')
            return m
        pt = self.expr(a)
        if not pt.ptr:
            raise CompileError('index of non pointer')
        ety = vtype(pt.elem[0])
        self.scaled(n.b, ety.size)
        self.e.op('ADD')
        return ('I', None, ety, pt.elem[0])

    def scaled(self, idx, size):
        self.expr(idx)
        if size == 2:
            self.e.op('P8', b'\1')
            self.e.op('SHL')
        elif size == 4:
            self.e.op('P8', b'\2')
            self.e.op('SHL')

    def lea(self, v):
        e = self.e
        if v.space == 2:
            e.op('P16', e.w(G_BASE + v.off))
        elif v.space == 1:
            e.op('LEAS', e.w(v.off))
        else:
            e.op('LEAL', e.b(v.off + LBIAS))

    def load(self, lv):
        mode, a, ty, _ = lv
        e = self.e
        tc = tcode(ty)
        if mode == 'I':
            e.op('LDI' + tc)
        elif mode == 'G':
            e.op('LD' + tc + 'G', e.w(a))
        elif mode == 'S':
            e.op('LD' + tc + 'S', e.w(a))
        else:
            e.op('LD' + tc + 'L', e.b(a + LBIAS))
        return ty

    def store(self, lv):
        """Value on the stack (and, for I, the address under it)."""
        mode, a, ty, _ = lv
        e = self.e
        sc = scode(ty.size)
        if mode == 'I':
            e.op('STI' + sc)
        elif mode == 'G':
            e.op('ST' + sc + 'G', e.w(a))
        elif mode == 'S':
            e.op('ST' + sc + 'S', e.w(a))
        else:
            e.op('ST' + sc + 'L', e.b(a + LBIAS))

    def addr_of(self, lv):
        """Push the address of an lvalue (G/S/L) - I already has it."""
        mode, a, ty, _ = lv
        e = self.e
        if mode == 'G':
            e.op('P16', e.w(a))
        elif mode == 'S':
            e.op('LEAS', e.w(a))
        elif mode == 'L':
            e.op('LEAL', e.b(a + LBIAS))

    # -------------------------------------------------------- expressions
    def expr(self, n):
        """Emit code pushing the value of n; return its static type."""
        e = self.e
        k = n.kind
        if k == 'paren':
            return self.expr(n.a)
        if k == 'const':
            v = n.value
            size = icp.CSIZE[n.type]
            signed = not n.type & 1
            if 0 <= v < 256:
                e.op('P8', e.b(v))
            elif -128 <= v < 0:
                e.op('P8S', e.b(v))
            elif 0 <= v < 65536:
                e.op('P16', e.w(v))
            elif -32768 <= v < 0:
                e.op('P16S', e.w(v))
            else:
                e.op('P32', struct.pack('<I', v & 0xFFFFFFFF))
            return T(size, signed)
        if k == 'var':
            t = n.type & 31
            if t >= 24:                 # array: its address
                self.lea(n)
                return vtype(t)
            return self.load(self.lvalue(n))
        if k in ('index',) or (k == 'un' and n.op == '*'):
            lv = self.lvalue(n)
            return self.load(lv)
        if k == 'un':
            if n.op == '&':
                lv = self.lvalue(n.a)
                self.addr_of(lv)
                return T(2, False, (lv[3] & 7, False))
            if n.op in ('++', '--'):
                return self.incdec(n.a, n.op, post=False)
            ty = self.expr(n.a)
            if n.op == '-':
                e.op('NEG')
                return T(ty.size, True)
            if n.op == '~':
                e.op('NOT')
                return ty
            if n.op == '!':
                e.op('LNOT')
                return T(2, True)
            if n.op == '+':
                return T(ty.size, True)
            raise CompileError(n.op)
        if k == 'post':
            return self.incdec(n.a, n.op, post=True)
        if k == 'cast':
            ty = self.expr(n.a)
            nt = vtype(n.type)
            if nt.size < 4 and not nt.ptr:
                e.op('CAST' + tcode(nt))
            elif nt.ptr and nt.size == 2:
                e.op('CASTus')
            return nt
        if k == 'assign':
            return self.assign(n)
        if k == 'bin':
            return self.binop(n)
        if k == 'cond':
            self.expr(n.c)
            lf, le = self.label(), self.label()
            e.op('JZ', e.ref(lf))
            ta = self.expr(n.a)
            e.op('JMP', e.ref(le))
            e.here(lf)
            tb = self.expr(n.b)
            e.here(le)
            return tb
        if k == 'call':
            for a in n.args:
                self.expr(a)
            e.op('CALL', e.ref(('C', n.addr)), e.b(len(n.args)))
            return T(4, True)
        if k == 'intr':
            if n.id == 0x19:
                fn = n.args[0]
                if fn.kind != 'const':
                    raise CompileError('host call with variable number')
                for a in n.args[1:]:
                    self.expr(a)
                e.op('HOST', e.w(fn.value), e.b(len(n.args) - 1))
                return T(2, False)          # the interpreter zero-extends AX
            else:
                for a in n.args:
                    self.expr(a)
                e.op('INTR', e.b(n.id), e.b(len(n.args)))
            return T(4, True)
        raise CompileError(f'expr {k}')

    def incdec(self, target, op, post):
        lv = self.lvalue(target)
        ty = lv[2]
        d = ty.esize() if ty.ptr else 1
        if op == '--':
            d = -d
        self.addr_of(lv)
        tc = TYPES.index(tcode(ty))
        self.e.op('INCI', self.e.b(tc | (0x80 if post else 0)), self.e.w(d))
        return ty

    def assign(self, n):
        e = self.e
        lv = self.lvalue(n.a)
        ty = lv[2]
        if n.op == '=':
            if lv[0] == 'I':
                self.expr(n.b)
            else:
                self.expr(n.b)
            self.store(lv)
            return ty
        # compound: address once
        if lv[0] != 'I':
            self.addr_of(lv)
            lv = ('I', None, ty, lv[3])
        e.op('DUP')
        self.load(lv)
        op = n.op[:-1]
        bt = self.expr(n.b)
        if ty.ptr and op in ('+', '-'):
            sz = ty.esize()
            if sz > 1:
                e.op('P8', e.b(sz))
                e.op('MUL')
        self.arith(op, ty, bt)
        self.store(lv)
        return ty

    def ptr_type(self, n):
        """Static type of n without emitting code."""
        mark = len(self.e.code), len(self.e.fix)
        ty = self.expr(n)
        del self.e.code[mark[0]:]
        del self.e.fix[mark[1]:]
        return ty.ptr

    def arith(self, op, lt, rt):
        e = self.e
        signed = lt.signed or rt.signed
        simple = {'+': 'ADD', '-': 'SUB', '*': 'MUL', '&': 'AND', '|': 'OR', '^': 'XOR',
                  '<<': 'SHL'}
        if op in simple:
            e.op(simple[op])
        elif op == '/':
            e.op('DIVS' if signed else 'DIVU')
        elif op == '%':
            e.op('MODS' if signed else 'MODU')
        elif op == '>>':
            e.op('SHRS' if lt.signed else 'SHRU')
        else:
            raise CompileError(op)

    def binop(self, n):
        e = self.e
        op = n.op
        lt = self.expr(n.a)
        if op in ('+', '-') and lt.ptr:
            rt = self.expr(n.b)
            if rt.ptr and op == '-':
                e.op('SUB')
                if lt.esize() > 1:
                    e.op('P8', e.b(lt.esize()))
                    e.op('DIVS')
                return T(2, True)
            if lt.esize() > 1:
                e.op('P8', e.b(lt.esize()))
                e.op('MUL')
            e.op('ADD' if op == '+' else 'SUB')
            return lt
        if op == '+' and not lt.ptr and self.ptr_type(n.b):
            rt = self.expr(n.b)             # n + p: scale n (under p)
            sz = rt.esize()
            if sz > 1:
                e.op('SWAP')
                e.op('P8', e.b(sz))
                e.op('MUL')
            e.op('ADD')
            return rt
        rt = self.expr(n.b)
        signed = (lt.signed or rt.signed) and not (lt.ptr or rt.ptr)
        cmp = {'==': 'EQ', '!=': 'NE'}
        if op in cmp:
            e.op(cmp[op])
            return T(2, True)
        if op in ('<', '<=', '>', '>='):
            base = {'<': 'LT', '<=': 'LE', '>': 'GT', '>=': 'GE'}[op]
            e.op(base + ('S' if signed else 'U'))
            return T(2, True)
        if op == '&&':
            e.op('LAND')
            return T(2, True)
        if op == '||':
            e.op('LOR')
            return T(2, True)
        self.arith(op, lt, rt)
        # result: right operand's size, signed if either is
        return T(rt.size, signed)

    # -------------------------------------------------------- statements
    def compile(self):
        e = self.e
        s = self.s
        st = s.statements()
        for o, k, f in st:
            e.here(('C', o))
            if k == 'line' or k == 'empty' or k == 'table':
                continue
            if k == 'func':
                e.here(('F', o))
                e.op('ENTER', e.b(f['params']), e.b(f['locals']))
            elif k == 'expr':
                ty = self.expr(f['e'])
                e.op('ACC' if ty.size == 4 else 'ACCW')
            elif k == 'zero':
                e.op('ACC0')
            elif k == 'if':
                e.op('JACCNZ', e.ref(('C', f['t'])))
                e.op('JMP', e.ref(('C', f['f'])))
            elif k == 'iftrue':
                e.op('JACCNZ', e.ref(('C', f['t'])))
            elif k == 'iffalse':
                e.op('JACCZ', e.ref(('C', f['t'])))
            elif k == 'goto':
                e.op('JMP', e.ref(('C', f['t'])))
            elif k == 'return':
                e.op('RET')
            elif k == 'switch':
                cases = f['cases']
                e.op('SWITCH', e.b(len(cases)), e.b(f['size']))
                for v, t in cases:
                    e.code += e.w(v)
                for v, t in cases:
                    e.fix.append((len(e.code), ('C', t)))
                    e.code += b'\0\0'
                e.fix.append((len(e.code), ('C', f['default'])))
                e.code += b'\0\0'
            elif k == 'data':
                continue
            else:
                raise CompileError(k)
        for pos, lab in e.fix:
            if lab not in e.labels:
                raise CompileError(f'undefined label {lab}')
            struct.pack_into('<H', e.code, pos, e.labels[lab])
        entry = e.labels.get(('C', s.entry))
        if entry is None:
            raise CompileError('entry is not a statement')
        self.relocs = sorted(pos for pos, _ in e.fix)
        return bytes(e.code), entry


def compile_script(s):
    c = Compiler(s)
    code, entry = c.compile()
    data, ptrs = s.data_init
    return dict(code=code, entry=entry, data=bytes(data), ptrs=sorted(ptrs),
                relocs=c.relocs, name=s.names[0] if s.names else '')


def relocate(c, base):
    """Code with every code reference made absolute (code placed at base)."""
    code = bytearray(c['code'])
    for pos in c['relocs']:
        struct.pack_into('<H', code, pos, struct.unpack_from('<H', code, pos)[0] + base)
    return bytes(code), c['entry'] + base


if __name__ == '__main__':
    tot = 0
    for i, s in icp.load_all():
        try:
            c = compile_script(s)
            tot += len(c['code'])
        except CompileError as ex:
            print(i, s.names[0], 'ERROR', ex)
    print('bytecode total', tot)
