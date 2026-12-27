#!/usr/bin/env python3
"""How long does a player live who starts and then only does this?"""
import sys
from play import boot
STICKS = {'nothing': 15, 'up': 14, 'left-right': None}
a, L = boot()
r = a.mem.ram
kind = sys.argv[1]
a.run_frames(20); a.run_frames(6, lambda f: dict(trig=1)); a.run_frames(40)
if 'WAITING' in L:
    print('waits for the player:', r[L['WAITING']] != 0, end='; ')
    a.run_frames(3, lambda f: dict(stick=14))
for f in range(900):
    s = STICKS[kind]
    if s is None:
        s = 11 if f // 12 % 2 else 7
    a.run_frames(1, lambda _: dict(stick=s))
    if r[L['KSTATE']]:
        break
print(f'{kind}: crash after {f / 50:.1f} s, x {r[L["KX"]] - 48}, y shells {[r[L["SHY"] + i] for i in range(3)] if "SHY" in L else "-"}')
