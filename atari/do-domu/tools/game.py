"""Shared harness: play do-domu.car in the fast emulator."""
from pathlib import Path
from fastemu import FastAtari
from atari_emu import load_labels

ROOT = Path(__file__).resolve().parents[1]
LAB = load_labels(ROOT / 'gen' / 'main.lab')
STICK = (14, 7, 13, 11)                     # up right down left


class Game(FastAtari):
    def __init__(self, pal=True, menu=True, boot=True):
        super().__init__(ROOT / 'do-domu.car', pal=pal)
        if not boot:
            return
        self.boot(ROOT / 'do-domu.car')
        self.until(lambda: self.peek('muson') == 255 and self.vregs[0x40] & 1, 400)
        self.run_frames(10)
        if menu:
            self.press(fire=1)
            self.until(lambda: self.peek('menu') == 1 and self.peek('panel') == 1, 300)
            self.run_frames(6)

    def peek(self, name, i=0):
        return self.mem.ram[LAB[name.upper()] + i]

    def poke(self, name, v):
        self.mem.ram[LAB[name.upper()]] = v

    def until(self, test, limit):
        for _ in range(limit):
            if test():
                return
            self.run_frames(1)
        raise AssertionError('waited %d frames in vain, pc=$%04x' % (limit, self.m.pc))

    def press(self, stick=15, fire=0, consol=7, hold=7, rest=7):
        self.set_input(stick=stick, trig=fire, consol=consol)
        self.run_frames(hold)
        self.set_input()
        self.run_frames(rest)

    def to_level(self, n, speed=3):
        """From the menu to level n (0..), past the first text."""
        self.poke('level', n)
        self.poke('speed', speed)
        self.poke('introd', 1)
        self.press(fire=1)
        self.until(lambda: self.peek('menu') == 0 and self.peek('panel') == 0, 100)
        self.run_frames(60)

    def plan(self, dirs):
        for d in dirs:
            self.press(stick=STICK[d])
