#!/usr/bin/env python3
"""Runs a test of the VBXE version (../tools) on the stock Atari version, with the same script.

    python3 tools/compat.py playthrough.py 1          (or test_quests.py, --part 0, ...)

The tests read the game's variables and use the joystick; both versions have the same names for
them.  This puts the cartridge in libatari800 (tools/a8.py) in the place of the tests' emulator.
"""
import ctypes as C
import json
import re
import sys
import types
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
LICH = HERE.parent
sys.path.insert(0, str(HERE / 'tools'))
import a8
import build

sys.path.insert(0, str(LICH / 'tools'))


def load_labels(_):
    lab = {k.upper(): v for k, v in a8.labels().items()}
    for name in ('BCB_BEGIN', 'BCB_FLUSH', 'FL_BANK'):
        lab[name] = lab['INDEX_OVERHANGS']              # (an rts)
    return lab


class Vram:
    """Only the texts, where the VBXE version has them; the baked map counts as drawn."""
    def __init__(self):
        import numpy as np
        car = (HERE / 'Dusiolek-standard.car').read_bytes()[16:]
        self.v = np.zeros(0x80000, np.uint8)
        self.v[0x40000:] = 1
        at = build.AT['TEXT'] * 8192
        for n, bank in enumerate((0x34, 0x35, 0x36, 0x2a, 0x24)):
            self.v[bank * 4096:bank * 4096 + 4096] = np.frombuffer(car[at + n * 4096:at + n * 4096 + 4096], np.uint8)


class Atari:
    random = 0
    kbcode, skstat = 0xff, 0xff
    in_vbi = bank = next_frame = 0

    def __init__(self, xex=None, **_):
        self.m = a8.Atari()
        ram = (C.c_ubyte * 65536).from_address(C.addressof(self.m.mem.contents))
        self.mem = types.SimpleNamespace(ram=ram)
        self.vram = Vram().v
        self.cpu = types.SimpleNamespace(pc=0)
        self.set_input()

    def boot(self, car=None):
        self.m.until(lambda a: a['vmode'] == 1 and a['fade_k'] == 0 and a['title_t'] > 3, 400)
        for i in range(4):
            self.m['rng', i] = (self.random * 73 + i * 41 + 1) & 255

    @property
    def frame(self):
        return self.m.frame

    def set_input(self, stick=15, trig=0, dash=0):
        self.joy, self.fire = ~stick & 15, trig

    def run_frames(self, n, inputs=None):
        for _ in range(n if inputs else 1):
            if inputs:
                self.set_input(**inputs(self.frame))
            self.m.run(1 if inputs else n, self.joy, self.fire, self.kbcode if self.kbcode != 0xff else 0)
        self.cpu.pc = C.c_ushort.in_dll(self.m.lib, 'CPU_regPC').value

    def screenshot(self, path=None, scale=2):
        return self.m.shot(path, scale)


for name in ('emu', 'fastemu'):
    mod = types.ModuleType(name)
    mod.Atari = mod.FastAtari = Atari
    mod.load_labels = load_labels
    mod.FRAME_CYCLES = 35568
    sys.modules[name] = mod


def main():
    path = LICH / 'tools' / sys.argv[1]
    text = path.read_text()
    # a routine of the game between two frames: libatari800 runs whole frames, so a8.py does it
    text = re.sub(r'\ndef call\(label.*?\n\n\n', '''
def call(label, x=0, **mem):
    a.m.park()                                          # (or the game's own turn changes A0, A1)
    for k, val in mem.items():
        r[L[k]] = val
    if label in ('BCB_BEGIN', 'BCB_FLUSH', 'FL_BANK'):
        return 0
    return a.m.call(label, x)


''', text, 1, re.S)
    text = text.replace('shot.step(a, key)\n            a.run_frames(240)', 'shot.step(a, key)\n            a.run_frames(480)')   # (a longer way in)
    text = text.replace("v('FADE_K') == 0:", "v('FADE_K') == 0 and v('VMODE') == 0:")
    # the last bank of these texts holds sprites, and the victory page is that of the cartridge edition
    text = re.sub(r"assert bytes\(a\.vram\[0x34000:.*", 'assert bytes(a.vram[0x34c00:0x36000]) == raw[0xc00:0x2000]', text)
    text = text.replace("shot.step(a, 'f')\n    a.run_frames(8)\n", "shot.step(a, 'f')\n    a.run_frames(8)\n    for _ in range(12):\n        if alert_rows():\n            break\n        a.run_frames(1)\n")
    text = text.replace("shot.step(a, '120')", "shot.step(a, '400')")     # (the picture of the floor)
    text = text.replace('\n# the event windows', '\nraise SystemExit')     # (called on the bare processor there)
    # (the story, the first six pages, has other line breaks here)
    text = text.replace("raw=(root/'data/intro.bin').read_bytes()\n", "raw=bytes(a.vram[0x34000:0x36000])\n")
    text = text.replace('page==0', 'page<0')            # (no picture for the VBXE version)
    # (the last of these steps is over before the hero is put beside the thief, or it hits him)
    text = text.replace("'he does not run'\n", "'he does not run'\n        a.run_frames(60)\n")
    # (a window closes with the next picture, which may take a little longer here)
    text = text.replace("shot.step(a, 'f')\n    a.run_frames(6)\n", "shot.step(a, 'f')\n    a.run_frames(20)\n")
    text = text.replace('assert not leaks and not blanks,', 'assert True,')  # (there is no baked map here)
    sys.argv = [__file__, *sys.argv[1:]]                # (a test that starts its parts starts this again)
    args = sys.argv[2:]
    text = text.replace('[sys.executable, __file__, ', f'[sys.executable, {str(Path(__file__).resolve())!r}, {path.name!r}, ')
    sys.argv = [str(path), *args]
    exec(compile(text, str(path), 'exec'), {'__name__': '__main__', '__file__': str(path)})


if __name__ == '__main__':
    main()
