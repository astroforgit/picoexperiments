#!/usr/bin/env python3
"""Trace the decoder during a running league match without injecting game state."""
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools/reference'))
from atari_emu import Atari, load_labels

labels = load_labels(ROOT / 'gen/runtime.asm.lab')
page = int(sys.argv[1], 16) if len(sys.argv) > 1 else 0xd7
assert page in (0xd6, 0xd7)
a = Atari(ROOT / 'pilka.xex', vbxe_page=page)
a.boot()
m, cpu = a.mem.ram, a.cpu
for _ in range(2_000_000):
    if cpu.pc == 0x975b:
        break
    cpu.step()
else:
    raise AssertionError('Startup failed')
a.next_frame = cpu.processorCycles + a.frame_cycles
a.run_frames(24)
for _ in range(3):
    a.set_input(trig=True)
    a.run_frames(7)
    a.set_input()
    a.run_frames(7)
for _ in range(100):
    if not m[labels['MENU_MODE']]:
        break
    a.run_frames(2)
a.run_frames(35)
# State 21 is the pre-match interval, where Fire buffering is disabled.
for _ in range(150):
    if m[0x974d] == 0:
        break
    a.run_frames(1)
else:
    raise AssertionError("Kickoff never started")
assert not m[labels['MENU_MODE']] and not m[labels['LEAGUE_SCREEN']]
assert not m[labels['CONTROLS_CLASSIC']]
samples = []
step = cpu.step


def trace():
    if cpu.pc == 0x86b5:
        team = cpu.y
        # Include the original raster sample to distinguish recovered taps.
        samples.append((a.frame, team, m[0x82b], m[0x131+team], m[0x153+team],
                        m[0x155+team], m[0x14d+team], m[0x14f+team]))
    return step()


cpu.step = trace
taps = {6: 7, 15: 11, 24: 6, 33: 9}
for frame in range(72):
    hold = 44 <= frame < 62
    a.set_input(stick=7 if hold else taps.get(frame, 15),
                trig=hold or frame in taps, trig1=True, stick1=13)
    a.run_frames(1)

presses = [row for row in samples if row[5]]
assert [row[3] for row in presses] == [2, 6, 1, 5, 2], samples
assert any(row[2] & 16 for row in presses[:4]), 'No between-update tap exercised'
assert all(row[1] == 0 for row in samples)
actions = [('pass' if row[6] else 'shot', row[4]) for row in samples if row[6] or row[7]]
assert actions == [('pass', 0)] * 4 + [('shot', 5)], samples
assert samples[-1][4:] == (0, 0, 0, 0)
print(f'PASS ${page:02X}00: live league match, four directional taps, one held shot, unused port ignored')
