#!/usr/bin/env python3
"""Run the compiled scripts in the Python VM model (tools/kxvm.py), replaying
host return values from a reference trace (tools/pctrace.py), and report the
first place where the host call sequence differs.
  kxcheck.py gen/trace1.txt [start_script]
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import icp      # noqa: E402
import kxc      # noqa: E402
import kxvm     # noqa: E402

HDS = 0x236F
GOFF = 0x0ED2


RET_TEXT = {0x88}                           # hosts returning a text pointer
TEXTBUF = 0xC000                            # where the Atari puts such text


def load_trace(p):
    out = []
    for line in open(p):
        t, fn, rest = line.split(' ', 2)
        a, r = rest.rsplit(' -> ', 1)
        args = [int(x, 16) for x in a.strip()[1:-1].split()]
        r = r.strip()
        r, g = r.split(' ', 1)
        g = [tuple(int(v, 16) for v in x.split('=')) for x in g.strip()[1:-1].split()]
        out.append((float(t), int(fn, 16), args, None if r == '-' else int(r, 16), g))
    return out


def compile_all():
    scripts = {}
    for i, s in icp.load_all():
        scripts[i] = kxc.compile_script(s)
    return scripts


def arg_ok(vm_arg, pc_arg):
    if pc_arg == HDS:                       # a segment value
        return True
    if (pc_arg >> 16) == HDS:               # far pointer into DS
        off = pc_arg & 0xFFFF
        if GOFF <= off < GOFF + 0x1500:
            return (vm_arg & 0xFFFF) == kxc.G_BASE + off - GOFF
        return True                         # script data / buffers: not mapped
    return (vm_arg & 0xFFFFFFFF) == pc_arg or (vm_arg & 0xFFFF) == (pc_arg & 0xFFFF)


def main():
    trace = load_trace(sys.argv[1])
    start = int(sys.argv[2]) if len(sys.argv) > 2 else 138
    pos = [0]
    sbase = {}
    shadow = bytearray(0x10000)             # PC data segment as far as seen
    log = []

    def host(vm, n, args):
        i = pos[0]
        if i >= len(trace):
            raise kxvm.Halt('end of trace')
        t, fn, pargs, ret, gd = trace[i]
        where = f'script {vm.idx} ip {vm.ip:04x}'
        if fn != n or len(pargs) != len(args) or not all(map(arg_ok, args, pargs)):
            print(f'MISMATCH at call {i} ({where}):')
            print('  vm ', hex(n), [hex(a & 0xFFFFFFFF) for a in args])
            print('  pc ', hex(fn), [hex(a) for a in pargs])
            raise kxvm.Halt('mismatch')
        log.append(f'{i} {where} {n:x}')
        pos[0] += 1
        if n == 0x63:                       # read file (name, seg, buf, pos32, len)
            name = vm.cstr(args[0]).decode('latin-1')
            f = kxvm.GAME / name
            if f.exists():
                pos32 = (args[3] & 0xFFFF) | (args[4] << 16)
                d = f.read_bytes()[pos32:pos32 + (args[5] & 0xFFFF)]
                vm.mem[args[2] & 0xFFFF:(args[2] & 0xFFFF) + len(d)] = d
        # learn where the current script's data is in the PC's DS
        for va, pa in zip(args, pargs):
            if (pa >> 16) == HDS and vm.sb <= (va & 0xFFFF) < vm.sheap:
                sbase[vm.idx] = (pa & 0xFFFF) - ((va & 0xFFFF) - vm.sb)
        sb = sbase.get(vm.idx)
        slen = vm.sheap - vm.sb
        for o, v in gd:                     # what the host wrote
            if GOFF <= o < GOFF + 0x1500:
                vm.mem[kxc.G_BASE + o - GOFF] = v
            elif sb is not None and sb <= o < sb + slen:
                vm.mem[vm.sb + o - sb] = v
        for o, v in gd:
            shadow[o] = v
        r = (ret or 0) & 0xFFFF
        if n in RET_TEXT:                   # pointer to a host text buffer
            e = shadow.index(0, r)
            vm.mem[TEXTBUF:TEXTBUF + e - r + 1] = shadow[r:e + 1]
            return TEXTBUF
        return r

    vm = kxvm.VM(compile_all(), host)
    g0 = Path(sys.argv[1] + '.g0')
    if g0.exists():
        vm.mem[kxc.G_BASE:kxc.G_BASE + len(g0.read_bytes())] = g0.read_bytes()
    vm.trace = lambda e: log.append(str(e))
    vm.start(start)
    try:
        vm.run(50_000_000)
        print('step limit')
    except kxvm.Halt as h:
        print('halt', h)
    print('matched', pos[0], 'of', len(trace), 'host calls;', vm.steps, 'steps')
    for l in log[-8:]:
        print(' ', l)


if __name__ == '__main__':
    main()
