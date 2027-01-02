#!/usr/bin/env python3
"""Missions: generate floors natively and check that every mission can be
done, then play all of them (first talk, deed, reward, gate, chest).

    python3 tools/test_quests.py [--shots DIR]     (after ./build.sh)

    python3 tools/test_quests.py --scan N          N floors of every depth: is all in place and in reach?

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
PARTS = 13                      # floors 1 to 12, then the stairs
if '--part' not in sys.argv:
    jobs = [subprocess.Popen([sys.executable, __file__, *sys.argv[1:], '--part', str(k)]) for k in range(PARTS)]
    if any([j.wait() for j in jobs]):
        raise SystemExit('FAIL')
    print('PASS missions')
    raise SystemExit
PART = int(sys.argv[sys.argv.index('--part') + 1])
SHOTS = Path(sys.argv[sys.argv.index('--shots') + 1]).resolve() if '--shots' in sys.argv else None
FLOOR = min(PART + 1, 12)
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
        assert not (0x9000 <= pc < 0xa000 and a.bank & 0x80 and a.bank != 0xa9), f'mission code ran from the window at {pc:04x}'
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
    ask, thx = (pages(L['VP_VISITORS'] + n * 2 - 2 + k) for k in (0, 1))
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


def pages(n):
    """The rows of verse page n in VRAM."""
    p = int.from_bytes(a.vram[0x2a000 + 2 * n:][:2], 'little')
    mem = bytes(a.vram[(p & 0xfff) + {9: 0x2a000, 10: 0x35000, 11: 0x24000}[p >> 12]:][:256])
    return mem[1:].split(b'\xff')[:(mem[0] & 127) + 3 * (mem[0] >> 7)]


def packed(n, part):
    return pages(2 * n + (part == 'thx'))


missing = 0
LEVEL = game['floor_level'][FLOOR - 1]


LOCKED = L.get('LOCKED_EXIT', 0)                        # (lich.asm, vanilla/src/equ.asm)


def in_vault(x, y, k):
    return abs(x - v('V_X', k)) <= 2 and abs(y - v('V_Y', k)) <= 2


def at(e):
    return v('E_TX', e), v('E_TY', e)


def check_floor(npc):
    """A new floor whose mission can be done; None when it has none."""
    new_floor(FLOOR)
    assert v('FL_LEV') == LEVEL
    if v('Q_ST') != 1:
        return None
    ids = [v('E_ID', e) for e in ents()]
    who = next(e for e in ents() if v('E_ID', e) == NPC and not is_visitor(e))
    shut, touched = reach(False)
    free, _ = reach(True)
    assert at(who) in touched, 'the character cannot be reached'
    exits = [(x, y) for x in range(128) for y in range(32) if tile(x, y) == game['params']['tile_exit']]
    if LOCKED:                                          # the stock version: the stairs are in the first chamber
        assert len(exits) == 1 and in_vault(*exits[0], 0), 'the stairs are not in the chamber'
        assert exits[0] in free - shut, 'the stairs are open or out of reach'
    else:
        assert len(exits) == 1 and exits[0] in shut, 'the stairs need the key'
    want = (LOCKED or npc['wants'] != 'names') + (FLOOR in game['second_vaults'])
    assert v('V_N') == want, (v('V_N'), want)
    for k in range(want):
        gates = [e for e in ents() if v('E_ID', e) in (10, 12) and in_vault(*at(e), k)]
        assert gates, 'a chamber without a gate'
        assert v('E_ID', next(e for e in ents() if at(e) == (v('V_X', k), v('V_Y', k)))) == 5
        assert (v('V_X', k) - 1, v('V_Y', k)) in free - shut, 'the chamber is open or out of reach'
    shutter = lambda e: any(in_vault(*at(e), k) for k in range(want))
    for e in ents():
        i = v('E_ID', e)
        assert i not in (10, 12) or shutter(e), 'a gate without a chamber'
        assert game['monsters'][i - 1]['prop'] or at(e) in shut or shutter(e), ('a monster out of reach', i, at(e))
    return who


def beside(e):
    """The hero stands next to entity e; everybody else sleeps."""
    call('DELHASH', hero)
    x, y = at(e)
    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        if tile(x + dx, y + dy) in (1, 2, *range(32, 48)) and (x + dx, y + dy) not in [at(o) for o in ents()]:
            break
    put_hero(x + dx, y + dy)
    for o in ents():
        if v('E_LOGIC', o):
            r[L['E_LOGIC'] + o] = 0


def put_hero(x, y):
    call('DELHASH', hero)
    r[L['E_TX'] + hero], r[L['E_TY'] + hero] = x, y
    r[L['CAMTX']], r[L['CAMTY']] = x, y
    for n in ('E_OXL', 'E_OXH', 'E_OYL', 'E_OYH', 'E_CONF', 'E_PARA'):
        r[L[n] + hero] = 0
    call('ADDHASH', hero)
    call('BCB_BEGIN')
    call('UPDATE_FOG')
    call('BCB_FLUSH')
    a.run_frames(4)


def close():
    a.run_frames(20)                    # (nobody reads faster)
    shot.step(a, 'f')
    a.run_frames(30)
    assert v('MODAL_TOP') == 255, ('the box stays open', [(k, v(k)) for k in ('MODAL_TOP', 'NMODAL', 'IN_ARMED', 'STATE', 'Q_ST', 'Q_ASK')], rows())


def errands():
    """One turn in which the hero hits a wall or stands: the errands run."""
    call('OVL', L['OV_TURN'])


def answer(n):
    a.run_frames(12)
    for _ in range(n - 1):
        shot.step(a, 'd')
    if '--debug' in sys.argv:
        print('answer', n, 'cursor', v('WN_CUR', v('MODAL_TOP')), v('WN_SEL', v('MODAL_TOP')), v('Q_ASK'), v('NMODAL'))
    shot.step(a, 'f')
    a.run_frames(6)


def dried_up(npc):
    """Nothing left to open or to kill, and too little done: the character gives the key all the same."""
    who = None
    while who is None:
        who = check_floor(npc)
    slay = npc['wants'] == 'slay'
    near = lambda e: any(in_vault(*at(e), k) for k in range(v('V_N')))
    if slay:
        left = [e for e in ents() if v('E_FL', e) & 1 and 0 < v('E_HP', e) < 128 and not near(e)]
    else:
        left = [e for e in ents() if (game['monsters'][v('E_ID', e) - 1].get('container') or v('E_ID', e) == 6)
                and not v('E_FL', e) & 0x20 and not near(e)]
    for s in range(9):
        r[L['IT_ON'] + s] = 0
    r[L['INV_N']], r[L['PL_WPN']] = 0, 255
    assert bump(who) == 0 and v('Q_ST') == 2
    close()
    for e in left:
        assert bump(who) == 0 and v('Q_ST') == 2 and v('Q_KEY') == 0, 'the character gives in too early'
        close()
        call('DELHASH', e)
        call('ENT_DEL', e)
    assert bump(who) == 0 and v('Q_ST') == 3 and v('Q_KEY') == 1, 'nothing left, and no key'
    close()
    print(f"floor {FLOOR}: {npc['wants']}: the key after nothing was left of {len(left)}")


def finish(gate_of, trait=3):
    """The key fits the chamber, whose first find is blessed."""
    for s in range(9):
        r[L['IT_ON'] + s] = 0
    r[L['INV_N']], r[L['PL_WPN']] = 0, 255
    gates = [e for e in ents() if v('E_ID', e) in (10, 12) and in_vault(*at(e), gate_of)]
    # (a door of its own rather than one that both chambers share: that one counts for the first)
    gate = min(gates, key=lambda e: v('V_N') > 1 and in_vault(*at(e), 1 - gate_of))
    assert bump(gate) == 1 and v('E_ID', gate) == 0, 'the key does not fit'
    chest = next(e for e in ents() if at(e) == (v('V_X', gate_of), v('V_Y', gate_of)))
    assert bump(chest) == 1 and v('IT_TYPE') == 1 and v('IT_TRAIT') == trait
    a.run_frames(100)


def ride(tile_no):
    """Step onto the stairs with a real turn."""
    x, y = next((x, y) for x in range(128) for y in range(32) if tile(x, y) == tile_no)
    for key, dx, dy in (('r', -1, 0), ('l', 1, 0), ('d', 0, -1), ('u', 0, 1)):
        if tile(x + dx, y + dy) in (1, 2, *range(32, 48)) and all(at(e) != (x + dx, y + dy) for e in ents()):
            put_hero(x + dx, y + dy)
            for o in ents():
                if v('E_LOGIC', o):
                    r[L['E_LOGIC'] + o] = 0
            depth = v('PL_DEPTH')
            here = at(hero)
            r[L['ST_X']] = 255
            shot.step(a, key)
            if '--debug' in sys.argv:
                print('ride', tile_no, (x, y), 'from', here, key, 'at', at(hero), [(n, v(n)) for n in ('PHASE', 'SLEEP', 'NEXT_BTN', 'ST_X', 'ST_Y', 'MODAL_TOP', 'IN_ARMED', 'PL_DEPTH')])
            for _ in range(80):
                a.run_frames(5)
                if v('PL_DEPTH') != depth or v('MODAL_TOP') != 255:
                    break
            call('FL_BANK')                             # (waits until the floor is made)
            a.run_frames(60)
            return
    raise AssertionError('no way onto the stairs')


def state():
    """Everything about a floor that must survive an absence."""
    fields = ('E_ID', 'E_TX', 'E_TY', 'E_HP', 'E_HPMAX', 'E_ATK', 'E_FBASE', 'E_PG', 'E_LOGIC')
    es = sorted(tuple(v(f, e) for f in fields) + (v('E_FL', e) & 0x7f,) for e in ents())
    seen = bytes(1 if f == 2 else 0 for f in r[L['FOG']:L['FOG'] + 4096])
    return bytes(r[0x0800:0x1800]), es, seen, [v(n) for n in ('Q_ST', 'Q_KEY', 'Q_KEY2', 'Q_CNT', 'V_N', 'VIS_N', 'VIS_ST')]


def consistent():
    """Every living entity is found on its tile."""
    for e in [*ents(), hero]:
        if 0 < v('E_HP', e) < 128:
            x, y = at(e)
            assert x < 128 and y < 32, (e, x, y, v('E_ID', e), v('E_HP', e), v('ENT_N'), hero, v('PL'))
            n = r[L['OCC'] + y * 128 + x]
            for _ in range(10):
                if n == e:
                    break
                assert n != 255, ('lost', e, at(e))
                n = v('E_NEXT', n)


def stairs():
    """Down, back up, and down again: both floors are as they were."""
    while v('NMODAL'):
        call('CLOSE_MODAL_TOP')
    a.run_frames(30)
    new_floor(4)
    r[L['E_HPMAX'] + hero] = r[L['E_HP'] + hero] = 90
    for e in ents()[:6]:
        put_hero(*at(e))
    ride(game['params']['tile_start'])
    assert v('PL_DEPTH') == 4 and v('MODAL_TOP') == 255, 'no floor above is remembered'
    e = next(e for e in ents() if game['monsters'][v('E_ID', e) - 1].get('container'))
    bump(e)
    put_hero(v('E_TX', e), v('E_TY', e))
    ride(game['params']['tile_exit'])
    assert v('PL_DEPTH') == 5 and v('MEM_DEPTH') == 4, (v('PL_DEPTH'), v('MEM_DEPTH'), at(hero), v('PHASE'), v('MODAL_TOP'), v('ST_X'), v('STATE'), v('E_HP', hero))
    upper = None
    for trip in range(2):
        consistent()
        for e in ents()[3:9]:
            put_hero(*at(e))
        ride(game['params']['tile_start'])
        assert v('MODAL_TOP') != 255 and rows() == pages(L['VP_STAIRS']), 'the stairs ask'
        if trip == 0:
            picture('stairs')
            answer(1)
            a.run_frames(40)
            assert v('PL_DEPTH') == 5 and v('MODAL_TOP') == 255, 'staying'
            ride(game['params']['tile_start'])
        lower = state()
        answer(2)
        a.run_frames(40)
        t0 = a.frame
        call('FL_BANK')
        print('back upstairs after', a.frame - t0 + 40, 'frames')
        a.run_frames(20)
        assert v('PL_DEPTH') == 4 and v('MEM_DEPTH') == 5 and v('STATE') == 1, (v('PL_DEPTH'), v('MEM_DEPTH'))
        assert v('E_HPMAX', hero) == 90
        assert tile(*at(hero)) == game['params']['tile_exit'], 'the hero stands on the stairs'
        consistent()
        now = state()
        assert upper is None or now == upper, 'the upper floor has changed'
        upper = now
        if trip == 0:
            picture('upstairs')
        # what is drawn is what is remembered: baked tiles are black exactly where nothing was seen
        leaks, blanks = [], []
        for y in range(1, 30):
            for x in range(1, 127):
                drawn = any(a.vram[0x40000 + (y * 8 + k) * 1024 + x * 8:][:8].any() for k in range(8))
                known = v('FOG', y * 128 + x) != 2 and tile(x, y) != 0
                if drawn and not known:
                    leaks.append((x, y, tile(x, y), v('FOG', y * 128 + x)))
                if known and not drawn and 48 <= tile(x, y) < 64:
                    blanks.append((x, y, tile(x, y), v('FOG', y * 128 + x)))
        assert not leaks and not blanks, (at(hero), leaks[:12], blanks)
        a.run_frames(60)
        assert v('PL_DEPTH') == 4, 'resting on the stairs must not lead down'
        ride(game['params']['tile_exit'])
        a.run_frames(80)
        assert v('PL_DEPTH') == 5
        now = state()
        assert now[0] == lower[0] and now[1] == lower[1] and now[3] == lower[3], 'the lower floor has changed'
    print('the stairs lead back to the floor as it was')


if '--scan' in sys.argv:                                # many floors: is everything in place and in reach?
    n, npc = int(sys.argv[sys.argv.index('--scan') + 1]), next((c for c in game['npcs'] if c['floor'] == FLOOR), None)
    a.run_frames(PART)
    none = 0
    for _ in range(n if PART < 11 else 0):
        who = check_floor(npc)
        if who is None:
            none += 1
            shut, _ = reach(False)                      # no mission: the way down is open
            assert any(tile(x, y) == game['params']['tile_exit'] for x, y in shut), 'no mission and no stairs'
            continue
        shut, _ = reach(False)                          # nobody is seen or shoots through a closed gate
        for g in [at(e) for e in ents() if v('E_ID', e) in (10, 12)]:
            here = next((c for c in ((g[0] - 1, g[1]), (g[0] + 1, g[1]), (g[0], g[1] - 1), (g[0], g[1] + 1)) if c in shut), None)
            if here:
                put_hero(*here)
                for e in ents():
                    if not game['monsters'][v('E_ID', e) - 1]['prop'] and any(in_vault(*at(e), k) for k in range(v('V_N'))):
                        assert v('FOG', at(e)[1] * 128 + at(e)[0]) == 2, ('a guard is seen through the gate', at(e), here)
        if npc['wants'] == 'fetch':
            beside(who)
            assert bump(who) == 0 and v('Q_ST') == 2
            close()
            beast = [e for e in ents() if v('E_ID', e) == L['ID_FETCH']]
            assert len(beast) == 1 and at(beast[0]) in reach(False)[0], 'the quest monster is out of reach'
    print(f'PASS floor {FLOOR}: {n} floors, {none} without a mission')
    raise SystemExit
missing = 0
if PART == 12:
    stairs()
elif FLOOR <= 7:
    if game['npcs'][FLOOR - 1]['wants'] in ('slay', 'junk', 'food'):
        dried_up(game['npcs'][FLOOR - 1])
    npc = game['npcs'][FLOOR - 1]
    for _ in range(3):
        new_floor(FLOOR)
        if v('Q_ST') != 1:
            missing += 1
            continue
        ids = [v('E_ID', e) for e in ents()]
        guests = [e for e in ents() if v('E_ID', e) == NPC and is_visitor(e)]
        assert ids.count(NPC) == 1 + len(guests) and len(guests) == (FLOOR in VISITORS)
        for e in guests:
            assert (v('E_PG', e), v('E_FBASE', e)) == ((3, 0), (3, 1), (3, 2), (0, 176), (0, 177))[VISITORS[FLOOR][0] - 1]
            assert (v('E_TX', e), v('E_TY', e)) in reach(False)[1], 'the visitor cannot be reached'
        who = next(e for e in ents() if v('E_ID', e) == NPC and not is_visitor(e))
        shut, touched = reach(False)
        free, _ = reach(True)
        assert at(who) in touched, 'the character cannot be reached'
        gates = [e for e in ents() if v('E_ID', e) in (10, 12)]
        assert gates and all((v('E_TX', e), v('E_TY', e)) in touched or len(gates) > 1 for e in gates)
        assert len(free) > len(shut), 'no chamber behind the gates'
        guards = [game['monsters'][v('E_ID', e) - 1] for e in ents() if (v('E_TX', e), v('E_TY', e)) in set(free) - set(shut)]
        guards = [m for m in guards if not m['prop']]
        assert len(guards) >= game['params']['vault_guards'], 'the treasure is not guarded'
        assert sum(m['depth'] in (LEVEL, LEVEL + 1) for m in guards) >= game['params']['vault_guards'], 'weak guards'
        exits = [(x, y) for x in range(128) for y in range(32) if tile(x, y) == game['params']['tile_exit']]
        assert len(exits) == 1 and (exits[0] in shut) != bool(LOCKED), 'the stairs need the key'
        boxes = [e for e in ents() if game['monsters'][v('E_ID', e) - 1].get('container')
                 and (v('E_TX', e), v('E_TY', e)) in shut]
        assert npc['wants'] not in ('smash', 'junk') or len(boxes) >= 3, 'too few pots outside the chamber'
        assert boxes or npc['wants'] != 'food' or 6 in [v('E_ID', e) for e in ents()], 'no food'
        if npc['wants'] == 'slay':
            mobs = [e for e in ents() if not game['monsters'][v('E_ID', e) - 1]['prop']
                    and (v('E_TX', e), v('E_TY', e)) in shut]
            assert len(mobs) >= npc['count'], 'too few monsters'
    assert missing < 3, 'no floor with a mission'
    own = lambda k: any(v('E_ID', e) in (10, 12) and in_vault(*at(e), k) and not in_vault(*at(e), 1 - k) for e in ents())
    # (two chambers may share a door, which opens with either key: here each has one of its own)
    while v('Q_ST') != 1 or FLOOR in game['second_vaults'] and not (v('V_N') == 2 and own(0) and own(1)):
        new_floor(FLOOR)
    # ---- play the last floor: walk up to the character
    who = next(e for e in ents() if v('E_ID', e) == NPC and not is_visitor(e))
    assert v('E_FBASE', who) == FLOOR - 1 and v('E_PG', who) == 2
    call('DELHASH', hero)
    r[L['E_TX'] + hero], r[L['E_TY'] + hero] = v('E_TX', who) - 1, v('E_TY', who)
    r[L['CAMTX']], r[L['CAMTY']] = v('E_TX', hero), v('E_TY', hero)
    call('ADDHASH', hero)
    call('BCB_BEGIN')
    call('UPDATE_FOG')
    call('BCB_FLUSH')
    for e in ents():                    # nobody interferes
        if v('E_LOGIC', e):
            r[L['E_LOGIC'] + e] = 0
    for s in range(9):
        r[L['IT_ON'] + s] = 0
    r[L['INV_N']], r[L['PL_WPN']] = 0, 255
    a.run_frames(130)
    gate = next(e for e in ents() if v('E_ID', e) in (10, 12) and in_vault(*at(e), 0) and not (v('V_N') > 1 and in_vault(*at(e), 1)))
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
        assert v('MODAL_TOP') == 255, ('the box stays open', [(k, v(k)) for k in ('MODAL_TOP', 'NMODAL', 'IN_ARMED', 'STATE', 'Q_ST', 'Q_ASK')], rows())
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
                assert v('FOG', by * 128 + bx) != 0 and v('TMAP', by * 128 + bx) in (1, 2, *range(32, 48)), (bx, by, v('FOG', by * 128 + bx), v('TMAP', by * 128 + bx))
                assert not in_vault(bx, by, 0), 'locked in'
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
        guest = next(e for e in ents() if is_visitor(e))
        if n <= 3:
            visit(guest, n, visitor)
        elif visitor['takes'] == 'weapon':
            beside(guest)
            carry((8, 1), (1, 1))
            r[L['IT_EQ']], r[L['PL_WPN']] = 1, 0
            ask, thx = (pages(L['VP_VISITORS'] + n * 2 - 2 + k) for k in (0, 1))
            for _ in range(2):                          # the first talk, then a weapon in use
                assert bump(guest) == 0 and rows() == ask and v('Q_KEY2') == 0
                picture('visitor4')
                close()
            second = next(e for e in ents() if v('E_ID', e) in (10, 12) and in_vault(*at(e), 1) and not in_vault(*at(e), 0))
            assert bump(second) == 0, 'the first key opens the second chamber'
            carry((8, 1), (9, 1))
            r[L['IT_EQ']], r[L['PL_WPN']] = 1, 0
            assert bump(guest) == 0 and rows() == thx and v('Q_KEY2') == 1 and v('INV_N') == 1 and v('IT_ID') == 8
            close()
            finish(1)
            print('floor 5: visitor 4 ok, both chambers')
        else:
            beside(guest)
            errands()
            here = at(hero)
            assert bump(guest) == 0 and v('VIS_ST') == 1 and rows() == pages(L['VP_VISITORS'] + 8)
            picture('visitor5')
            close()
            put_hero(*at(guest))
            errands()                                      # she comes along
            assert at(guest) == here == (v('VIS_X'), v('VIS_Y')) and v('E_HP', guest) == 5, (at(guest), here)
            old = at(hero)
            put_hero(*here)
            errands()
            assert at(guest) == old
            consistent()
            foe = next(e for e in ents() if v('E_FL', e) & 1 and 0 < v('E_HP', e) < 128)
            call('DELHASH', foe)
            r[L['E_TX'] + foe], r[L['E_TY'] + foe], r[L['E_LOGIC'] + foe] = old[0], old[1] - 1, 3
            call('ADDHASH', foe)
            errands()
            assert v('E_HP', guest) == 4, 'a hunter beside her hurts her'
            r[L['E_LOGIC'] + foe] = 0
            errands()
            assert v('E_HP', guest) == 4
            r[L['E_HPMAX'] + hero] = r[L['E_HP'] + hero] = 60
            r[L['E_HP'] + foe] = 0
            if LOCKED:                                  # the guards are beaten, the chest is out of the way
                for e in [e for e in ents() if in_vault(*at(e), 0) and v('E_ID', e) not in (10, 12)]:
                    call('DELHASH', e)
                    call('ENT_DEL', e)
            # to the stairs: a real step, with her close behind
            x, y = next((x, y) for x in range(128) for y in range(32) if tile(x, y) == 16)
            key, dx, dy = next(k for k in (('r', -1, 0), ('l', 1, 0), ('d', 0, -1), ('u', 0, 1))
                               if tile(x + k[1], y + k[2]) in (1, 2, *range(32, 48)) and all(at(e) != (x + k[1], y + k[2]) for e in ents()))
            for e in ents():
                if v('E_LOGIC', e):
                    r[L['E_LOGIC'] + e] = 0
            put_hero(*next((x + dx + m * dy, y + dy + m * dx) for m in (1, -1) if tile(x + dx + m * dy, y + dy + m * dx) in (1, 2, *range(32, 48))
                           and (x + dx + m * dy, y + dy + m * dx) not in [at(e) for e in ents()]))
            errands()
            put_hero(x + dx, y + dy)
            errands()
            shot.step(a, key)
            a.run_frames(240)
            assert v('PL_DEPTH') == 8 and v('E_HPMAX', hero) == 62 and rows() == pages(L['VP_VISITORS'] + 9), (v('PL_DEPTH'), v('E_HPMAX', hero))
            picture('visitor5thanks')
            close()
            # and what happens when she dies
            new_floor(7)
            while not v('VIS_N'):
                new_floor(7)
            guest = next(e for e in ents() if is_visitor(e))
            beside(guest)
            errands()
            bump(guest)
            close()
            foe = next(e for e in ents() if v('E_FL', e) & 1 and 0 < v('E_HP', e) < 128)
            call('DELHASH', foe)
            r[L['E_TX'] + foe], r[L['E_TY'] + foe], r[L['E_LOGIC'] + foe] = v('E_TX', guest), v('E_TY', guest) - 1, 3
            call('ADDHASH', foe)
            for _ in range(5):
                errands()
            assert v('VIS_ST') == 0x80 and guest not in ents()
            print('floor 7: visitor 5 ok, led to the stairs and lost')
    print(f'floor {FLOOR}: {npc["wants"]} ok, {missing} of 3 floors had no room for a mission')
elif FLOOR < game['params']['last_floor']:
    npc = game['npcs'][FLOOR]
    n = FLOOR + 1
    whos = [check_floor(npc) for _ in range(4)]
    assert any(whos), 'no floor with a mission'
    while whos[-1] is None:
        whos.append(check_floor(npc))
    who = whos[-1]
    assert (v('E_PG', who), v('E_FBASE', who)) == {8: (2, 7), 9: (0, 171), 10: (3, 4), 11: (3, 3)}[FLOOR]
    beside(who)
    carry()
    gates = [e for e in ents() if v('E_ID', e) in (10, 12)]
    gate = next((e for e in gates if in_vault(*at(e), 0)), None)
    if npc['wants'] == 'race':
        assert bump(gate) == 0 and v('Q_RACE') == 0
        a.run_frames(160)
        assert bump(who) == 0 and v('Q_ST') == 2 and rows() == packed(n, 'ask')
        picture('ask8')
        close()
        far = max(abs(v('E_TX', e) - v('E_TX', hero)) + abs(v('E_TY', e) - v('E_TY', hero)) for e in gates)
        assert v('Q_CNT') == min(250, npc['count'] + 4 * min(far, 45)) and v('Q_RACE') == 1, (v('Q_CNT'), far)
        full = v('Q_CNT')
        for _ in range(full):                           # too slow
            errands()
        assert v('Q_RACE') == 0
        a.run_frames(160)
        assert bump(who) == 0 and v('Q_RACE') == 1 and v('Q_ST') == 2
        assert v('Q_CNT') == min(250, full + 25), 'more time after a failure'
        close()
        bump(who)                                       # without the gate: it starts again
        assert v('Q_ST') == 2 and v('Q_RACE') == 1
        close()
        errands()
        left = v('Q_CNT')
        assert bump(gate) == 0 and v('Q_RACE') == 2 and v('Q_CNT') == left
        a.run_frames(8)
        picture('race')
        a.run_frames(160)
        assert bump(who) == 0
    elif npc['wants'] in ('heads', 'names'):
        base = L['VP_' + npc['wants'].upper()]
        if npc['wants'] == 'names':
            stones = [e for e in ents() if v('E_ID', e) == L['ID_GRAVE']]
            assert len(stones) == 3 and all(at(e) in reach(False)[1] for e in stones)
            read = []
            for e in stones:
                assert bump(e) == 0
                read.append(tuple(rows()))
                picture('grave')
                close()
            assert sorted(read) == sorted(tuple(pages(L['VP_GRAVES'] + k)) for k in range(3)), 'the inscriptions'
        for var in range(3):                            # every riddle: two wrong answers, then the right one
            for guess in (1, 2, 3):
                r[L['Q_ST']], r[L['Q_VAR']], r[L['Q_KEY']], r[L['Q_CARRY']] = 2, var, 0, 0
                for o in ents():
                    if v('E_LOGIC', o):
                        r[L['E_LOGIC'] + o] = 0
                before = ents()
                r[L['E_CONF'] + hero] = 0
                r[L['E_HP'] + hero] = 60
                assert bump(who) == 0 and rows() == pages(base + var), var
                if guess == 1:
                    picture(f"{npc['wants']}{var + 1}")
                answer(guess)
                if guess == npc['riddles'][var]:
                    assert v('Q_ST') == 3 and rows() == packed(n, 'thx')
                    if var == 2:
                        break
                    close()
                else:
                    assert v('Q_ST') == 2 and v('Q_VAR') == (var + 1) % 3 and v('MODAL_TOP') == 255
                    if npc['wants'] == 'heads':
                        assert len(ents()) == len(before) + 1, 'something crept out'
                        new = next(e for e in ents() if e not in before)
                        call('DELHASH', new)
                        call('ENT_DEL', new)
                    beside(who)
            if v('Q_ST') == 3 and var == 2:
                break
    else:
        x, y = at(who)
        assert bump(who) == 0 and rows() == packed(n, 'ask')
        picture('ask10')
        close()
        thieves = [e for e in ents() if v('E_ID', e) == L['ID_THIEF']]
        assert len(thieves) == 1 and at(thieves[0]) == (x, y) and NPC not in [v('E_ID', e) for e in ents()]
        assert (v('E_PG', thieves[0]), v('E_FBASE', thieves[0]), v('E_NFR', thieves[0])) == (3, 4, 4)
        errands()
        assert v('Q_ST') == 2
        r[L['E_HP'] + thieves[0]] = 120                 # (he may run into the hero, who would catch him)
        for _ in range(30):                             # he runs away
            shot.step(a, 'l')
            shot.step(a, 'r')
        assert at(thieves[0]) != (x, y), 'he does not run'
        r[L['E_HP'] + thieves[0]] = 1
        beside(thieves[0])
        assert bump(thieves[0]) == 1 and v('Q_ST') == 2
        errands()
    assert v('Q_ST') == 3 and rows() == packed(n, 'thx'), 'the thanks'
    picture(f'thanks{FLOOR}')
    close()
    if npc['wants'] != 'names':
        assert v('Q_KEY') == 1 and v('Q_CARRY') == 0
        finish(0)
        if FLOOR in game['second_vaults']:
            # (a door in a wall that both chambers share opens with either key: qg_1 in src/people.asm)
            second = [e for e in ents() if v('E_ID', e) in (10, 12) and in_vault(*at(e), 1) and not in_vault(*at(e), 0)]
            assert not second or bump(second[0]) == 0, 'one key for two chambers'
    else:                                               # the key fits upstairs
        assert v('Q_CARRY') == 1 and v('Q_KEY') == LOCKED
        FLOOR = 10
        LEVEL = game['floor_level'][9]
        while check_floor(game['npcs'][10]) is None:
            pass
        r[L['MEM_DEPTH']] = r[L['Q_CARRY']] = 0
        ride(16)
        a.run_frames(200)
        assert v('PL_DEPTH') == 11 and v('MEM_DEPTH') == 10
        r[L['Q_CARRY']] = 1
        ride(17)
        answer(2)
        a.run_frames(160)
        assert v('PL_DEPTH') == 10 and v('Q_KEY2') and v('Q_CARRY') == 0 and v('Q_KEY') == 0, [v(n) for n in ('PL_DEPTH', 'Q_KEY2', 'Q_CARRY', 'Q_KEY', 'MODAL_TOP', 'GO_UP', 'ST_X', 'V_N')]
        finish(1)
        FLOOR = 11
    print(f'floor {FLOOR}: {npc["wants"]} ok')
else:
    new_floor(FLOOR)
    assert v('Q_ST') not in (1, 2, 3) and NPC not in [v('E_ID', e) for e in ents()]
    assert rows() == packed(8, 'ask'), 'the wizard speaks'
    picture('ask12')
    shot.step(a, 'f')
    a.run_frames(60)
    assert v('MODAL_TOP') == 255 and v('TALK_W') == 255 or not v('WN_ON', v('TALK_W'))
    print('floor 12: the wizard spoke')
