#!/usr/bin/env python3
"""Knights of Xentar ICP scripts (KXICP.VOL): parser / decompiler.

The scripts are tokenized C, run by an interpreter in kx.exe (segment 0xF3B,
image 0xF3B0).  Facts read from that interpreter:

Header (words): 'IC', version 2, [4] ?, [6] data size, [8] code length,
  [0xA] entry point (code relative), [0xC] file size, [0x10] code start,
  [0x12] data initialiser table, [0x14] source file name table.

Data initialiser: { word offset ($FFFF = end), byte flags, ... }
  flags & $C0 == 0: count = 1 << (flags & 3) bytes follow (flags & $20:
  pointer words, relocated);  else count byte (and high byte if $40), and
  flags & $20 clear: count << (flags & 3) bytes follow.

Operands (0x00-0x67): bits 5-6 = storage: 0x00 local (frame), 0x20 script
  data, 0x40 game data (shared), 0x60 constant.  Low 5 bits = type:
  0 char, 1 uchar, 2 short, 3 ushort, 4 long, 5 ulong, 6 (4 bytes), 7 (1),
  8-15 near pointer to type t&7, 16-23 far pointer, 24-31 arrays.
  Variables are followed by a 16-bit offset; constants by 1/2/4 bytes.

All arithmetic is 32-bit; a value is truncated only when stored.
Comparisons and / % are signed when either side is signed.

Expression tokens (precedence: lower binds tighter):
  80 *  81 /  82 %      (2)      83 +  84 -  (3)
  85 << 86 >> 87 rol 88 ror (4)  89 &  (7)  8a ^ (8)  8b | (9)
  8c [ ... c3 ]  (postfix)
  90 =  91-9c op= (same order as 80-8b)   (14, right to left)
  a0 <  a1 <=  a2 >  a3 >=  (5)   a4 ==  a5 != (6)
  a6 && (10, both sides evaluated)  a7 || (11)  a8 ^^ (11)
  b0 *x  b1 &x  b2 -x  b3 ~x  b4 !x  b5 ++  b6 --  b7 (cast) T  b8 +x
  b5/b6 after an operand: x++ / x--
  c0 ( c2 )   c1 ADDR args c4: call script function   bd ,
  c5 ID args c6: call intrinsic ID (0x19: host function, first arg = number)
  c7 T    ? (jump to T when false)     c8 T  :  (jump to T)
  bc ;  ends the expression

Statement tokens:
  e0 expr bc        expression; its value stays for e1/e9/ea/e6
  e1 Tt Tf          if value goto Tt else goto Tf
  e2 S Ttab Tdef    switch on value: table = count, values (S=1 byte,
                    else word), targets
  e3 T              goto T        e4 B   goto +B (signed byte)
  e5 P L            function entry: P = parameter bytes, L = locals
  e6 T              return value (T = return type; top level: end)
  e7                no-op         e8     value = 0
  e9 T              goto T if value     ea T  goto T if not value
  eb B              no-op (skips a byte)
  ec F LINE         source position
Jump targets are relative to the code start.
"""
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import vol   # noqa: E402

BINOP = {0x80: '*', 0x81: '/', 0x82: '%', 0x83: '+', 0x84: '-', 0x85: '<<',
         0x86: '>>', 0x87: 'rol', 0x88: 'ror', 0x89: '&', 0x8a: '^', 0x8b: '|',
         0xa0: '<', 0xa1: '<=', 0xa2: '>', 0xa3: '>=', 0xa4: '==', 0xa5: '!=',
         0xa6: '&&', 0xa7: '||', 0xa8: '^^'}
PREC = {}
for t in (0x80, 0x81, 0x82):
    PREC[t] = 2
for t in (0x83, 0x84):
    PREC[t] = 3
for t in range(0x85, 0x89):
    PREC[t] = 4
for t in range(0xa0, 0xa4):
    PREC[t] = 5
PREC.update({0xa4: 6, 0xa5: 6, 0x89: 7, 0x8a: 8, 0x8b: 9, 0xa6: 10, 0xa7: 11,
             0xa8: 11})
ASSIGN = {0x90: '='}
for i, t in enumerate(range(0x80, 0x8c)):
    ASSIGN[0x91 + i] = BINOP[t] + '='
UNARY = {0xb0: '*', 0xb1: '&', 0xb2: '-', 0xb3: '~', 0xb4: '!', 0xb5: '++',
         0xb6: '--', 0xb8: '+'}
