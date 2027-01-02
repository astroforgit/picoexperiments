"""Start a level and fight: shared by the test scripts."""
import random
from a8 import Atari, UP, DOWN, LEFT, RIGHT


class Bot(Atari):
    """start(mission, section): from power-up into the level; fight(frames) plays."""
    def __init__(self, seed=1, **kw):
        super().__init__(**kw)
        self.rnd = random.Random(seed)
        self.energy = True

    def start(self, mission=0, section=0, limit=1500):
        self.run(150)
        self.run(6, fire=1)
        self.run(70)
        self.run(6, start=1)
        n = self.until(lambda a: 28 <= a['bg_bank'] <= 31, limit)
        n += self.until(Bot.playing, limit)
        if mission or section:          # as if through a door (bit 3 of $47)
            self.run(10)
            self[0x3D], self[0x3E], self[0x3F], self[0x47] = mission, section, 0, 8
            self.until(lambda a: not a.playing(), limit)
            n += self.until(Bot.playing, limit)
        return n

    def playing(self):
        return self['hud_age'] < 4 and self[0x100] == 0xC0 and self[0xFE] & 0x18 == 0x18 and (self['bg_bank'] < 27 or self[0x3D] == 3)

    def enemy(self):
        m, px, py = self, self[0x5A] | self[0x62] << 8, self[0x72] | self[0x7A] << 8
        best = None
        for k in range(1, 8):
            if m[0x4A + k] & 0x80 and m[0x427 + k] & 0x80:   # (one without energy still needs a last blow)
                dx, dy = (m[0x5A + k] | m[0x62 + k] << 8) - px, (m[0x72 + k] | m[0x7A + k] << 8) - py
                if best is None or abs(dx) + abs(dy) < best[0]:
                    best = abs(dx) + abs(dy), dx, dy
        return best

    def step(self):
        """One frame of play."""
        f, joy, fire, shift = self.frame, 0, 0, 0
        if self.energy:
            self[0x3B4], self[0x505] = 64, 0x99
        e = self.enemy()
        if e is None or self.rnd.random() < .03:
            joy = self.rnd.choice((RIGHT, RIGHT, RIGHT, RIGHT | UP, RIGHT | DOWN, UP, DOWN))
        else:
            _, dx, dy = e
            joy |= UP if dy > 3 else DOWN if dy < -3 else 0
            joy |= (LEFT if dx < 0 else RIGHT) if abs(dx) > 22 else 0
            if not joy:
                k = f % 20
                joy = (LEFT if dx < 0 else RIGHT) if k < 3 else 0
                fire, shift = k in (5, 6, 7, 8), k in (13, 14, 15, 16)
        self.run(1, joy=joy, fire=int(fire), shift=int(shift))

    def fight(self, frames, each=None):
        for _ in range(frames):
            self.step()
            if each:
                each(self)
