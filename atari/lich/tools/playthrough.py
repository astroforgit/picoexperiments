#!/usr/bin/env python3
"""Play the real Atari game from the title to the victory, with the joystick only.

    python3 tools/playthrough.py [seed ...] [--shots DIR]

The hero has endless health and a heavy hand: this asks whether the game can be completed, not
how hard it is (that is tools/balance.cjs).  He breaks boxes, does every mission that he can,
trades with the visitors, opens the chambers, goes back up from floor 11 with the key of the lost
name and beats the wizard.  After every turn the lists in memory are checked.  Seeds run at the
same time; each takes some minutes.
"""
import collections
import json
import subprocess
import sys
import time
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from emu import load_labels
from fastemu import FastAtari as Atari

HERE = Path(__file__).resolve().parent.parent
args = [x for x in sys.argv[1:] if x != '--debug']
SHOTS = None
if '--shots' in args:
    k = args.index('--shots')
    SHOTS = Path(args[k + 1])
    SHOTS.mkdir(parents=True, exist_ok=True)
    del args[k:k + 2]
if len(args) != 1:
    extra = ['--debug'] * ('--debug' in sys.argv) + ['--shots', str(SHOTS)] if SHOTS else ['--debug'] * ('--debug' in sys.argv)
    jobs = [subprocess.Popen([sys.executable, __file__, s, *extra]) for s in args or ['1', '2', '3', '4']]
    raise SystemExit('FAIL' if any([j.wait() for j in jobs]) else None)
SEED = int(args[0])

L = load_labels(HERE / 'lich.lab')
game = json.loads((HERE / 'data/game.json').read_text())
P, MONS, ITEMS = game['params'], game['monsters'], game['items']
LAST = P['last_floor']
NPCS = {c['floor']: c for c in game['npcs']}
STICK = {(-1, 0): 11, (1, 0): 7, (0, -1): 14, (0, 1): 13}
role = {m.get('role'): i for i, m in enumerate(MONS, 1) if m.get('role')}
BOXES = {i for i, m in enumerate(MONS, 1) if m.get('container')} | {5, 6}
FETCH = next(i for i, it in enumerate(ITEMS, 1) if it['found'] == 'fetch')

a = Atari(HERE / 'lich.xex')
a.random = SEED * 37 & 255
a.boot()
r = a.mem.ram
v = lambda n, i=0: r[L[n] + i]
started = time.time()
log = lambda *t: print(f'seed {SEED}:', *t, flush=True)


def press(stick=15, trig=0, hold=4, after=4):
    a.run_frames(hold, lambda f: dict(stick=stick, trig=trig))
    a.set_input()
    a.run_frames(after)


def ready():
    return v('STATE') == 1 and v('PHASE') == 0 and v('SLEEP') == 0 and v('NEXT_BTN') == 255 and v('FADE_K') == 0


def settle(limit=1500):
    for _ in range(limit):
        if v('PL_WIN') or v('MODAL_TOP') != 255 and v('STATE') == 1 and v('FADE_K') == 0:
            return
        if v('STATE') == 0 and won or ready():
            return
        a.run_frames(1)
    raise AssertionError(('the game hangs', {k: v(k) for k in ('STATE', 'PHASE', 'SLEEP', 'NEXT_BTN', 'FADE_K', 'PL_DEPTH')}, hex(a.cpu.pc)))


def tile(x, y):
    return r[0x0800 + y * 128 + x] if 0 <= x < 128 and 0 <= y < 32 else 0


def ents():
    return [e for e in r[L['ENT_LIST']:L['ENT_LIST'] + v('ENT_N')] if e != v('PL')]


def at(e):
    return v('E_TX', e), v('E_TY', e)


def bag():
    return [(s, v('IT_ID', s), v('IT_TYPE', s)) for s in range(8) if v('IT_ON', s)]


def check():
    """Every living entity stands on the map and is found on its tile."""
    assert v('ENT_N') <= 224 and v('INV_N') == len(bag()), ('bag', v('INV_N'), bag())
    for e in [*ents(), v('PL')]:
        if 0 < v('E_HP', e) < 128:
            x, y = at(e)
            assert x < 128 and y < 32 and tile(x, y), ('off the map', e, x, y)
            n = r[L['OCC'] + y * 128 + x]
            for _ in range(12):
                if n == e:
                    break
                assert n != 255, ('lost', e, (x, y), v('E_ID', e))
                n = v('E_NEXT', n)


def answer():
    """The answer of the open window, counted from 1."""
    if v('Q_ASK') == 1:                     # the stairs: 2 = up
        return 2 if going_up else 1
    if v('Q_ST') in (0, 3):
        return 1
    npc = NPCS[v('PL_DEPTH')]
    return npc['riddles'][v('Q_VAR')] if npc.get('riddles') else npc['answer']


