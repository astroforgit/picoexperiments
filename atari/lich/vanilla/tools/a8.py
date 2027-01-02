"""The stock Atari for tests: libatari800 (atari800 7.x configured with --target=libatari800).

Set A8LIB to the shared library, or keep it as ~/.cache/a8/libatari800.so.  One machine per process.
"""
import ctypes as C
import os
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]


class Input(C.Structure):
    _fields_ = [(n, C.c_ubyte) for n in ('keychar keycode special shift control start select option joy0 trig0 '
                                         'joy1 trig1 joy2 trig2 joy3 trig3 mousex mousey mouse_buttons mouse_mode').split()]


UP, DOWN, LEFT, RIGHT = 1, 2, 4, 8


def labels(path=HERE / 'gen/dusiolek.lab'):
    out = {}
    for line in Path(path).read_text(errors='ignore').splitlines():
        part = line.split()
        if len(part) == 3:
            out[part[2].lower()] = int(part[1], 16)
    return out


class Atari:
    def __init__(self, car=HERE / 'Dusiolek-standard.car', ntsc=False, extra=()):
        lib = os.environ.get('A8LIB') or str(Path.home() / '.cache/a8/libatari800.so')
        self.lib = C.CDLL(lib)
        for name in ('main_memory', 'screen'):
            getattr(self.lib, f'libatari800_get_{name}_ptr').restype = C.POINTER(C.c_ubyte)
        args = [b'atari800', b'-config', b'/dev/null', b'-ntsc' if ntsc else b'-pal', b'-xl', b'-nobasic', b'-xl-rev', b'altirra', b'-cart',
                str(car).encode(), b'-cart-type', b'42', *extra]
        argv = (C.c_char_p * len(args))(*args)
        self.input = Input()
        self.lib.libatari800_clear_input_array(C.byref(self.input))
        if not self.lib.libatari800_init(len(args), argv):
            raise SystemExit('the emulator does not start')
        self.mem = self.lib.libatari800_get_main_memory_ptr()
        self.lab = labels()
        self.frame = 0

    def at(self, name):
        if isinstance(name, tuple):
            return self.at(name[0]) + name[1]
        return name if isinstance(name, int) else self.lab[name]

    def __getitem__(self, name):
        return self.mem[self.at(name)]

    def __setitem__(self, name, value):
        self.mem[self.at(name)] = value

    def word(self, name):
        a = self.at(name)
        return self.mem[a] | self.mem[a + 1] << 8

    def run(self, frames=1, joy=0, fire=0, key=0):
        self.input.joy0, self.input.trig0, self.input.keycode = joy, fire, key
        for _ in range(frames):
            self.lib.libatari800_next_frame(C.byref(self.input))
            self.frame += 1
            if self.error() not in (0, 4, 6):       # (4: no display list yet)
                raise RuntimeError(f'frame {self.frame}: the program crashed (code {self.error()})')

    def error(self):
        return C.c_int.in_dll(self.lib, 'libatari800_error_code').value

    def tap(self, joy=0, fire=0, hold=4, rest=6):
        self.run(hold, joy, fire)
        self.run(rest)

    def until(self, test, limit=2000, step=1, **kw):
        for n in range(0, limit, step):
            if test(self):
                return n
            self.run(step, **kw)
        raise RuntimeError(f'frame {self.frame}: waited {limit} frames in vain')

    def shot(self, path=None, scale=1):
        from PIL import Image
        import art
        px = bytes(C.cast(self.lib.libatari800_get_screen_ptr(), C.POINTER(C.c_ubyte * (384 * 240))).contents)
        im = Image.frombytes('P', (384, 240), px)
        im.putpalette([v for c in range(256) for v in art.PALETTE[c // 2]])
        im = im.convert('RGB').crop((24, 0, 360, 240))
        if scale != 1:
            im = im.resize((336 * scale, 240 * scale), 0)
        if path:
            im.save(path)
        return im

    def start(self, seed=None, diff=1):
        """From power-up to the first floor with the story closed."""
        self.run(110)
        if seed is not None:
            for i in range(4):
                self.mem[self.at('rng') + i] = (seed * 73 + i * 41 + 1) & 255
        self['diff'] = diff
        self.tap(fire=1, hold=6)
        self.until(lambda a: a['vmode'] == 0 and a['state'] == 1, 900, 5)
        self.close()

    def close(self, limit=30):
        """Close every window: the button for pages, left for menus."""
        for n in range(limit):
            if self['modal_top'] & 128:
                return
            self.tap(**({'joy': LEFT} if n % 4 == 3 or self['wn_cur', self['modal_top']] else {'fire': 1}), rest=14)
        raise RuntimeError('a window does not close')

    def entities(self):
        e = lambda f, i: self.mem[self.lab[f] + i]
        return [(i, e('e_id', i), e('e_tx', i), e('e_ty', i)) for i in
                (e('ent_list', k) for k in range(self['ent_n']))]


    def waits(self):
        """The main loop stands at its top; on NTSC the frame ends inside the interrupt, which has put
        the address on the stack."""
        loop = self.lab['main_loop']
        pc = C.c_ushort.in_dll(self.lib, 'CPU_regPC').value
        return pc == loop or self.mem[0x1fe] | self.mem[0x1ff] << 8 == loop

    def park(self):
        """Let the game finish what it is doing and stop at the top of its main loop."""
        loop, pc = self.lab['main_loop'], C.c_ushort.in_dll(self.lib, 'CPU_regPC')
        keep = bytes(self.mem[loop + i] for i in range(3))
        for i, b in enumerate((0x4c, loop & 255, loop >> 8)):
            self.mem[loop + i] = b
        self.until(lambda m: m.waits(), 1500)        # (a new floor takes some seconds)
        for i, b in enumerate(keep):
            self.mem[loop + i] = b

    def call(self, label, x=0, a=0, y=0, limit=1500):
        """Run a routine of the game, wherever it is, while the main loop waits; returns the carry."""
        import json
        where = json.loads((HERE / 'gen/where.json').read_text())
        loop = self.lab['main_loop']
        pc = C.c_ushort.in_dll(self.lib, 'CPU_regPC')
        bank = self.lab['bank_' + where[label.upper()].lower()] if label.upper() in where else 0x80
        at, to = self.lab['spare1'] + 40, self.lab[label.lower()]
        stub, lo, hi = at + 30, lambda v: v & 255, lambda v: v >> 8        # (jsr far returns for its caller)
        code = bytes([0xa9, a, 0xa2, x, 0xa0, y, 0x20, lo(stub), hi(stub), 0x08, 0x68, 0x8d, lo(at + 60), hi(at + 60),
                      0xa9, 1, 0x8d, lo(at + 61), hi(at + 61), 0x4c, lo(at + 19), hi(at + 19)]).ljust(30, b'\xea')
        code += bytes([0x20, lo(self.lab['far']), hi(self.lab['far']), lo(to), hi(to), bank])
        for i, b in enumerate(code):
            self.mem[at + i] = b
        self.mem[at + 61] = 0
        keep = bytes(self.mem[loop + i] for i in range(3))
        for i, b in enumerate((0x4c, lo(at), hi(at))):  # the main loop comes by here the next time
            self.mem[loop + i] = b
        rests = lambda where: at + 19 <= where < at + 22
        held = lambda: self.mem[0x1fe] | self.mem[0x1ff] << 8       # (NTSC: see waits)
        self.until(lambda m: m.mem[at + 61] == 1 and (rests(pc.value) or rests(held())), limit)
        for i, b in enumerate(keep):
            self.mem[loop + i] = b
        if rests(pc.value):
            pc.value = loop
        else:
            self.mem[0x1fe], self.mem[0x1ff] = loop & 255, loop >> 8
        return self.mem[at + 60] & 1


def sheet(ims, across, path):
    from PIL import Image
    w, h = ims[0].size
    out = Image.new('RGB', (w * across, h * ((len(ims) + across - 1) // across)))
    for i, m in enumerate(ims):
        out.paste(m, (i % across * w, i // across * h))
    out.save(path)


def state(a):
    """Registers and stack, for a crash report."""
    buf = (C.c_ubyte * (210000 + 256))()
    a.lib.libatari800_get_current_state(C.byref(buf))
    tags = (C.c_uint32 * 9).from_buffer(buf)
    st = bytes(buf[256:])
    cpu, pc = tags[1], tags[2]
    A, P, SP, X, Y = st[cpu:cpu + 5]
    return dict(pc=hex(st[pc] | st[pc + 1] << 8), a=A, x=X, y=Y, s=hex(SP), stack=[hex(a[0x100 + i]) for i in range(SP + 1, 256)][:24])
