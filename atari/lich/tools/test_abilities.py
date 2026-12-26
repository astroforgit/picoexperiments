#!/usr/bin/env python3
"""Exercise native 6502 abilities. Run without arguments, or pass ability names."""
import concurrent.futures
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
import lichdata as LD

ROOT = Path(__file__).resolve().parents[1]


def build_part(names):
    # A worker owns every generated file, including labels and data.
    with tempfile.TemporaryDirectory(prefix='lich-ability-') as tmp:
        dst = Path(tmp) / 'atari/lich'
        for folder in ('src', 'tools', 'gen', 'pico', 'data'):
            shutil.copytree(ROOT / folder, dst / folder, ignore=shutil.ignore_patterns('__pycache__'))
        for f in ('lich.asm', 'build.sh', 'art-exchange/portraits/portraits.png',
                  'art-exchange/portraits/portraits2.png', 'art-exchange/events/events.png'):
            (dst / f).parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(ROOT / f, dst / f)
        path = dst / 'data/game.json'
        game = json.loads(path.read_text())
        # Retain today's full text dictionary and all mandatory quest labels.
        game['windows'].update(ml_intro=['^test'], ml_win=['^win'])
        ids = [i for i, m in enumerate(game['monsters'], 1) if i > 1 and not m['prop']]
        if len(ids) < len(names):
            raise ValueError('Too few fixture monsters')
        for idx, name in zip(ids, names):
            game['monsters'][idx-1].update(abilities=[name], enabled=True, atk=2, hp=20,
                                           sight=6, range=5 if name == 'bolt' else 1)
        path.write_text(json.dumps(game))
        env = dict(os.environ, OPENBLAS_NUM_THREADS='1')
        for cmd in ([sys.executable, 'tools/make_data.py'], ['bash', 'build.sh'],
                    [sys.executable, 'tools/test_abilities.py', '--worker', *names]):
            result = subprocess.run(cmd, cwd=dst, env=env, text=True, timeout=100,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if result.returncode:
                raise RuntimeError(result.stdout)
        return result.stdout


def exercise(a, labels, name, idx):
    r, cpu = a.mem.ram, a.cpu

    def put(key, val, i=0):
        r[labels[key]+i] = val

    def get(key, i=0):
        return r[labels[key]+i]

    def call(key, x=0, y=0, acc=0):
        cpu.x, cpu.y, cpu.a = x, y, acc
        a.call(labels[key], limit=200000)
        return cpu.x

    def check(ok, detail):
        if not ok:
            raise AssertionError(f'{name}: {detail}')

    # Start with a clear, lit room. No video interrupt or user input.
    a.next_frame = 10**12
    call('CLEAR_RAM')
    call('MAKE_SQUARES')
    if name == 'curse':
        call('DETECT_VBXE')
        call('VBXE_SETUP')
        call('BCB_BEGIN')
    put('PL_WPN', 255)
    put('MODAL_TOP', 255)
    put('PL_DEPTH', 1)
    put('RNG', 53)
    put('RNG', 7, 1)
    for arr, val in [('TMAP', 1), ('OCC', 255), ('FOG', 0)]:
        r[labels[arr]:labels[arr]+4096] = bytes([val])*4096
    far = name in ('bolt', 'flee', 'slow', 'still', 'pounce', 'summon', 'hunter', 'invisible')
    x = 20 if far else 17
    put('A0', 16)
    put('A1', 12)
    h = call('MAKE_E', acc=1)
    put('PL', h)
    put('A0', x)
    e = call('MAKE_MOB', acc=idx)
    check(get('E_ID', e) == idx, 'spawn failed')
    for actor in (h, e):
        put('E_FL', labels['F_MOB'], actor)
        call('ADDHASH', actor)
    put('E_HP', 100, h)
    put('E_HPMAX', 100, h)
    put('E_HP', 10, e)
    put('E_LOGIC', labels['L_CHASE'], e)
    pos = lambda: (get('E_TX', e), get('E_TY', e))
    origin = pos()
    if name in ('boss', 'treasure'):
        put('E_HP', 1, e)
        call('ATTACK_ENTITY', h, e)
        if name == 'boss':
            check(get('PL_WIN') == 1, 'boss kill did not win')
        else:
            check(get('INV_N') == 1 and get('IT_TRAIT') == 3 and get('IT_TYPE') == 0
                  and get('IT_IDF'), 'missing known blessed food')
        return
    if name == 'invisible':
        # Observe the actual draw guard and stop before submitting blits.
        for dx, dy, visible in [(4, 0, False), (1, 0, True), (1, 1, True)]:
            put('E_TX', 16+dx, e)
            put('E_TY', 12+dy, e)
            cpu.x, cpu.pc = e, labels['DRAW_ENTITY']
            for _ in range(250):
                if cpu.pc in (labels['DE_VIS'], labels['DE_R']):
                    break
                a.step()
            check(cpu.pc == labels['DE_VIS' if visible else 'DE_R'], (dx, dy, cpu.pc))
        return
    if name in ('hunter', 'flee'):
        put('E_LOGIC', labels['L_WAIT'], e)
        if name == 'hunter':
            put('TMAP', 48, 12*128+18)
        call('WAIT_LOGIC', e)
        if name == 'hunter':
            check(get('E_LOGIC', e) == labels['L_CHASE'] and get('E_GX', e) == 16,
                  'lost target behind wall')
        else:
            check(get('E_LOGIC', e) == labels['L_FLEE'], 'did not flee')
            call('FLEE_LOGIC', e)
            check(get('E_TX', e) > x, 'did not increase distance')
        return
    if name.startswith('steal'):
        put('INV_N', 1)
        put('IT_ON', 1)
        put('IT_ID', 8)
        put('IT_TYPE', 1)
        if name == 'steal_weapon':
            put('IT_EQ', 1)
            put('PL_WPN', 0)
    if name in ('paralyze', 'vampire'):
        for _ in range(32):
            call('CHASE_LOGIC', e)
            if get('E_PARA', h) if name == 'paralyze' else get('E_HP', e) > 10:
                return
        raise AssertionError(f'{name}: no effect in 32 hits')
    call('CHASE_LOGIC', e)
    if name == 'blink':
        for _ in range(12):
            call('UPDATE_ENTITY', e)
        check(pos() != origin and get('E_HP', h) < 100, 'no blink after hit')
    elif name == 'slow':
        first = pos()
        call('CHASE_LOGIC', e)
        check(first == (x-1, 12) and pos() == first, 'expected move, rest')
    elif name == 'still':
        check(pos() == origin and get('E_GX', e) == 16, 'moved or failed to see target')
    elif name == 'pounce':
        check(pos() == (17, 12), pos())
    elif name == 'summon':
        check(get('ENT_N') == 3 and get('E_CHG', e) >> 4 == labels['P_SUMMON_WAIT'],
              'missing summon or cooldown')
    elif name in ('steal_item', 'steal_weapon', 'stun', 'curse'):
        check(get('E_HP', h) == 100 and get('E_CHG', e) & 1, 'special must replace first hit')
        if name.startswith('steal'):
            check(not get('IT_ON') and not get('INV_N') and get('PL_WPN') == 255, 'theft failed')
        elif name == 'stun':
            check(get('E_PARA', h) == labels['P_STUN_TURNS'], 'stun duration')
        else:
            check(get('FOG') == 2, 'remembered distant tile')
        call('CHASE_LOGIC', e)
        check(get('E_HP', h) < 100, 'second hit did no damage')
    else:
        key, duration = {'poison': ('E_POIS', 'P_POISON_TURNS'),
                         'bolt': ('E_CONF', 'P_CONFUSE_TURNS'),
                         'blind': ('PL_BLIND', 'P_BLIND_TURNS')}[name]
        check(get(key, 0 if name == 'blind' else h) == labels[duration] > 0, key)


def worker(names):
    from emu import Atari, load_labels
    labels = load_labels(ROOT / 'lich.lab')
    game = json.loads((ROOT / 'data/game.json').read_text())
    ids = [i for i, m in enumerate(game['monsters'], 1) if i > 1 and not m['prop']]
    a = Atari(ROOT / 'lich.xex')
    a.boot()
    initial = bytes(a.mem.ram)
    for idx, name in zip(ids, names):
        a.mem.ram[:] = initial
        exercise(a, labels, name, idx)
        print('ok', name)


def main(args):
    if args[:1] == ['--worker']:
        worker(args[1:])
        return
    names = args or LD.ABILITIES
    unknown = set(names) - set(LD.ABILITIES)
    if unknown:
        raise SystemExit('FAIL unknown abilities: ' + ', '.join(sorted(unknown)))
    count = min(8, len(names))
    failures = []
    with concurrent.futures.ThreadPoolExecutor(count) as pool:
        jobs = {pool.submit(build_part, names[i::count]): names[i::count] for i in range(count)}
        for job in concurrent.futures.as_completed(jobs):
            try:
                print(job.result(), end='')
            except Exception as exc:
                failures.append((jobs[job], str(exc)))
    if failures:
        for part, detail in failures:
            print('FAIL', part, detail)
        raise SystemExit(1)
    print('PASS', len(names), 'abilities')


if __name__ == '__main__':
    main(sys.argv[1:])
