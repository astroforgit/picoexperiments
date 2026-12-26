#!/usr/bin/env python3
"""Use every junk effect through the real backpack menu, check the texts kept
in VRAM (windows, title story, junk lines) and that empty pots give junk.

    python3 tools/test_junk.py [--shots]     (after ./build.sh)

The checks run as six independent parts at the same time.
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
raw = (ROOT / 'data/intro.bin').read_bytes()
SHOTS = '--shots' in sys.argv
PARTS = 6
if '--part' not in sys.argv:
    jobs = [subprocess.Popen([sys.executable, __file__, *sys.argv[1:], '--part', str(k)]) for k in range(PARTS)]
    if any([j.wait() for j in jobs]):
        raise SystemExit('FAIL')
    print('PASS junk effects, junk lines and event windows')
    raise SystemExit
PART = int(sys.argv[sys.argv.index('--part') + 1])
JUNK = [i for i, it in enumerate(game['items'], 1) if it['type'] == 2]
assert JUNK

a = shot.run('60')
r = a.mem.ram
assert bytes(a.vram[0x34000:0x34000 + len(raw)]) == raw, 'texts in VRAM'
page = lambda n: raw[0x2000 + n * 512:0x2000 + n * 512 + 384]
assert bytes(r[L['INV_TEXT']:L['INV_TEXT'] + 384]) == page(4), 'title story'
shot.step(a, 'f')
shot.step(a, '120')
for _ in range(12):
    if r[L['MODAL_TOP']] != 255:
        shot.step(a, 'f')
        shot.step(a, '30')
assert r[L['MODAL_TOP']] == 255 and r[L['STATE']] == 1
assert [r[L['IT_ID'] + s] for s in range(len(game['start_items']))] == game['start_items']


def pl(name):
    return r[L[name] + r[L['PL']]]


def alert_rows():
    """The junk alert on screen: its rows as glyph strings."""
    for w in range(8):
        if r[L['WN_ON'] + w] and r[L['WN_HASLIFE'] + w] and r[L['WN_N'] + w]:
            out = []
            for k in range(r[L['WN_N'] + w]):
                i = w * 12 + k
                p = r[L['WN_LO'] + i] | r[L['WN_HI'] + i] << 8
                if L['WN_BUF'] <= p < L['WN_END']:      # (not a closing menu)
                    out.append(bytes(r[p:p + 48]).split(b'\xff')[0])
            if out:
                return out
    return []


def line(n):
    rows = [raw[0x1000 + n * 64 + k * 32:][:32].split(b'\xff')[0] for k in (0, 1)]
    return [x for x in rows if x]


def reset():
    """A healthy hero with one junk item in slot 0 and nothing else."""
    for s in range(9):
        r[L['IT_ON'] + s] = 0
    e = r[L['PL']]
    for k, v in (('E_HP', 10), ('E_HPMAX', 20), ('E_POIS', 0), ('E_CONF', 0), ('E_PARA', 0)):
        r[L[k] + e] = v
    for k, v in (('PL_BLIND', 0), ('PL_WPN', 255), ('PL_XP', 0), ('PL_XP', 0), ('PL_LVL', 1), ('INV_N', 1)):
        r[L[k]] = v
    for w in range(8):                       # old alerts end at once
        if r[L['WN_HASLIFE'] + w]:
            r[L['WN_LIFE'] + w] = 1
    a.run_frames(40)


def use(item, effect, tag):
    reset()
    for k, v in (('ON', 1), ('ID', item), ('TYPE', 2), ('TRAIT', 1), ('STAT', 1), ('IDF', 1), ('EQ', 0),
                 ('HEAL', 0), ('HPMAX', 0), ('ATK', 0)):
        r[L['IT_' + k]] = v
    for k in range(4):
        r[L['FX_TAB'] + item * 4 + k] = LD.JUNK_EFFECTS.index(effect)
    before = dict(pos=(pl('E_TX'), pl('E_TY')), n=r[L['ENT_N']],
                  fog=bytes(r[L['FOG']:L['FOG'] + 4096]).count(2))
    shot.step(a, 'f')
    shot.step(a, '12')
    if SHOTS and tag == 'nothing':
        a.screenshot(ROOT / 'shots/junk_backpack.png', scale=3)
    shot.step(a, 'f')
    shot.step(a, '12')
    shot.step(a, 'f')
    a.run_frames(8)
    rows = alert_rows()
    status = {k: pl('E_' + k) for k in ('HP', 'POIS', 'CONF', 'PARA')}   # before the monsters move
    a.run_frames(45)
    if SHOTS:
        a.screenshot(ROOT / f'shots/junk_{tag}.png', scale=3)
    return before, rows, status


for effect in LD.JUNK_EFFECTS[PART::PARTS]:
    k = LD.JUNK_EFFECTS.index(effect)
    before, rows, status = use(JUNK[0], effect, effect)
    want = [line(24)] if k == 0 else [line(2 * k - 2), line(2 * k - 1)]
    assert rows in want, (effect, rows, want)
    hp = status['HP']
    if effect == 'food':
        assert r[L['IT_ON']] == 1 and r[L['IT_TYPE']] == 0 and r[L['INV_N']] == 1, effect
    else:
        assert not any(r[L['IT_ON'] + s] for s in range(8)) and r[L['INV_N']] == 0, effect
    ok = {'nothing': hp == 10, 'heal': hp == 13, 'hurt': hp == 9, 'poison': status['POIS'] == 3,
          'dizzy': status['CONF'], 'freeze': status['PARA'], 'blind': r[L['PL_BLIND']] > 0,
          'xp': r[L['PL_XP']] == 2, 'maxhp': pl('E_HPMAX') == 21 and hp == 11,
          'hop': pl('E_LOGIC') == 1, 'monster': r[L['ENT_N']] == before['n'] + 1,
          'forget': bytes(r[L['FOG']:L['FOG'] + 4096]).count(2) >= before['fog'], 'food': True}[effect]
    assert ok, (effect, hp, status)
    print('ok', effect)

# every junk item's own line
for n, item in list(enumerate(JUNK))[PART::PARTS]:
    _, rows, _ = use(item, 'nothing', f'item{item}')
    assert rows == line(24 + n), (item, rows, line(24 + n))
    print('ok line', item)
if PART:
    raise SystemExit

# the event windows
for n, name in enumerate(('anvil', 'well', 'altar')):
    a.run_frames(30)
    pc, sp, regs = a.cpu.pc, a.cpu.sp, (a.cpu.a, a.cpu.x, a.cpu.y, a.cpu.p)
    stack = bytes(r[0x100:0x200])
    zp = bytes(r[0x80:0x100])
    a.cpu.a = n
    a.call(L['IN_MODAL'])
    r[0x100:0x200] = stack
    r[0x80:0x100] = zp
    a.cpu.pc, a.cpu.sp = pc, sp
    a.cpu.a, a.cpu.x, a.cpu.y, a.cpu.p = regs
    a.next_frame = a.cpu.processorCycles + 1000
    a.run_frames(40)
    assert bytes(r[L['INV_TEXT']:L['INV_TEXT'] + 384]) == page(n), name
    if SHOTS:
        a.screenshot(ROOT / f'shots/event_{name}.png', scale=3)
    shot.step(a, 'f')
    shot.step(a, '40')
    assert r[L['MODAL_TOP']] == 255
    print('ok window', name)
