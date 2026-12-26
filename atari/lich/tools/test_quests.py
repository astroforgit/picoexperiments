#!/usr/bin/env python3
"""Missions: generate floors natively and check that every mission can be
done, then play all of them (first talk, deed, reward, gate, chest).

    python3 tools/test_quests.py [--shots DIR]     (after ./build.sh)

The checks run as independent parts at the same time.
"""
import subprocess
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import shot
import lichdata as LD
from emu import load_labels

ROOT = LD.HERE
L = load_labels(ROOT / 'lich.lab')
game = LD.load_game()
PARTS = 8
if '--part' not in sys.argv:
    jobs = [subprocess.Popen([sys.executable, __file__, *sys.argv[1:], '--part', str(k)]) for k in range(PARTS)]
    if any([j.wait() for j in jobs]):
        raise SystemExit('FAIL')
    print('PASS missions')
    raise SystemExit
PART = int(sys.argv[sys.argv.index('--part') + 1])
SHOTS = Path(sys.argv[sys.argv.index('--shots') + 1]).resolve() if '--shots' in sys.argv else None
FLOOR = PART + 1
KIND = ['', 'smash', 'slay', 'junk', 'food', 'rhyme', 'fetch']
NPC = next(i for i, m in enumerate(game['monsters'], 1) if m.get('role') == 'npc')

VISITORS = {c['floor']: (n, c) for n, c in enumerate(game['visitors'], 1)}
a = shot.run('60,f')
r = a.mem.ram
for _ in range(60):                     # the poem opens when the floor is ready
    if r[L['INTRO_ACTIVE']] and r[L['MODAL_TOP']] != 255:
        break
    a.run_frames(10)
else:
    raise AssertionError('the poem does not open')
while r[L['MODAL_TOP']] != 255:
    shot.step(a, 'f')
    shot.step(a, '24')
assert not r[L['INTRO_ACTIVE']], 'the poem was not read to its end'
v = lambda n, i=0: r[L[n] + i]
hero = v('PL')


def call(label, x=0, **mem):
    """Run a routine of the game between two frames; returns the carry."""
    cpu = a.cpu
    for _ in range(400):                # until the main loop waits for a tick
        if cpu.pc == L['MAIN_LOOP']:
            break
        a.run_frames(1)
        for _ in range(20000):
            if cpu.pc == L['MAIN_LOOP']:
                break
            a.step()
    else:
        raise AssertionError(f"the main loop is busy: pc={cpu.pc:04x} ticks={v('TICKS')} present={v('PRESENT_REQ')} state={v('STATE')} fade={v('FADE_P')} sp={cpu.sp:02x} bank={a.bank:02x} vbi={a.in_vbi} frame={a.frame}")
    regs = cpu.pc, cpu.sp, cpu.a, cpu.x, cpu.y, cpu.p
    for k, val in mem.items():
        r[L[k]] = val
    back = 0x0100                       # an address nothing runs at
    r[0x100 + cpu.sp] = (back - 1) >> 8
    r[0x100 + cpu.sp - 1] = (back - 1) & 255
    cpu.sp -= 2
    cpu.pc, cpu.x = L[label], x
    n = 0
    while cpu.pc != back:
        pc = cpu.pc
        assert not (0x9000 <= pc < 0xa000 and a.bank & 0x80), f'mission code ran from the window at {pc:04x}'
        a.step()
        n += 1
        assert n < 9_000_000, f'{label} hangs'
    c = cpu.p & 1
    cpu.pc, cpu.sp, cpu.a, cpu.x, cpu.y, cpu.p = regs
    a.next_frame = max(a.next_frame, cpu.processorCycles + 500)
    return c


def ents():
    return [e for e in r[L['ENT_LIST']:L['ENT_LIST'] + v('ENT_N')] if e != hero]


def tile(x, y):
    return r[0x0800 + y * 128 + x] if 0 <= x < 128 and 0 <= y < 32 else 0


