#!/usr/bin/env python3
"""Disassembler for the Playdate's Lua 5.4 bytecode (32-bit ints and floats).

The Playdate runtime uses the Lua 5.4.0-beta opcode table (one LOADBOOL
instead of LOADFALSE/LFALSESKIP/LOADTRUE), with those three appended
after EXTRAARG as opcodes 81-83.

Prints each function with its instructions, and alongside each one a
reconstructed expression (register contents are tracked inside straight-line
code), so the listing reads almost like source:

    python3 tools/luadis.py pdx-out/lua/gameRes/Hero.luac
    python3 tools/luadis.py --all      # writes pdx-out/lua-dis/*.txt
"""
import struct
import sys
from pathlib import Path

OPS = ('MOVE LOADI LOADF LOADK LOADKX LOADBOOL LOADNIL '
       'GETUPVAL SETUPVAL GETTABUP GETTABLE GETI GETFIELD SETTABUP SETTABLE '
       'SETI SETFIELD NEWTABLE SELF ADDI ADDK SUBK MULK MODK POWK DIVK IDIVK '
       'BANDK BORK BXORK SHRI SHLI ADD SUB MUL MOD POW DIV IDIV BAND BOR BXOR '
       'SHL SHR MMBIN MMBINI MMBINK UNM BNOT NOT LEN CONCAT CLOSE TBC JMP EQ '
       'LT LE EQK EQI LTI LEI GTI GEI TEST TESTSET CALL TAILCALL RETURN '
       'RETURN0 RETURN1 FORLOOP FORPREP TFORPREP TFORCALL TFORLOOP SETLIST '
       'CLOSURE VARARG VARARGPREP EXTRAARG LOADFALSE LFALSESKIP LOADTRUE').split()

BINK = {'ADDK': '+', 'SUBK': '-', 'MULK': '*', 'MODK': '%', 'POWK': '^',
        'DIVK': '/', 'IDIVK': '//', 'BANDK': '&', 'BORK': '|', 'BXORK': '~'}
BIN = {'ADD': '+', 'SUB': '-', 'MUL': '*', 'MOD': '%', 'POW': '^', 'DIV': '/',
       'IDIV': '//', 'BAND': '&', 'BOR': '|', 'BXOR': '~', 'SHL': '<<',
       'SHR': '>>'}


class Reader:
    def __init__(self, b):
        self.b = b
        self.p = 0

    def byte(self):
        v = self.b[self.p]
        self.p += 1
        return v

    def size(self):
        x = 0
        while True:
            c = self.byte()
            x = (x << 7) | (c & 0x7f)
            if c & 0x80:
                return x

    def raw(self, n):
        v = self.b[self.p:self.p + n]
        self.p += n
        return v

    def string(self):
        n = self.size()
        if n == 0:
            return None
        return self.raw(n - 1).decode('latin-1')


class Proto:
    pass


def read_proto(r, parent_src):
    f = Proto()
    f.source = r.string() or parent_src
    f.line, f.lastline = r.size(), r.size()
    f.nparams, f.vararg, f.maxstack = r.byte(), r.byte(), r.byte()
    n = r.size()
    f.code = list(struct.unpack('<%dI' % n, r.raw(4 * n)))
    f.k = []
    for _ in range(r.size()):
        t = r.byte()
        if t == 0:
            f.k.append(None)
        elif t == 1:
            f.k.append(False)
        elif t == 17:
            f.k.append(True)
        elif t == 3:
            f.k.append(struct.unpack('<i', r.raw(4))[0])
        elif t == 19:
            f.k.append(round(struct.unpack('<f', r.raw(4))[0], 6))
        elif t in (4, 20):
            f.k.append(r.string())
        else:
            raise ValueError('constant type %d' % t)
    f.upv = [(r.byte(), r.byte(), r.byte()) for _ in range(r.size())]
    f.protos = [read_proto(r, f.source) for _ in range(r.size())]
    f.lineinfo = r.raw(r.size())
    f.abslines = [(r.size(), r.size()) for _ in range(r.size())]
    f.locvars = [(r.string(), r.size(), r.size()) for _ in range(r.size())]
    f.upnames = [r.string() for _ in range(r.size())]
    return f


def load(path):
    b = Path(path).read_bytes()
    assert b[:5] == b'\x1bLuaT', 'not Lua 5.4'
    r = Reader(b)
    r.p = 4 + 1 + 1 + 6 + 3 + 4 + 4
    r.byte()                                 # main upvalue count
    return read_proto(r, '?')


def kstr(v):
    if isinstance(v, str):
        return repr(v)
    if v is None:
        return 'nil'
    if v is True:
        return 'true'
    if v is False:
        return 'false'
    return str(v)


def ident(v):
    return v if isinstance(v, str) and v.isidentifier() else None


def lines_of(f):
    out = []
    line = f.line
    absmap = dict(f.abslines)
    for pc, d in enumerate(f.lineinfo):
        if pc in absmap:
            line = absmap[pc]
        elif d == 0x80:
            pass
        else:
            line += d - 256 if d > 127 else d
        out.append(line)
    return out


