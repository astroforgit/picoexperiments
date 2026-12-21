#!/usr/bin/env python3
"""Exercise the actual VBI, human decoder and slide branch in the built XEX."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools/reference'))
from atari_emu import Atari, load_labels

labels = load_labels(ROOT / 'gen/runtime.asm.lab')
a = Atari(ROOT / 'pilka.xex')
a.boot()
cpu, m = a.cpu, a.mem.ram


def until(pc, limit=5000):
    for _ in range(limit):
        if cpu.pc == pc:
            return
        cpu.step()
    raise AssertionError(hex(cpu.pc))


until(0x975b, 2_000_000)
m[0x974d] = 100
classic = labels['CONTROLS_CLASSIC']
assert m[classic] == 0


def blank(fire=False, stick=15, **other):
    a.set_input(stick=stick, trig=fire, **other)
    # Mask the game IRQ to isolate VBI sampling from team updates.
    cpu.pc, cpu.sp, cpu.p = 0xffff, 255, 0x24
    a.vblank()
    until(0xffff)


def read(port=1, team=0):
    cpu.x, cpu.y, cpu.pc, cpu.sp = port, team, 0xe18c, 255
    m[0x82a + port] = m[labels['JOY2'] - port]
    until(0xe18f)
    assert (cpu.x, cpu.y) == (port, team)
    return tuple(bool(m[addr + team]) for addr in (0x155, 0x14d, 0x14f))


idle, press, quick, shot = [(0,0,0), (1,0,0), (0,1,0), (0,0,1)]
for addr in (0x120, 0x153, 0x154, 0xe7fa, 0xe7fb, 0xe7fc, 0xe7fd):
    m[addr] = 0
blank()
blank(True, 7, trig1=True, stick1=11)
blank()
assert read(0, 1) == press and m[0x132] == 6
assert read() == press and m[0x131] == 2
blank()
assert read() == read(0, 1) == quick
blank()
assert read() == idle
# Two taps separated by one unseen release must not become a hold.
blank(True)
assert read() == press
blank()
blank(True)
assert read() == quick
blank()
blank()
assert read() == press
blank()
assert read() == quick

for flag in (classic, labels['LEAGUE_SCREEN'], labels['MENU_MODE'], 0x120, 0x974d):
    m[flag] = 25 if flag == 0x974d else 1
    blank(True)
    blank()
    m[flag] = 100 if flag == 0x974d else 0
    assert read() == idle
blank(True)
for _ in range(3):
    blank()
assert read() == idle
for mode in (0, 1):
    m[classic] = mode
    for duration in range(1, 11):
        for i in range(duration):
            blank(True, 14)
            blank(True, 7)
            assert read() == (press if i == 0 else shot if i == 4 else idle)
            assert m[0x131] == 2
        blank()
        assert read() == (quick if duration < 5 else idle)
    for timer in range(1, 5):
        cpu.x, cpu.pc, cpu.sp = 4, 0x6ee7, 255
        m[0x76e + 4] = timer
        until(0x6efe)
        assert m[0x76e + 4] == (255 if timer < 3-mode else 256-timer)
print('PASS: port isolation, short and repeated taps, input resets, live aim, pass/shot and slide thresholds')

# Kick north, then apply aftertouch without Fire. Check the engine's
# horizontal and vertical ball velocities for all eight stick directions.
def trajectory(mode, stick, delay=0, passing=False):
    m[classic] = mode
    m[0x20], m[0x21], m[0x164], m[0x974c] = 0, 1, 0, 100
    m[0x18b] = int(passing)
    m[0x13b] = m[0x13f] = m[0x24ee] = 0
    for addr, value in ((0x24d4, 16384), (0x24dc, 16384), (0x24e9, 0), (0x24cf, 2048)):
        m[addr:addr+2] = value.to_bytes(2, 'big')
    for tick in range(10):
        blank(False, stick if tick >= delay else 14)
        assert read() == idle
        cpu.x = 0
        a.call(0x2ed6)
    return (int.from_bytes(m[0x24d4:0x24d6], 'big') - 16384,
            int.from_bytes(m[0x24e9:0x24eb], 'big'))


for mode in (0, 1):
    assert trajectory(mode, 15) == (0, 352)
    assert trajectory(mode, 14) == (0, 0)
    assert trajectory(mode, 13) == (0, 512)
    for side, sign in ((7, 1), (11, -1)):
        assert trajectory(mode, side) == (736 * sign, 352)
        assert trajectory(mode, side & 14) == (736 * sign, 0)
        assert trajectory(mode, side & 13) == (736 * sign, 512)
        assert trajectory(mode, side, passing=True) == (368 * sign, 0)
        assert trajectory(mode, side, delay=5) == (224 * sign, 0)
print('PASS: early and late curl, height, diagonal aftertouch and pass bend in both modes')

# Check the actual release timer, including the CPU bypass, before contact.
def run_to(start, stop, team=0):
    cpu.x, cpu.y, cpu.pc, cpu.sp = 4, team, start, 255
    until(stop)


for mode in (0, 1):
    m[classic] = mode
    for team in (0, 1):
        for controller in (0, 1, 255):
            m[0xe282 + team] = controller
            for release in range(1, 5):
                m[0x772], m[0x446] = 0, 255
                for tick in range(1, 5):
                    m[0x153 + team] = int(tick < release)
                    run_to(0x6ec5, 0x6efe, team)
                light = release <= 2 - mode
                expected = 4 if controller == 255 else (255 if light else 256-release)
                assert m[0x772] == expected, (mode, team, controller, release)
                if controller != 255:
                    m[0x572], m[0x588] = 4, 0
                    run_to(0x70b9, 0x7131, team)
                    speed = int.from_bytes(m[0x24cf:0x24d1], 'big')
                    assert speed == (769 if light else 1280), speed
        for facing in range(8):
            for direction in (*range(8), 255):
                m[0x55c], m[0x131 + team] = facing, direction
                run_to(0x7082, 0x70b6, team)
                delta = (direction - facing) % 8
                turn = 0 if direction == 255 or delta in (0, 4) else (1 if delta < 4 else -1)
                assert m[0x13f + team] == (facing + turn) % 8
print('PASS: slide strength and contact speed, CPU bypass, all 288 steering combinations')

# Route the first joystick to either side. Use the actual slide and aerial
# eligibility branches and the end-of-team action cancellation routine.
m[classic] = 0
for team in (0, 1):
    m[0x20], m[0xe282+team] = team, 1
    m[0x145+team], m[0x159+team], m[0x15d+team] = 1, 1, 1
    m[0x12f+team], m[0x404] = 255, 1
    for start, stop in ((0x75ce, 0x7604), (0x7614, 0x7628)):
        blank()
        blank(True, 6)
        blank()
        assert read(1, team) == press
        run_to(start, stop, team)
        assert m[0x151+team] == 1
        run_to(0x8619, 0x8626, team)
        assert m[0x151+team] == m[0xe7fc+team] == 0
        blank()
        assert read(1, team) == idle
print('PASS: recovered taps reach slide and aerial actions without an extra pass on release')

# Boundary cases for a one-blank press. A read after one or two blanks
# must recover it in play, including restarts and penalty shootouts.
for mode in (0, 1):
    m[classic] = mode
    for event in (*range(32), 100):
        m[0x974d] = event
        for delay in (1, 2, 3):
            blank(True, 9)
            for _ in range(delay):
                blank()
            buffered = mode == 0 and not 21 <= event <= 30 and delay <= 2
            assert read() == (press if buffered else idle), (mode, event, delay)
            blank()
            assert read() == (quick if buffered else idle)
            blank()
            assert read() == idle
print('PASS: 198 input buffer boundary cases across play, restarts and intervals')