TYPES = ['char', 'uchar', 'short', 'ushort', 'long', 'ulong', 'float', 'byte7']
SIZE = [1, 1, 2, 2, 4, 4, 4, 1, 2, 2, 2, 2, 2, 2, 2, 2,
        4, 4, 4, 4, 4, 4, 4, 4, 2, 2, 2, 2, 2, 2, 4, 1]
CSIZE = [1, 1, 2, 2, 4, 4, 4, 1]


def tname(t):
    t &= 31
    if t < 8:
        return TYPES[t]
    if t < 16:
        return TYPES[t & 7] + '*'
    if t < 24:
        return TYPES[t & 7] + ' far*'
    return TYPES[t & 7] + '[]'


class Node:
    """Expression node: kind + fields."""
    def __init__(self, kind, **kw):
        self.kind = kind
        self.__dict__.update(kw)

    def __repr__(self):
        return fmt(self)


def fmt(n):
    k = n.kind
    if k == 'const':
        return str(n.value) if -10 < n.value < 10 else hex(n.value)
    if k == 'var':
        sp = {0: 'L', 1: 'S', 2: 'G'}[n.space]
        return f'{sp}{tname(n.type)}[{n.off:#x}]' if n.space != 0 else \
            f'L{tname(n.type)}[{n.off:+d}]'
    if k == 'bin':
        return f'({fmt(n.a)} {n.op} {fmt(n.b)})'
    if k == 'assign':
        return f'{fmt(n.a)} {n.op} {fmt(n.b)}'
    if k == 'un':
        return f'{n.op}{fmt(n.a)}'
    if k == 'post':
        return f'{fmt(n.a)}{n.op}'
    if k == 'cast':
        return f'({tname(n.type)}){fmt(n.a)}'
    if k == 'index':
        return f'{fmt(n.a)}[{fmt(n.b)}]'
    if k == 'cond':
        return f'({fmt(n.c)} ? {fmt(n.a)} : {fmt(n.b)})'
    if k == 'call':
        return f'fn_{n.addr:04x}(' + ', '.join(fmt(a) for a in n.args) + ')'
    if k == 'intr':
        if n.id == 0x19 and n.args and n.args[0].kind == 'const':
            return f'host_{n.args[0].value:02x}(' + ', '.join(fmt(a) for a in n.args[1:]) + ')'
        return f'intr_{n.id:02x}(' + ', '.join(fmt(a) for a in n.args) + ')'
    if k == 'paren':
        return fmt(n.a)
    return k


class ParseError(Exception):
    pass