def windows():
    for _ in range(40):
        w = v('MODAL_TOP')
        if v('STATE') == 0 or w == 255:
            return
        a.run_frames(24)
        if v('MODAL_TOP') == w and v('WN_CUR', w):
            want = answer()
            for _ in range(want - v('WN_CUR', w)):
                press(stick=13, after=8)
            assert v('WN_CUR', w) == want, ('the cursor', v('WN_CUR', w), want)
        press(trig=1, after=20)
        for _ in range(400):
            if v('STATE') == 0 or ready() or v('MODAL_TOP') != 255:
                break
            a.run_frames(1)
    raise AssertionError('a window does not close')


def use(slot, line=1):
    """Backpack: thing number slot, then line 1 (use, equip) or 2 (discard)."""
    press(trig=1, after=24)
    if v('MODAL_TOP') == 255:               # (a monster was still moving)
        settle()
        return
    for _ in range(slot):
        press(stick=13, after=8)
    press(trig=1, after=20)
    for _ in range(line - 1):
        press(stick=13, after=8)
    press(trig=1, after=20)
    for _ in range(4):
        if v('MODAL_TOP') == 255:
            break
        press(stick=11, after=16)
    settle()


def tidy(depth):
    """Make room: rubbish and food are used, spare weapons thrown away."""
    keep = {'junk': 2, 'food': 0}.get(NPCS[depth]['wants']) if v('Q_ST') in (1, 2) else None
    things = bag()
    if len(things) < 7:
        return False
    for s, i, kind in things:
        if i == FETCH or s == v('PL_WPN') or kind == keep and sum(k == keep for *_, k in things) == 1:
            continue
        if kind == 1 and depth <= 5 and sum(k == 1 for *_, k in things) <= 2:
            continue
        use(s, 2 if kind == 1 else 1)
        return True
    return False


visited, tries, chased = set(), collections.Counter(), collections.Counter()
won, going_up, turns, floor, floor_turns, been_up = False, False, 0, 0, 0, False
missions = {}
a.run_frames(100)
a.run_frames(SEED * 7 % 50)
press(trig=1)
for _ in range(900):
    a.run_frames(1)
    if v('STATE') == 1 and ready() and v('MODAL_TOP') != 255:
        break
