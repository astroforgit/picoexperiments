#!/usr/bin/env python3
"""Easy, medium and hard on the real program: chosen on the title with the joystick, then the
number of monsters, the rest on a new floor and the wizard are compared with data/game.json.
"""
import json
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from emu import load_labels
from fastemu import FastAtari

HERE = Path(__file__).resolve().parent.parent
L = load_labels(HERE / 'lich.lab')
game = json.loads((HERE / 'data/game.json').read_text())
P, LAST = game['params'], game['params']['last_floor']
for level, change in enumerate(game['difficulties']):
    a = FastAtari(HERE / 'lich.xex')
    a.boot()
    r = a.mem.ram
    v = lambda n, i=0: r[L[n] + i]

    def press(after=12, **how):
        a.run_frames(4, lambda f: how)
        a.set_input()
        a.run_frames(after)

    a.run_frames(100)
    assert v('DIFF') == 1, 'medium comes first'
    for stick in {0: [11, 11], 1: [7, 11], 2: [7, 7]}[level]:       # (it stops at both ends)
        press(stick=stick)
    assert v('DIFF') == level
    press(trig=1, after=300)
    for _ in range(12):
        if v('MODAL_TOP') != 255:
            press(trig=1, after=24)
    assert v('STATE') == 1 and v('PL_DEPTH') == 1
    hero = v('PL')
    for depth in (5, LAST):
        r[L['E_HPMAX'] + hero], r[L['E_HP'] + hero] = 60, 7
        r[L['PL_DEPTH']] = depth - 1
        r[L['TMAP'] + v('E_TY', hero) * 128 + v('E_TX', hero)] = P['tile_exit']
        r[L['ST_X']], r[L['PHASE']] = 255, 2
        for _ in range(100):
            a.run_frames(20)
            if v('PL_DEPTH') == depth and v('PHASE') == 0 and v('FADE_K') == 0:
                break
        assert v('PL_DEPTH') == depth
        want = (game['budget'][depth - 1] * (100 + change.get('crowd', 0)) + 50) // 100 + 1 + game['mimic_offset'][depth - 1]     # (the mimics come on top)
        assert v('MOBS_TO_PLACE') == want, (level, depth, v('MOBS_TO_PLACE'), want)
        want = 7 + (60 // change['rest'] if change.get('rest') else 0)
        assert v('E_HP', hero) == want, (level, depth, v('E_HP', hero), want)
        while v('MODAL_TOP') != 255:
            press(trig=1, after=24)
    boss = next(e for e in r[L['ENT_LIST']:L['ENT_LIST'] + v('ENT_N')] if v('E_ID', e) == P['boss_id'])
    hp = change.get('boss_hp', game['monsters'][P['boss_id'] - 1]['hp'])
    assert v('E_HP', boss) == v('E_HPMAX', boss) == hp, (level, v('E_HP', boss), hp)
    # the hero stands beside the wizard and hits him: he strikes back
    near, heal = (change.get(k, P[k]) for k in ('boss_near_atk', 'boss_heal'))
    for turn in range(60):
        x, y = v('E_TX', boss), v('E_TY', boss)
        free = [(x + dx, y + dy, s) for dx, dy, s in ((1, 0, 11), (-1, 0, 7), (0, 1, 14), (0, -1, 13))
                if not r[L['TILE_FLAGS'] + r[L['TMAP'] + (y + dy) * 128 + x + dx]] & 1 and r[L['OCC'] + (y + dy) * 128 + x + dx] == 255]
        if not free:
            break
        nx, ny, stick = free[0]
        r[L['OCC'] + v('E_TY', hero) * 128 + v('E_TX', hero)] = 255
        r[L['E_TX'] + hero], r[L['E_TY'] + hero] = nx, ny
        r[L['OCC'] + ny * 128 + nx] = hero
        r[L['E_HP'] + hero], r[L['E_CONF'] + hero], r[L['E_PARA'] + hero], r[L['E_ATK'] + hero] = 60, 0, 0, 1
        r[L['E_HP'] + boss] = 20
        press(stick=stick, after=80)
        if v('E_HP', hero) == 60 - near:
            break
    else:
        raise AssertionError(('the wizard never struck for', near, v('E_HP', hero)))
    assert free, 'no room beside the wizard'
    print('ok', ('easy', 'medium', 'hard')[level], 'wizard', hp, 'strikes for', near, 'heals', heal, 'boss left with', v('E_HP', boss), flush=True)
print('PASS difficulties')