class Script:
    def __init__(self, data, name=''):
        self.d = data
        self.name = name
        h = struct.unpack_from('<12H', data, 0)
        if data[:2] != b'IC' or h[1] != 2:
            raise ParseError('not an ICP script')
        self.h = h
        self.data_size = h[3]
        self.code = h[8]
        self.entry = h[5]
        self.end = h[6]
        self.init_off = h[9]
        self.names = self._names()
        self.data_init = self._data_init()

    def _names(self):
        out = []
        p = self.h[10]
        first = struct.unpack_from('<H', self.d, p)[0]
        while p < first:
            o = struct.unpack_from('<H', self.d, p)[0]
            e = self.d.index(b'\0', o)
            out.append(self.d[o:e].decode('latin-1'))
            p += 2
        return out

    def _data_init(self):
        """Returns (bytearray data, set of pointer offsets)."""
        d = self.d
        mem = bytearray(self.data_size)
        ptrs = set()
        p = self.init_off
        while True:
            off = struct.unpack_from('<H', d, p)[0]
            p += 2
            if off == 0xFFFF:
                break
            fl = d[p]
            p += 1
            cl = fl & 3
            if not fl & 0xC0:
                n = 1 << cl
                if fl & 0x20:
                    for i in range(n):
                        w = struct.unpack_from('<H', d, p)[0]
                        p += 2
                        struct.pack_into('<H', mem, off + 2 * i, w)
                        ptrs.add(off + 2 * i)
                        if i + 1 < n:       # the next word is copied as is
                            pass
                    continue
                mem[off:off + n] = d[p:p + n]
                p += n
                continue
            cnt = d[p]
            p += 1
            if fl & 0x40:
                cnt |= d[p] << 8
                p += 1
            if not fl & 0x20:
                n = cnt << cl
                mem[off:off + n] = d[p:p + n]
                p += n
                continue
            # pointer list: a bit mask (cnt bits) says which words relocate
            mask_at = p
            p += (cnt + 7) >> 3
            bit = 0x80
            mb = mask_at
            for i in range(cnt):
                if fl & 2:              # far pointers: 4 bytes each
                    w = d[p:p + 4]
                    p += 4
                    mem[off + 4 * i:off + 4 * i + 4] = w
                    if d[mb] & bit:
                        ptrs.add(off + 4 * i)
                else:
                    w = d[p:p + 2]
                    p += 2
                    mem[off + 2 * i:off + 2 * i + 2] = w
                    if d[mb] & bit:
                        ptrs.add(off + 2 * i)
                bit >>= 1
                if not bit:
                    bit = 0x80
                    mb += 1
        return mem, ptrs

    # ------------------------------------------------------------ tokens
    def b(self, p):
        if p >= self.end:
            raise ParseError(f'past end at {p:#x}')
        return self.d[p]

    def w(self, p):
        return struct.unpack_from('<H', self.d, p)[0]

    def sw(self, p):
        return struct.unpack_from('<h', self.d, p)[0]

    def operand(self, p):
        t = self.b(p)
        if t >= 0x60:
            n = CSIZE[t & 7]
            raw = int.from_bytes(self.d[p + 1:p + 1 + n], 'little')
            signed = not (t & 1)
            if signed and raw >> (8 * n - 1):
                raw -= 1 << (8 * n)
            return Node('const', value=raw, type=t & 7), p + 1 + n
        off = self.sw(p + 1) if t < 0x20 else self.w(p + 1)
        return Node('var', space=t >> 5, type=t & 31, off=off), p + 3

    def expr(self, p, minprec=99):
        """Parse an expression at p; stops at a token that is not part of
        it.  Returns (node, p)."""
        left, p = self.unary(p)
        while True:
            t = self.b(p)
            if t in BINOP and PREC[t] < minprec:
                right, p = self.expr(p + 1, PREC[t])
                left = Node('bin', op=BINOP[t], a=left, b=right)
            elif t in ASSIGN and 14 <= minprec:
                right, p = self.expr(p + 1, 15)        # right associative
                left = Node('assign', op=ASSIGN[t], a=left, b=right)
            elif t == 0xc7 and 13 <= minprec:
                tf = self.w(p + 1)
                a, p = self.expr(p + 3, 13)
                if self.b(p) != 0xc8:
                    raise ParseError(f'? without : at {p:#x}')
                tend = self.w(p + 1)
                p += 3
                if p - self.code != tf:
                    raise ParseError(f'? false branch at {tf:#x} not {p - self.code:#x}')
                b, p = self.expr(p, 13)
                if p - self.code != tend:
                    raise ParseError(f'? end at {tend:#x} not {p - self.code:#x}')
                left = Node('cond', c=left, a=a, b=b)
            else:
                return left, p

    def unary(self, p):
        t = self.b(p)
        if t in UNARY:
            a, p = self.unary(p + 1)
            return Node('un', op=UNARY[t], a=a), p
        if t == 0xb7:
            ty = self.b(p + 1)
            a, p = self.unary(p + 2)
            return Node('cast', type=ty, a=a), p
        return self.postfix(*self.primary(p))

    def postfix(self, n, p):
        while True:
            t = self.b(p)
            if t == 0x8c:
                idx, p = self.expr(p + 1)
                if self.b(p) != 0xc3:
                    raise ParseError(f'[ without ] at {p:#x}')
                n = Node('index', a=n, b=idx)
                p += 1
            elif t in (0xb5, 0xb6):
                n = Node('post', op=UNARY[t], a=n)
                p += 1
            else:
                return n, p

    def args(self, p, close):
        out = []
        if self.b(p) == close:
            return out, p + 1
        while True:
            a, p = self.expr(p)
            out.append(a)
            t = self.b(p)
            if t == 0xbd:
                p += 1
            elif t == close:
                return out, p + 1
            else:
                raise ParseError(f'bad argument list at {p:#x}: {t:02x}')

    def primary(self, p):
        t = self.b(p)
        if t < 0x68:
            return self.operand(p)
        if t == 0xc0:
            a, p = self.expr(p + 1)
            if self.b(p) != 0xc2:
                raise ParseError(f'( without ) at {p:#x}')
            return Node('paren', a=a), p + 1
        if t == 0xc1:
            addr = self.w(p + 1)
            a, p = self.args(p + 3, 0xc4)
            return Node('call', addr=addr, args=a), p
        if t == 0xc5:
            i = self.b(p + 1)
            a, p = self.args(p + 2, 0xc6)
            return Node('intr', id=i, args=a), p
        raise ParseError(f'unexpected token {t:02x} at {p:#x}')

    # ------------------------------------------------------------ statements
    def statements(self):
        """Linear list of (code offset, kind, fields)."""
        out = []
        skip = {}                       # switch tables: start -> end
        p = self.code
        while p < self.end:
            o = p - self.code
            if o in skip:
                out.append((o, 'table', dict(end=skip[o])))
                p = self.code + skip[o]
                continue
            t = self.b(p)
            if t == 0xec:
                out.append((o, 'line', dict(file=self.b(p + 1), line=self.w(p + 2))))
                p += 4
            elif t == 0xe0 and self.b(p + 1) == 0xbc:
                out.append((o, 'empty', {}))
                p += 2
            elif t == 0xe0:
                e, p = self.expr(p + 1)
                if self.b(p) != 0xbc:
                    raise ParseError(f'expression not ended by ; at {p:#x}: {self.b(p):02x}')
                p += 1
                out.append((o, 'expr', dict(e=e)))
            elif t == 0xe1:
                out.append((o, 'if', dict(t=self.w(p + 1), f=self.w(p + 3))))
                p += 5
            elif t == 0xe2:
                size = self.b(p + 1)
                tab, dflt = self.w(p + 2), self.w(p + 4)
                q = self.code + tab
                n = self.w(q)
                q += 2
                vals = []
                for i in range(n):
                    if size == 1:
                        vals.append(self.d[q]); q += 1
                    else:
                        vals.append(self.w(q)); q += 2
                tg = [self.w(q + 2 * i) for i in range(n)]
                skip[tab] = q + 2 * n - self.code
                out.append((o, 'switch', dict(size=size, cases=list(zip(vals, tg)),
                                               default=dflt, table=tab)))
                p += 6
            elif t == 0xe3:
                out.append((o, 'goto', dict(t=self.w(p + 1))))
                p += 3
            elif t == 0xe4:
                out.append((o, 'goto', dict(t=o + 2 + struct.unpack('b', self.d[p + 1:p + 2])[0])))
                p += 2
            elif t == 0xe5:
                out.append((o, 'func', dict(params=self.w(p + 1), locals=self.w(p + 3))))
                p += 5
            elif t == 0xe6:
                rt = self.b(p + 1)
                out.append((o, 'return', dict(type=rt)))
                p += 2 if rt < 0x80 else 1
            elif t == 0xe7:
                p += 1
            elif t == 0xe8:
                out.append((o, 'zero', {}))
                p += 1
            elif t == 0xe9:
                out.append((o, 'iftrue', dict(t=self.w(p + 1))))
                p += 3
            elif t == 0xea:
                out.append((o, 'iffalse', dict(t=self.w(p + 1))))
                p += 3
            elif t == 0xeb:
                p += 2
            else:
                # switch tables and padding live between functions
                out.append((o, 'data', dict(b=t)))
                p += 1
        return out


def load_all():
    out = []
    for i, x in enumerate(vol.entries('KXICP')):
        if x:
            out.append((i, Script(x, str(i))))
    return out


def listing(s):
    lines = []
    for o, k, f in s.statements():
        if k == 'line':
            continue
        if k == 'expr':
            lines.append(f'{o:04x}:   {fmt(f["e"])};')
        elif k == 'data':
            lines.append(f'{o:04x}:   db {f["b"]:02x}')
        else:
            lines.append(f'{o:04x}: {k} ' + ' '.join(f'{a}={v:#x}' if isinstance(v, int) else f'{a}={v}' for a, v in f.items()))
    return '\n'.join(lines)


if __name__ == '__main__':
    if len(sys.argv) > 1:
        x = vol.entries('KXICP')[int(sys.argv[1])]
        s = Script(x)
        print(s.names[0], 'entry', hex(s.entry), 'data', s.data_size)
        print(listing(s))
    else:
        bad = 0
        for i, x in enumerate(vol.entries('KXICP')):
            if not x:
                continue
            try:
                s = Script(x)
                st = s.statements()
            except ParseError as e:
                bad += 1
                print(i, Script(x).names[0] if x[:2] == b'IC' else '', 'ERROR', e)
        print('errors:', bad)
