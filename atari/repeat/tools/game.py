"""Shared harness: run repeat.xex in the headless emulator with a joystick."""
from pathlib import Path
from atari_emu import Atari, load_labels
import rules

ROOT = Path(__file__).resolve().parents[1]
LAB = load_labels(ROOT / 'gen' / 'repeat.lab')
STICK = (14, 7, 13, 11)                     # up right down left


class Game(Atari):
    def __init__(self, pal=True):
        super().__init__(ROOT / 'repeat.xex', pal=pal)
        self.boot()
        self.run_frames(20)

    def step(self):
        # nothing happens in the wait loop until the next frame: skip it
        if self.cpu.pc == LAB['WAIT_FRAME_W'] and self.cpu.a == self.mem.ram[0x14] and self.cpu.processorCycles < self.next_frame:
            self.cpu.processorCycles = self.next_frame
            return
        super().step()

    def peek(self, name):
        return self.mem.ram[LAB[name.upper()]]

    def poke(self, name, v):
        self.mem.ram[LAB[name.upper()]] = v

    def press(self, stick=15, fire=0, consol=7, hold=3, rest=3):
        self.set_input(stick=stick, trig=fire, consol=consol)
        self.run_frames(hold)
        self.set_input()
        self.run_frames(rest)

    def to_level(self, n, speed=4):
        """From the title to level n (0..), past the welcome text."""
        self.poke('level', n)
        self.poke('speed', speed)
        self.press(fire=1)
        self.run_frames(10)
        if n == 0:
            self.press(fire=1)
            self.run_frames(10)

    def plan(self, dirs):
        for d in dirs:
            self.press(stick=STICK[d])


def moves(n):
    """level n as the port plays it (with the corrected number of commands)"""
    from assets import FIX_MOVES
    l = dict(rules.LEVELS[n])
    l['moves'] = FIX_MOVES.get(n + 1, l['moves'])
    return l