def reach(gates_open):
    """Tiles the hero can get to; pots, doors and monsters give way."""
    solid = {}
    for e in ents():
        i = v('E_ID', e)
        m = game['monsters'][i - 1]
        if m['prop'] and not (m.get('container') or i in (4, 7, 8, 13, 18, 21) or i in (10, 12) and gates_open):
            solid[v('E_TX', e), v('E_TY', e)] = i
    todo = [(v('E_TX', hero), v('E_TY', hero))]
    seen, touched = set(todo), set()
    while todo:
        x, y = todo.pop()
        for p in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if p in solid:
                touched.add(p)
            elif p not in seen and tile(*p) and not game['flags'][tile(*p)] & 1:
                seen.add(p)
                todo.append(p)
    return seen, touched


def new_floor(depth):
    while v('NMODAL'):
        call('CLOSE_MODAL_TOP')
    call('BCB_BEGIN')
    call('MAKE_NEW_LEVEL', PL_DEPTH=depth, NEXT_BTN=255)
    call('BCB_FLUSH')


def bump(e):
    """The hero bumps into entity e from where they are."""
    return call('INTERACT', A0=v('E_TX', e), A1=v('E_TY', e))


def picture(name):
    a.run_frames(12)
    if SHOTS:
        SHOTS.mkdir(parents=True, exist_ok=True)
        a.screenshot(SHOTS / f'{name}.png', scale=4)


def rows():
    """Texts of the open windows as glyph strings, header window first."""
    out = []
    w = v('MODAL_TOP')
    for w in ([v('WN_HEAD', w)] if v('WN_HEAD', w) != 255 else []) + [w]:
        for k in range(v('WN_N', w)):
            p = v('WN_LO', w * 12 + k) | v('WN_HI', w * 12 + k) << 8
            out.append(bytes(r[p:p + 48]).split(b'\xff')[0])
    return out


def is_visitor(e):
    return v('VIS_N') and (v('E_TX', e), v('E_TY', e)) == (v('VIS_X'), v('VIS_Y'))


def carry(*things):
    """Exactly these (item, identified) in the bag, the first slots first."""
    for s in range(9):
        r[L['IT_ON'] + s] = 0
    for s, (n, known) in enumerate(things):
        for k, val in dict(ON=1, ID=n, TYPE=game['items'][n - 1]['type'], TRAIT=1, STAT=1, IDF=known, EQ=0,
                           HEAL=game['items'][n - 1]['heal'], HPMAX=0, ATK=1).items():
            r[L['IT_' + k] + s] = val
    r[L['INV_N']], r[L['PL_WPN']] = len(things), 255


def visit(who, n, visitor):
    """Trade with visitor n: nothing to give, the wrong things, then the deal."""
    ask, thx = (page(0x35a00 + (n * 2 - 2 + k) * 256) for k in (0, 1))
    bag = lambda: [(v('IT_ID', s), v('IT_IDF', s)) for s in range(8) if v('IT_ON', s)]
    r[L['E_CONF'] + hero] = 0
    pan = [i['name'] for i in game['items']].index('rondel') + 1
    wrong = {1: [(16, 1)], 2: [(1, 0)], 3: [(1, 1)]}[n]     # junk; the only food is the unknown thing; food
    good = {1: [(16, 1), (2, 1)], 2: [(8, 0), (1, 1)], 3: [(pan, 1)]}[n]
    for bagful in ((), good, wrong):                        # (the first talk never trades)
        carry(*bagful)
        if bagful == good:
            r[L['VIS_ST']] = 0
        assert bump(who) == 0 and v('VIS_ST') == 1 and rows() == ask, (n, bagful, 'the request')
        assert bag() == list(bagful)
        shot.step(a, 'f')
        a.run_frames(20)
    if n == 2:                      # the only food is unknown too, in either order
        for order in ([(8, 0), (1, 0)], [(1, 0), (8, 0)]):
            r[L['VIS_ST']] = 1
            carry(*order)
            assert bump(who) == 1 and v('VIS_ST') == 0x80 and bag() == [(8, 1)], (order, bag())
            shot.step(a, 'f')
            a.run_frames(100)
        r[L['VIS_ST']] = 1
    if n == 3:                                              # never the weapon in use
        carry(*good)
        r[L['IT_EQ']], r[L['PL_WPN']] = 1, 0
        assert bump(who) == 0 and v('VIS_ST') == 1
        shot.step(a, 'f')
        a.run_frames(20)
    picture(f'visitor{n}')
    carry(*good)
    assert bump(who) == (n == 2), 'only a name costs a turn'
    assert v('VIS_ST') == 0x80 and rows() == thx, 'the thanks'
    want = {1: [(16, 1), (visitor['gives'], 1)], 2: [(8, 1)], 3: [(visitor['gives'], 1)]}[n]
    assert sorted(bag()) == sorted(want) and v('INV_N') == len(want), (n, bag(), want)
    picture(f'visitor{n}thanks')
    shot.step(a, 'f')
    a.run_frames(100)
    before = bag()
    assert bump(who) == 0 and rows() == thx and bag() == before, 'only one trade'
    shot.step(a, 'f')
    a.run_frames(20)
    assert v('MODAL_TOP') == 255 and v('STATE') == 1
    print(f'floor {FLOOR}: visitor {n} ok')


