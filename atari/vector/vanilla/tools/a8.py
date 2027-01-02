"""The stock Atari for tests: libatari800 (see atari/lich/vanilla/tools/a8.py), with this game's labels and palette."""
import ctypes as C
import sys
from pathlib import Path
from PIL import Image
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[1] / 'lich/vanilla/tools'))
sys.path.insert(0, str(ROOT / 'tools'))
import importlib.util
spec = importlib.util.spec_from_file_location('lich_a8', ROOT.parents[1] / 'lich/vanilla/tools/a8.py')
lich = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lich)
UP, DOWN, LEFT, RIGHT = 1, 2, 4, 8
PALETTE = [int(c[i:i + 2], 16) for line in (ROOT.parents[1] / 'lich/vanilla/tools/pal_colours.txt').read_text().splitlines()
           if line[:1] != '#' for c in line.split() for _ in (0, 1) for i in (0, 2, 4)]


class Atari(lich.Atari):
    def __init__(self, ntsc=False):
        lich.labels = lambda: {p[2].lower(): int(p[1], 16) for p in map(str.split, (ROOT / 'gen/kosmo.lab').read_text().splitlines()) if len(p) == 3}
        super().__init__(ROOT / 'kosmotronik-vanilla.car', ntsc)

    def shot(self, path=None, scale=1):
        px = bytes(C.cast(self.lib.libatari800_get_screen_ptr(), C.POINTER(C.c_ubyte * (384 * 240))).contents)
        im = Image.frombytes('P', (384, 240), px)
        im.putpalette(PALETTE)
        im = im.convert('RGB').crop((32, 0, 352, 240))
        if scale != 1:
            im = im.resize((320 * scale, 240 * scale), 0)
        if path:
            im.save(path)
        return im

    def fly(self, obstacle=None, demo=1, nohit=1, level=0, energy=0):
        """From power-up into a flight."""
        self.run(60)
        self['level'], self['noenergy'] = level, int(not energy)
        self['jumpto'] = 2 if demo else 1
        self.until(lambda a: a['mode'] == 1, 300)
        self['demo'], self['nohit'] = demo, nohit
        if obstacle is not None:
            self['run_idx'] = obstacle
        self.run(5)
        return self


def sheet(ims, path, wide=4):
    w, h = ims[0].size
    s = Image.new('RGB', (w * wide, h * -(-len(ims) // wide)))
    for i, m in enumerate(ims):
        s.paste(m, (i % wide * w, i // wide * h))
    s.save(path)
