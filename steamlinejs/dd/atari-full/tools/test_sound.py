"""The sound system: original effect driver, POKEY converter and our music.

test_sound.py [--ntsc] [--part effects|music]   (no part: both)
"""
from pathlib import Path
import sys
from atari_emu import Atari, load_labels
ROOT = Path(__file__).resolve().parents[1]
part = sys.argv[sys.argv.index('--part') + 1] if '--part' in sys.argv else 'all'
a = Atari(ROOT / 'double-dragon.xex', pal='--ntsc' not in sys.argv); a.boot(); a.run_frames(60)
a.nmien = 0; a.memb = 0; a.mems = 0x94
lab = load_labels(ROOT / 'gen/runtime.lab'); r = a.mem.ram
bank = bytes(a.vram[5*0x4000:6*0x4000])
OWNER, FLAGS = 0x711, 0x706
CTL = (1, 3, 5, 7)


def play(command):
    a.cpu.a = command; a.call(0x8000)
    a.call(lab['CONVERT_AUDIO'])      # the game always does both


def tick():
    a.call(0x8003); a.call(lab['CONVERT_AUDIO'])


def vbi():
    r[lab['MUSIC_DUE']] = 1
    a.call(lab['MUSIC_CALC']); a.call(lab['MUSIC_PUT'])


def volumes():
    return [a.pokey[i] & 15 for i in CTL]


def is_music(command):
    pointer = int.from_bytes(bank[(command-1)*2+0x800:(command-1)*2+0x802], 'little')
    return bank[pointer-0x8000] == 255


class Sweep:
    """An independent model of a 2A03 sweep unit, fed with the same writes."""
    def __init__(self, ch):
        self.ch, self.t, self.div = ch, 0, 0

    def before(self):
        c = self.ch
        self.owned = r[OWNER + c]
        self.lo, self.hi = r[lab['S_LOTRIG'] + c], r[lab['S_TRIGGER'] + c]
        self.rel, self.reg = r[lab['S_SWREL'] + c], r[0xA01 + 4*c]
        self.low, self.high = r[0xA02 + 4*c], r[0xA03 + 4*c] & 7

    def after(self, command):
        c = self.ch
        if not self.owned:
            self.div, self.t = 0, self.low
            return False
        start = self.t
        if self.lo: self.t = self.t & 0x700 | self.low
        if self.hi: self.t = self.t & 0xFF | self.high << 8
        written = self.t
        for _ in range(2):
            change = self.t >> (self.reg & 7)
            target = self.t - change - (c == 0) if self.reg & 8 else self.t + change
            mute = self.t < 8 or target > 0x7FF
            if self.div == 0 and self.reg & 0x80 and self.reg & 7 and not mute:
                self.t = max(target, 0)
            if self.div == 0 or self.rel:
                self.div, self.rel = self.reg >> 4 & 7, 0
            else:
                self.div -= 1
        got = r[lab['S_LO'] + c] | r[lab['S_HI'] + c] << 8
        assert got == self.t, (hex(command), 'sweep', c, hex(got), hex(self.t))
        return self.t != written


def effects():
    count, swept = 0, []
    for command in range(1, 0x20):
        play(0); vbi()
        assert not any(volumes()), (command, 'not silent before')
        units = [Sweep(0), Sweep(1)]
        for u in units: u.before(); u.after(command)
        play_now = command
        a.cpu.a = play_now; a.call(0x8000)
        heard = slid = False
        for t in range(180):
            if t: a.call(0x8003)
            for u in units: u.before()
            a.call(lab['CONVERT_AUDIO'])
            for u in units: slid |= u.after(command)
            vbi()
            assert not any(r[0x70D:0x711]), (command, 'music track of the driver active')
            heard |= any(volumes())
            for c in range(4):
                assert r[OWNER+c] or not volumes()[c], (command, t, 'stuck channel', c)
        assert heard, (command, 'effect silent')
        if slid: swept.append(hex(command))
        count += 1
        play(255); vbi()
        assert not any(volumes()), (command, 'stop did not silence')
    print(f'{count} effect commands audible; pitch slides in {" ".join(swept)}; stop/tails passed')
    start = a.cpu.processorCycles
    for _ in range(100): a.call(lab['CONVERT_AUDIO'])
    print(f'Idle effect conversion: {(a.cpu.processorCycles-start)//100} CPU cycles')


def music():
    shadow = lab['MUS_POKEY']
    worst, seen = 0, set()
    for command in range(0x20, 0x2C):
        assert is_music(command)
        play(0); vbi(); assert not any(volumes()), (hex(command), 'reset')
        play(command)
        loud = 0
        seen.add(r[lab['MUS_LINE']])
        for t in range(200):
            tick()                    # an idle effect driver must not disturb it
            start = a.cpu.processorCycles; vbi(); worst = max(worst, a.cpu.processorCycles - start)
            assert bytes(a.pokey[:8]) == bytes(r[shadow:shadow+8]), (hex(command), t)
            loud += any(volumes())
        assert loud > 100, (hex(command), 'music silent', loud)
    assert len(seen) == 12, 'two commands play the same section'
    # an effect takes its own channels only, and gives them back
    for command in (1, 4, 0x0D, 0x18):
        play(0); play(0x28)
        for _ in range(40): tick(); vbi()
        play(command); taken = [False]*4
        for t in range(180):
            tick(); before = bytes(a.pokey[:8]); vbi()
            for c in range(4):
                want = before if r[OWNER+c] else r[shadow:shadow+8]
                taken[c] |= bool(r[OWNER+c])
                assert list(a.pokey[2*c:2*c+2]) == list(want[2*c:2*c+2]), (hex(command), t, c)
        assert any(taken) and not any(r[OWNER:OWNER+4]), (hex(command), taken)
    # pause sound, silence and position kept, then the music goes on
    play(0x1F)
    for _ in range(120): tick(); vbi()
    place = (r[lab['MUS_LINE']], r[lab['MUS_ROW']], r[lab['MUS_WAIT']])
    for _ in range(60): tick(); vbi(); assert not any(volumes()), 'sound in the pause'
    assert place == (r[lab['MUS_LINE']], r[lab['MUS_ROW']], r[lab['MUS_WAIT']]), 'moved in the pause'
    play(255); loud = 0
    for _ in range(60): tick(); vbi(); loud += any(volumes())
    assert loud > 20 and place != (r[lab['MUS_LINE']], r[lab['MUS_ROW']], r[lab['MUS_WAIT']]), 'no music after the pause'
    # M: silent, effects stay
    r[lab['MUSIC_OFF']] = 1; vbi(); assert not any(volumes()), 'M'
    play(1); heard = False
    for _ in range(20): tick(); vbi(); heard |= any(volumes())
    assert heard, 'no effects with the music off'
    r[lab['MUSIC_OFF']] = 0
    print(f'12 songs play; effects borrow channels; pause and M passed; at most {worst} cycles per frame')


if part in ('all', 'effects'): effects()
if part in ('all', 'music'): music()