def page(at):
    mem = bytes(a.vram[at:at + 256])
    return mem[1:].split(b'\xff')[:mem[0]]


def packed(n, part):
    p = L[f'QP_{n}{part.upper()}']
    mem = bytes(r[p:p + 300])
    out, at = [], 1
    for _ in range(mem[0] + (3 if part == 'ask' and game['npcs'][n - 1]['wants'] == 'rhyme' else 0)):
        end = mem.index(255, at)
        out.append(mem[at:end])
        at = end + 1
    return out


missing = 0
if FLOOR <= 7:
    npc = game['npcs'][FLOOR - 1]
    for turn in range(3):
        new_floor(FLOOR)
        if v('Q_ST') != 1:
            missing += 1
            continue
        ids = [v('E_ID', e) for e in ents()]
        guests = [e for e in ents() if v('E_ID', e) == NPC and is_visitor(e)]
        assert ids.count(NPC) == 1 + len(guests) and len(guests) == (FLOOR in VISITORS)
        for e in guests:
            assert v('E_PG', e) == 3 and v('E_FBASE', e) == VISITORS[FLOOR][0] - 1
            assert (v('E_TX', e), v('E_TY', e)) in reach(False)[1], 'the visitor cannot be reached'
        who = next(e for e in ents() if v('E_ID', e) == NPC and not is_visitor(e))
        at = v('E_TX', who), v('E_TY', who)
        shut, touched = reach(False)
        free, _ = reach(True)
        assert at in touched, 'the character cannot be reached'
        gates = [e for e in ents() if v('E_ID', e) in (10, 12)]
        assert gates and all((v('E_TX', e), v('E_TY', e)) in touched or len(gates) > 1 for e in gates)
        assert len(free) > len(shut), 'no chamber behind the gates'
        guards = [game['monsters'][v('E_ID', e) - 1] for e in ents() if (v('E_TX', e), v('E_TY', e)) in set(free) - set(shut)]
        guards = [m for m in guards if not m['prop']]
        assert len(guards) >= game['params']['vault_guards'], 'the treasure is not guarded'
        assert sum(m['depth'] in (FLOOR, FLOOR + 1) for m in guards) >= game['params']['vault_guards'], 'weak guards'
        exits = [(x, y) for x in range(128) for y in range(32) if tile(x, y) == game['params']['tile_exit']]
        assert len(exits) == 1 and exits[0] in shut, 'the stairs need the key'
        boxes = [e for e in ents() if game['monsters'][v('E_ID', e) - 1].get('container')
                 and (v('E_TX', e), v('E_TY', e)) in shut]
        assert npc['wants'] not in ('smash', 'junk') or len(boxes) >= 3, 'too few pots outside the chamber'
        assert boxes or npc['wants'] != 'food' or 6 in [v('E_ID', e) for e in ents()], 'no food'
        if npc['wants'] == 'slay':
            mobs = [e for e in ents() if not game['monsters'][v('E_ID', e) - 1]['prop']
                    and (v('E_TX', e), v('E_TY', e)) in shut]
            assert len(mobs) >= npc['count'], 'too few monsters'
    assert missing < 3, 'no floor with a mission'
    while v('Q_ST') != 1:
        new_floor(FLOOR)
    # ---- play the last floor: walk up to the character
    who = next(e for e in ents() if v('E_ID', e) == NPC and not is_visitor(e))
    assert v('E_FBASE', who) == FLOOR - 1 and v('E_PG', who) == 2
    call('DELHASH', hero)
    r[L['E_TX'] + hero], r[L['E_TY'] + hero] = v('E_TX', who) - 1, v('E_TY', who)
    r[L['CAMTX']], r[L['CAMTY']] = v('E_TX', hero), v('E_TY', hero)
    call('ADDHASH', hero)
    call('UPDATE_FOG')
    for e in ents():                    # nobody interferes
        if v('E_LOGIC', e):
            r[L['E_LOGIC'] + e] = 0
    for s in range(9):
        r[L['IT_ON'] + s] = 0
    r[L['INV_N']], r[L['PL_WPN']] = 0, 255
    a.run_frames(130)
    gate = next(e for e in ents() if v('E_ID', e) in (10, 12))
    assert bump(gate) == 0 and v('E_ID', gate), 'the gate opened without the key'
    a.run_frames(160)
    assert bump(who) == 0
    assert v('Q_ST') == 2 and rows() == packed(FLOOR, 'ask'), 'the request'
    picture(f'ask{FLOOR}')
    if npc['wants'] == 'rhyme':
        assert v('WN_CUR', v('MODAL_TOP')) == 1
        here = v('E_TX', hero), v('E_TY', hero)
        shot.step(a, 'f')               # the first answer is wrong
        dizzy = v('E_CONF', hero)
        for _ in range(40):
            a.run_frames(1)
            dizzy = max(dizzy, v('E_CONF', hero))
            if dizzy:                   # (or the hero staggers into the character again)
                r[L['E_CONF'] + hero] = 0
        assert v('Q_ST') == 2 and v('MODAL_TOP') == 255 and dizzy, 'the wrong answer'
        a.run_frames(160)
        call('DELHASH', hero)
        r[L['E_TX'] + hero], r[L['E_TY'] + hero] = here
        call('ADDHASH', hero)
        bump(who)
        a.run_frames(12)
        for _ in range(npc['answer'] - 1):
            shot.step(a, 'd')
        shot.step(a, 'f')
        a.run_frames(6)
    else:
        shot.step(a, 'f')
        a.run_frames(20)
        assert v('MODAL_TOP') == 255, 'the box stays open'
        if npc['wants'] in ('smash', 'slay'):
            for k in range(npc['count']):
                assert v('Q_CNT') == npc['count'] - k
                bump(who)               # not yet
                assert v('Q_ST') == 2
                shot.step(a, 'f')
                if npc['wants'] == 'smash':
                    e = next(e for e in ents() if game['monsters'][v('E_ID', e) - 1].get('container') and not v('E_FL', e) & 0x20)
                    r[L['INV_N']] = 0
                    for s in range(8):
                        r[L['IT_ON'] + s] = 0
                else:
                    e = next(e for e in ents() if v('E_FL', e) & 1 and 0 < v('E_HP', e) < 128)
                    r[L['E_HP'] + e] = 1
                assert bump(e) == 1, (v('E_ID', e), hex(v('E_FL', e)), v('INV_N'), v('Q_CNT'))
        elif npc['wants'] == 'fetch':
            fetch = next(i for i, m in enumerate(game['monsters'], 1) if m.get('role') == 'fetch')
            thing = next(i for i, x in enumerate(game['items'], 1) if x['found'] == 'fetch')
            beasts = lambda: [e for e in ents() if v('E_ID', e) == fetch and 0 < v('E_HP', e) < 128]
            assert len(beasts()) == 1, 'the monster did not come'

            def lurks():                # out of sight, on the floor, not in the locked chamber
                bx, by = v('E_TX', beasts()[0]), v('E_TY', beasts()[0])
                assert v('FOG', by * 128 + bx) != 0 and v('TMAP', by * 128 + bx) in (1, 2, *range(32, 48)), (bx, by, v('FOG', by * 128 + bx), v('TMAP', by * 128 + bx), v('RCX'), v('RCY'), v('E_TX', v('PL')), v('E_TY', v('PL')))
                assert max(abs(bx - v('RCX')), abs(by - v('RCY'))) > 2, 'locked in'
                return bx, by
            places = {lurks()}
            for _ in range(12):         # and never in the same place
                r[L['E_HP'] + beasts()[0]] = 0
                ex = beasts()
                bump(who)
                assert not ex
                places.add(lurks())
                shot.step(a, 'f')
                a.run_frames(4)
            assert len(places) > 6, places
            bump(who)                   # a second talk brings no second one
            assert v('Q_ST') == 2 and len(beasts()) == 1
            shot.step(a, 'f')
            for full in (True, False):  # no room in the bag: talk again and it comes back
                e = beasts()[0]
                r[L['E_HP'] + e] = 1
                for s in range(8):
                    r[L['IT_ON'] + s], r[L['IT_ID'] + s] = int(full), 1
                    r[L['IT_EQ'] + s] = r[L['IT_TYPE'] + s] = 0
                r[L['INV_N']] = 8 * full
                xp = v('PL_XP')
                assert bump(e) == 1 and not beasts()
                assert v('PL_XP') == xp, 'a monster that comes back must not teach'
                got = [v('IT_ID', s) for s in range(8) if v('IT_ON', s)]
                assert (thing in got) != full, got
                if not full:
                    assert got == [thing] and v('IT_TYPE') == 2
                    a.run_frames(20)
                    picture('paproch')
                a.run_frames(160)
                if full:
                    bump(who)
                    assert v('Q_ST') == 2 and len(beasts()) == 1, 'it did not come back'
                    shot.step(a, 'f')
                    a.run_frames(20)
        else:
            assert v('INV_N') == 0
            ty = 2 if npc['wants'] == 'junk' else 0
            it = next(i for i, x in enumerate(game['items'], 1) if x['type'] == ty)
            r[L['IT_ON']], r[L['IT_ID']], r[L['IT_TYPE']], r[L['INV_N']] = 1, it, ty, 1
            r[L['IT_EQ']], r[L['IT_TRAIT']] = 0, 1
        bump(who)
        if npc['wants'] in ('junk', 'food', 'fetch'):
            assert v('INV_N') == 0
    assert v('Q_ST') == 3 and v('Q_KEY') == 1 and rows() == packed(FLOOR, 'thx'), 'the thanks'
    picture(f'thanks{FLOOR}')
    shot.step(a, 'f')
    a.run_frames(100)
    # ---- the chamber
    gx, gy = v('E_TX', gate), v('E_TY', gate)
    r[L['INV_N']] = 0
    for s in range(8):
        r[L['IT_ON'] + s] = 0
    assert bump(gate) == 1 and all((v('E_TX', e), v('E_TY', e)) != (gx, gy) for e in ents()), 'the key does not fit'
    chests = [e for e in ents() if v('E_ID', e) == 5]
    chest = min(chests, key=lambda e: abs(v('E_TX', e) - gx) + abs(v('E_TY', e) - gy))
    assert bump(chest) == 1 and v('IT_TYPE') == 1 and v('IT_TRAIT') == 3 and v('IT_IDF') == 1, 'a blessed weapon'
    assert v('Q_TRAIT') == 1
    a.run_frames(60)
    assert v('STATE') == 1
    if FLOOR in VISITORS:
        n, visitor = VISITORS[FLOOR]
        visit(next(e for e in ents() if is_visitor(e)), n, visitor)
    print(f'floor {FLOOR}: {npc["wants"]} ok, {missing} of 3 floors had no room for a mission')
else:
    new_floor(8)
    assert v('Q_ST') not in (1, 2, 3) and NPC not in [v('E_ID', e) for e in ents()]
    assert rows() == packed(8, 'ask'), 'the wizard speaks'
    picture('ask8')
    shot.step(a, 'f')
    a.run_frames(60)
    assert v('MODAL_TOP') == 255 and v('TALK_W') == 255 or not v('WN_ON', v('TALK_W'))
    print('floor 8: the wizard spoke')
