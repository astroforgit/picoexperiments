#!/usr/bin/env python3
"""The bricks: the 6502 and tools/balance.cjs must agree when the ship hits one, and they must be drawn where they hit.
test_bricks.py SEED COUNT"""
import json, subprocess, sys
from pathlib import Path
import numpy as np
ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
from look import game, start
js = """const X=require('./tools/reference.cjs'),B=require('./tools/balance.cjs');const r=X.route(0,246),out=[];let s=%s;
const rnd=()=>(s=(s*1103515245+12345)%%2147483648)/2147483648,A=65536/Math.PI/2,w=r.map((g,i)=>i).filter(i=>i<242&&r[i].brick);
for(let i=0;i<%s;i++){const n=w[Math.floor(rnd()*w.length)],k=Math.floor(rnd()*49),a=(Math.round(-r[n].brick.angle*A+(rnd()-.5)*(rnd()<.5?65536:20000)))&65535;
const t=d=>!!B.brickHit(r[n].brick,.92*k/48,a/A+d);out.push([n,k,a,+t(0),+(t(.03)!==t(0)||t(-.03)!==t(0))])}
console.log(JSON.stringify(out))""" % tuple(sys.argv[1:3])
cases = json.loads(subprocess.run(['node', '-e', js], cwd=ROOT, capture_output=True, text=True, check=True).stdout)
a = game(); a.run_frames(240); r, L = a.mem.ram, a.L
r[0xd40e] = 0; a.m.in_vbi = 1
r[L['RUN_TURN']] = r[L['RUN_TURN'] + 1] = 0
r[0x0400:0x0409] = bytes([0x20, L['BRICK_HIT'] & 255, L['BRICK_HIT'] >> 8, 0xa9, 0, 0x2a, 0x85, 0xa0, 0x60])
wrong, hits = [], 0
for n, k, a16, want, near in cases:
    r[L['RUN_IDX']], r[L['RK']], r[L['ANGLE']], r[L['ANGLE'] + 1] = n, k, a16 & 255, a16 >> 8
    a.call(0x0400); hits += want
    if r[0xa0] != want and not near: wrong.append((n, k, a16, want))
print(f'{len(cases)} states, {hits} hits, {len(wrong)} wrong', wrong[:5])
# the picture: in a flight, a few ticks before the bricks come, each of them is there
a = start(game(), 1, nohit=1); r = a.mem.ram; r[L['MARKSW']] = 0; r[L['DEMO']] = 0      # the tunnel does not turn
seen, missing, done = 0, [], set()
yy, xx = np.mgrid[:200, :256]
while seen < 20:
    a.run_frames(1)
    n = r[L['RUN_IDX']]; left = r[L['RUN_LEFT']] + 256 * r[L['RUN_LEFT'] + 1] - r[L['RT_BT'] + n]
    if n in done or not r[L['RT_BT'] + n] or not 0 <= left < 3 or r[L['FLIP']]: continue
    done.add(n)
    pic = a.vram[0x10000 * (1 - r[L['BUFFER']]):][:200 * 256].reshape(200, 256)
    brick = (pic >= 0x94) & (pic <= 0x97)
    goal = r[L['RT_GOAL_L'] + n] + 256 * r[L['RT_GOAL_H'] + n] + r[L['RUN_TURN']] + 256 * r[L['RUN_TURN'] + 1] + r[L['ANGLE']] + 256 * r[L['ANGLE'] + 1]
    bend = max(abs((r[L[k] + n] + 128) % 256 - 128) for k in ('RT_BX', 'RT_BY'))
    for i in range(4):
        p = r[L['RT_BP'] + n] + i
        if r[L['BP_K'] + p] == 255: continue
        th = (goal / 256 + r[L['RT_BA'] + n] + r[L['BP_A'] + p]) * np.pi / 128
        # (the picture is a few ticks old: the brick is smaller and nearer to the middle, which may be moved by a bend)
        size = r[L['BP_K'] + p] * 1.51
        found = max(brick[np.hypot(xx - 128 + np.sin(th) * size * f, yy - 100 - np.cos(th) * size * f) < (26 if bend > 35 else 14)].sum() for f in (.35, .42, .5, .6, .7, .8, .9, 1))
        if found < 12: missing.append((n, i, int(found)))
    seen += 1
print(f'{seen} groups of bricks seen, missing: {missing}')
sys.exit(bool(wrong or missing))