def local_name(f, reg, pc):
    """Name of the active local in register reg at pc (or None)."""
    active = [n for n, s, e in f.locvars if s <= pc < e]
    return active[reg] if reg < len(active) else None


def dis(f, out, name='main', depth=0):
    ind = '  ' * depth
    out.append('%sfunction %s  (line %d-%d, params %d%s, %d constants)' % (
        ind, name, f.line, f.lastline, f.nparams, ', vararg' if f.vararg else '',
        len(f.k)))
    lines = lines_of(f)
    regs = {}
    # jump targets reset register tracking
    targets = set()
    for pc, ins in enumerate(f.code):
        op = OPS[ins & 0x7f]
        if op in ('JMP',):
            targets.add(pc + 1 + ((ins >> 7) - 0xffffff))
        if op in ('FORLOOP', 'TFORLOOP'):
            targets.add(pc + 1 - (ins >> 15))
        if op in ('FORPREP', 'TFORPREP'):
            targets.add(pc + 1 + (ins >> 15))

    def R(i, pc):
        n = local_name(f, i, pc)
        if n and n != '(for state)':
            return n
        return regs.get(i, 'r%d' % i)

    def U(i):
        return f.upnames[i] if i < len(f.upnames) and f.upnames[i] else 'u%d' % i

    def RK(c, k, pc):
        return kstr(f.k[c]) if k else R(c, pc)

    sub = 0
    for pc, ins in enumerate(f.code):
        if pc in targets:
            regs = {}
        o = ins & 0x7f
        op = OPS[o]
        A = (ins >> 7) & 0xff
        k = (ins >> 15) & 1
        B = (ins >> 16) & 0xff
        C = (ins >> 24) & 0xff
        Bx = ins >> 15
        sBx = Bx - 0xffff
        sJ = (ins >> 7) - 0xffffff
        sC = C - 127
        sB = B - 127
        txt = ''
        val = None
        if op == 'MOVE':
            val = R(B, pc)
        elif op == 'LOADI':
            val = str(sBx)
        elif op == 'LOADF':
            val = str(float(sBx))
        elif op == 'LOADK':
            val = kstr(f.k[Bx])
        elif op == 'LOADFALSE':
            val = 'false'
        elif op == 'LFALSESKIP':
            val = 'false'
            txt = 'skip next'
        elif op == 'LOADTRUE':
            val = 'true'
        elif op == 'LOADBOOL':
            val = 'true' if B else 'false'
            if C:
                txt = 'skip next'
        elif op == 'LOADNIL':
            for i in range(A, A + B + 1):
                regs[i] = 'nil'
            txt = 'r%d..r%d = nil' % (A, A + B)
        elif op == 'GETUPVAL':
            val = U(B)
        elif op == 'SETUPVAL':
            txt = '%s = %s' % (U(B), R(A, pc))
        elif op == 'GETTABUP':
            t = U(B)
            key = f.k[C]
            val = key if t == '_ENV' and ident(key) else '%s[%s]' % (t, kstr(key))
        elif op == 'GETTABLE':
            val = '%s[%s]' % (R(B, pc), R(C, pc))
        elif op == 'GETI':
            val = '%s[%d]' % (R(B, pc), C)
        elif op == 'GETFIELD':
            key = f.k[C]
            val = '%s.%s' % (R(B, pc), key) if ident(key) else '%s[%s]' % (R(B, pc), kstr(key))
        elif op == 'SETTABUP':
            t = U(A)
            key = f.k[B]
            lhs = key if t == '_ENV' and ident(key) else '%s[%s]' % (t, kstr(key))
            txt = '%s = %s' % (lhs, RK(C, k, pc))
        elif op == 'SETTABLE':
            txt = '%s[%s] = %s' % (R(A, pc), R(B, pc), RK(C, k, pc))
        elif op == 'SETI':
            txt = '%s[%d] = %s' % (R(A, pc), B, RK(C, k, pc))
        elif op == 'SETFIELD':
            key = f.k[B]
            txt = '%s.%s = %s' % (R(A, pc), key, RK(C, k, pc))
        elif op == 'NEWTABLE':
            val = '{}'
        elif op == 'SELF':
            obj = R(B, pc)
            regs[A + 1] = obj
            regs[A] = '%s:%s' % (obj, kstr(f.k[C]).strip("'") if k else R(C, pc))
            txt = 'self-call prep %s' % regs[A]
        elif op == 'ADDI':
            val = '(%s + %d)' % (R(B, pc), sC)
        elif op in BINK:
            val = '(%s %s %s)' % (R(B, pc), BINK[op], kstr(f.k[C]))
        elif op in ('SHRI', 'SHLI'):
            val = '(%s %s %d)' % (R(B, pc), '>>' if op == 'SHRI' else '<<', sC)
        elif op in BIN:
            val = '(%s %s %s)' % (R(B, pc), BIN[op], R(C, pc))
        elif op in ('MMBIN', 'MMBINI', 'MMBINK'):
            txt = '-'
        elif op == 'UNM':
            val = '-%s' % R(B, pc)
        elif op == 'BNOT':
            val = '~%s' % R(B, pc)
        elif op == 'NOT':
            val = 'not %s' % R(B, pc)
        elif op == 'LEN':
            val = '#%s' % R(B, pc)
        elif op == 'CONCAT':
            val = ' .. '.join(R(i, pc) for i in range(A, A + B))
        elif op == 'JMP':
            txt = 'goto %d' % (pc + 1 + sJ)
        elif op in ('EQ', 'LT', 'LE'):
            sym = {'EQ': '==', 'LT': '<', 'LE': '<='}[op]
            txt = 'if (%s %s %s) %s then skip' % (R(A, pc), sym, R(B, pc), '~=' if False else ('!=' if k else '=='))
            txt = 'if %s(%s %s %s) then skip next' % ('' if not k else 'not ', R(A, pc), sym, R(B, pc))
        elif op == 'EQK':
            txt = 'if %s(%s == %s) then skip next' % ('' if not k else 'not ', R(A, pc), kstr(f.k[B]))
        elif op in ('EQI', 'LTI', 'LEI', 'GTI', 'GEI'):
            sym = {'EQI': '==', 'LTI': '<', 'LEI': '<=', 'GTI': '>', 'GEI': '>='}[op]
            txt = 'if %s(%s %s %d) then skip next' % ('' if not k else 'not ', R(A, pc), sym, sB)
        elif op == 'TEST':
            txt = 'if %s%s then skip next' % ('' if not k else 'not ', R(A, pc))
        elif op == 'TESTSET':
            txt = 'if %s%s then skip next else r%d = it' % ('' if not k else 'not ', R(B, pc), A)
        elif op in ('CALL', 'TAILCALL'):
            fn = R(A, pc)
            if B == 0:
                args = [R(i, pc) for i in range(A + 1, A + 4)] + ['...']
            else:
                args = [R(i, pc) for i in range(A + 1, A + B)]
            if ':' in fn and args:
                args = args[1:]
            call = '%s(%s)' % (fn, ', '.join(args))
            if op == 'TAILCALL':
                txt = 'return ' + call
            elif C == 1:
                txt = call
            else:
                for i in range(A, A + 8):
                    regs.pop(i, None)
                regs[A] = call
                txt = ('r%d = ' % A if C != 2 else 'r%d = ' % A) + call
            if C == 1:
                for i in range(A, A + 8):
                    regs.pop(i, None)
        elif op == 'RETURN':
            n = B - 1
            txt = 'return ' + ', '.join(R(i, pc) for i in range(A, A + max(n, 0)))
        elif op == 'RETURN0':
            txt = 'return'
        elif op == 'RETURN1':
            txt = 'return ' + R(A, pc)
        elif op == 'FORPREP':
            txt = 'for %s = %s, %s, %s  (exit -> %d)' % (
                local_name(f, A + 3, pc + 1) or 'r%d' % (A + 3), R(A, pc), R(A + 1, pc), R(A + 2, pc), pc + Bx + 2)
        elif op == 'FORLOOP':
            txt = 'next -> %d' % (pc + 1 - Bx)
        elif op == 'TFORPREP':
            txt = 'for in %s (-> %d)' % (R(A, pc), pc + 1 + Bx)
        elif op == 'TFORCALL':
            txt = 'iterate'
        elif op == 'TFORLOOP':
            txt = 'loop -> %d' % (pc + 1 - Bx)
        elif op == 'SETLIST':
            txt = 'list fill'
        elif op == 'CLOSURE':
            val = 'function#%d' % Bx
        elif op == 'VARARG':
            val = '...'
        if val is not None:
            regs[A] = val
            nm = local_name(f, A, pc + 1)
            txt = '%s = %s' % (nm or 'r%d' % A, val)
            if nm:
                regs.pop(A, None)
            if op == 'CLOSURE':
                regs[A] = 'function#%d' % Bx
        if op in ('MMBIN', 'MMBINI', 'MMBINK', 'VARARGPREP', 'EXTRAARG'):
            continue
        out.append('%s  %4d [%4d] %-9s %s' % (ind, pc, lines[pc] if pc < len(lines) else 0, op, txt))
    for i, p in enumerate(f.protos):
        out.append('')
        dis(p, out, '%s#%d' % (name, i), depth + 1)


def main():
    if sys.argv[1:] == ['--all']:
        root = Path(__file__).resolve().parents[1] / 'pdx-out'
        dst = root / 'lua-dis'
        for p in sorted((root / 'lua').rglob('*.luac')):
            if 'CoreLibs' in p.parts:
                continue
            rel = p.relative_to(root / 'lua').with_suffix('.txt')
            out = []
            dis(load(p), out)
            (dst / rel).parent.mkdir(parents=True, exist_ok=True)
            (dst / rel).write_text('\n'.join(out) + '\n')
        print('written to', dst)
        return
    for a in sys.argv[1:]:
        out = []
        dis(load(a), out)
        print('\n'.join(out))


if __name__ == '__main__':
    main()