hero = v('PL')
while True:
    if won and (v('STATE') == 0 or v('PL_DEPTH') == 1):     # the title, or a press too many: a new game
        break
    if won:
        windows()
        if ready() and v('MODAL_TOP') == 255:   # not killed by the hero's own blow: one more turn
            press(stick=[11, 7, 14, 13][turns % 4])
            turns += 1
        a.run_frames(30)
        continue
    settle()
    if v('PL_WIN'):
        won = True
        continue
    if v('MODAL_TOP') != 255:
        windows()
        continue
    hero, depth = v('PL'), v('PL_DEPTH')
    if depth != floor:
        if floor:
            log(f'floor {floor} left after {floor_turns} turns, mission {missions.get(floor)}, at {time.time() - started:.0f} s')
        been_up = been_up or depth < floor
        floor, floor_turns = depth, 0
        tries.clear()
        chased.clear()
        going_up = False
        if SHOTS:
            a.screenshot(SHOTS / f'{SEED}-floor{depth}.png', scale=2)
    r[L['E_HPMAX'] + hero] = r[L['E_HP'] + hero] = 99
    r[L['E_ATK'] + hero] = 30
    check()
    turns += 1
    floor_turns += 1
    if '--debug' in sys.argv and turns % 25 == 0:
        log('turn', turns, 'floor', depth, 'at', at(hero), 'frame', a.frame, 'mission', v('Q_ST'), f'{time.time() - started:.0f} s')
    assert floor_turns < 1500, ('lost on floor', depth, at(hero), v('Q_ST'))
    if v('E_PARA', hero):
        a.run_frames(8)
        continue
    if tidy(depth):
        continue
    npc = NPCS[depth]
    wants, st = npc['wants'], v('Q_ST')
    if 0 < st < 4:
        missions[depth] = f"{wants} {('', 'new', 'asked', 'paid')[st]}"
    things = bag()
    has = lambda kind: any(k == kind and i != FETCH for _, i, k in things)
    late = floor_turns > 700
    carry = v('Q_CARRY') and depth == 11 and v('MEM_DEPTH') == 10
    goals, beasts = {}, set()               # beasts: they move, so they never bar the way
    for e in ents():
        i, (x, y) = v('E_ID', e), at(e)
        if not 0 < v('E_HP', e) < 128:
            continue
        m, fl = MONS[i - 1], v('E_FL', e)
        visitor = v('VIS_N') and (x, y) == (v('VIS_X'), v('VIS_Y'))
        if i == P['boss_id']:
            beasts.add((x, y))
            goals[x, y] = -1 if abs(x - at(hero)[0]) + abs(y - at(hero)[1]) == 1 else 3
        elif i in (10, 12):
            for k, key in ((0, 'Q_KEY'), (1, 'Q_KEY2')):
                if k < v('V_N') and v(key) and abs(x - v('V_X', k)) <= 2 and abs(y - v('V_Y', k)) <= 2:
                    goals[x, y] = 1
                if k < v('V_N') and v('Q_RACE') == 1 and not k:
                    goals[x, y] = 0
        elif i == role['npc'] and visitor:
            take = game['visitors'][v('VIS_N') - 1]['takes']
            if v('VIS_ST') == 0 or v('VIS_ST') == 1 and tries[e] < 3 and (
                    take == 'food' and has(0) or take == 'weapon' and sum(k == 1 for *_, k in things) > 1):
                goals[x, y] = 1
        elif i == role['npc']:
            if st == 1 or st == 2 and (wants in ('slay', 'smash') and v('Q_CNT') == 0 or wants in ('rhyme', 'heads', 'names')
                                       or wants == 'fetch' and any(j == FETCH for _, j, _ in things) or wants == 'race' and v('Q_RACE') != 1
                                       or wants == 'junk' and has(2) or wants == 'food' and has(0)):
                goals[x, y] = 0
        elif i in (role['thief'], role['fetch']) or fl & 1:
            if chased[e, i] > 40 and i != role['thief']:
                continue                        # it will not be caught
            far = abs(x - at(hero)[0]) + abs(y - at(hero)[1])
            beasts.add((x, y))
            goals[x, y] = -1 if far == 1 else 1 if m.get('role') or wants == 'slay' or far < 4 else 9
        elif i in BOXES and not fl & 0x20 and tries[e] < 6:
            goals[x, y] = 1 if len(things) < 8 and not late else 5      # 5: only when it bars the way
        elif i in (9, 20, 25) and tries[e] < 2:
            goals[x, y] = 1
    here = at(hero)
    solid = {at(e): v('E_ID', e) for e in ents() if 0 < v('E_HP', e) < 128 and not v('E_FL', e) & 9}     # (1 monsters, 8 walked over)
    keyed = {g for g in goals if solid.get(g) in (10, 12)}
    prev, queue, found, exit_at, start_at = {here: None}, collections.deque([here]), None, None, None
    while queue:
        c = queue.popleft()
        for d in STICK:
            n = c[0] + d[0], c[1] + d[1]
            if n in prev:
                continue
            if n in goals and goals[n] < 9:
                prev[n] = c
                if found is None or goals[n] < goals[found]:
                    found = n
                if solid.get(n) in BOXES or n not in beasts:
                    continue
            t = tile(*n)
            if not t or r[L['TILE_FLAGS'] + t] & 1 or n in solid and solid[n] not in (7, 8) and n not in keyed and not (n in goals):
                continue
            prev[n] = c
            if t == P['tile_exit']:
                exit_at = n
                continue
            if t == P['tile_start']:
                start_at = n
            queue.append(n)
    if carry and not been_up:
        going_up = True
        # step off the stairs first, then on again
        if here == start_at or tile(*here) == P['tile_start']:
            found = next(n for n in prev if prev[n] == here)
        else:
            found = start_at
    if found is None or goals.get(found, 0) >= 3 and exit_at:
        found = exit_at or found
    if found is None:
        for y in range(max(0, here[1] - 7), min(32, here[1] + 8)):
            print(''.join('@' if (x, y) == here else 'S' if (x, y) in solid else '+' if (x, y) in prev else '#' if r[L['TILE_FLAGS'] + tile(x, y)] & 1 else '.' if tile(x, y) else ' '
                          for x in range(max(0, here[0] - 30), min(128, here[0] + 30))))
        raise AssertionError(('nowhere to go on floor', depth, here, st, wants, [(v('E_ID', e), at(e), v('E_HP', e)) for e in ents() if v('E_FL', e) & 1], v('PL_WIN')))
    if found in goals:
        e = next((e for e in ents() if at(e) == found and 0 < v('E_HP', e) < 128), None)
        if e is not None and prev[found] == here:
            tries[e] += 1
        if e is not None:
            chased[e, v('E_ID', e)] += 1
    c = found
    while prev[c] != here:
        c = prev[c]
    press(stick=STICK[c[0] - here[0], c[1] - here[1]], after=2)
    a.run_frames(4)
    if v('PL_WIN'):
        won = True
        log(f'the wizard is beaten on floor {depth} after {turns} turns')
        if SHOTS:
            a.run_frames(60)
            a.screenshot(SHOTS / f'{SEED}-won.png', scale=2)
log(f'PASS from the title to the victory: {turns} turns, {time.time() - started:.0f} s, went back up: {been_up}; missions',
    ', '.join(f'{k} {m}' for k, m in sorted(missions.items())))
