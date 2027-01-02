"""The stock Atari for tests: libatari800 with the cartridge. One machine per process.

Set A8LIB to the shared library, or keep it as ~/.cache/a8/libatari800.so.
"""
import ctypes as C
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
UP, DOWN, LEFT, RIGHT = 1, 2, 4, 8


class Input(C.Structure):
    _fields_ = [(n, C.c_ubyte) for n in ('keychar keycode special shift control start select option joy0 trig0 '
                                         'joy1 trig1 joy2 trig2 joy3 trig3 mousex mousey mouse_buttons mouse_mode').split()]


def labels(path=ROOT / 'gen/ram.lab'):
    out = {}
    for line in Path(path).read_text(errors='ignore').splitlines():
        part = line.split()
        if len(part) == 3:
            out[part[2].lower()] = int(part[1], 16)
    return out


def palette():
    lines = (ROOT / 'data/pal_colours.txt').read_text().splitlines()
    return [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for l in lines if l[:1] != '#' for c in l.split()]


class Atari:
    def __init__(self, ntsc=False, car=ROOT / 'Double-Dragon-standard.car'):
        self.lib = C.CDLL(os.environ.get('A8LIB') or str(Path.home() / '.cache/a8/libatari800.so'))
        for name in ('main_memory', 'screen'):
            getattr(self.lib, f'libatari800_get_{name}_ptr').restype = C.POINTER(C.c_ubyte)
        args = [b'atari800', b'-config', b'/dev/null', b'-ntsc' if ntsc else b'-pal', b'-xl', b'-nobasic', b'-xl-rev',
                b'altirra', b'-nosound', b'-cart', str(car).encode(), b'-cart-type', b'42']
        self.input = Input()
        self.lib.libatari800_clear_input_array(C.byref(self.input))
        if not self.lib.libatari800_init(len(args), (C.c_char_p * len(args))(*args)):
            raise SystemExit('the emulator does not start')
        self.mem, self.lab, self.frame = self.lib.libatari800_get_main_memory_ptr(), labels(), 0
        self.pal = palette()

    def at(self, name):
        return name if isinstance(name, int) else self.lab[name]

    def __getitem__(self, name):
        return self.mem[self.at(name)]

    def __setitem__(self, name, value):
        self.mem[self.at(name)] = value

    def bytes(self, name, n):
        a = self.at(name)
        return bytes(self.mem[a:a + n])

    @property
    def pc(self):
        return C.c_ushort.in_dll(self.lib, 'CPU_regPC').value

    def run(self, frames=1, joy=0, fire=0, joy1=0, fire1=0, start=0, select=0, shift=0, key=0):
        i = self.input
        i.joy0, i.trig0, i.joy1, i.trig1, i.start, i.select, i.shift, i.keycode = joy, fire, joy1, fire1, start, select, shift, key
        for _ in range(frames):
            self.lib.libatari800_next_frame(C.byref(i))
            self.frame += 1
            code = C.c_int.in_dll(self.lib, 'libatari800_error_code').value
            if code not in (0, 4, 6):
                raise RuntimeError(f'frame {self.frame}: crashed (code {code}) at ${self.pc:04x}')

    def until(self, test, limit=2000, **kw):
        for n in range(limit):
            if test(self):
                return n
            self.run(1, **kw)
        raise RuntimeError(f'frame {self.frame}: waited {limit} frames in vain, pc ${self.pc:04x}')

    def pixels(self):
        return bytes(C.cast(self.lib.libatari800_get_screen_ptr(), C.POINTER(C.c_ubyte * (384 * 240))).contents)

    def shot(self, path=None, scale=1):
        from PIL import Image
        im = Image.frombytes('P', (384, 240), self.pixels())
        im.putpalette([v for c in range(256) for v in self.pal[c // 2]])
        im = im.convert('RGB').crop((48, 0, 336, 240))
        if scale != 1:
            im = im.resize((288 * scale, 240 * scale), 0)
        if path:
            im.save(path)
        return im


def sheet(ims, across, path):
    from PIL import Image
    w, h = ims[0].size
    out = Image.new('RGB', (w * across, h * ((len(ims) + across - 1) // across)))
    for i, m in enumerate(ims):
        out.paste(m, (i % across * w, i // across * h))
    out.save(path)


def crash(a):
    """Where it went wrong: registers, stack and the cartridge bank."""
    reg = {r: C.c_ubyte.in_dll(a.lib, f'CPU_reg{r}').value for r in 'AXYSP'}
    s = reg['S']
    return (f'pc ${a.pc:04x} ' + ' '.join(f'{k}={v:02x}' for k, v in reg.items()) + f' hwb {a["hwb"]} window '
            + a.bytes(0xA000, 4).hex() + ' stack ' + a.bytes(0x100 + s + 1, min(32, 255 - s)).hex(' '))
