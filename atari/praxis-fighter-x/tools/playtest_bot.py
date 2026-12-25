"""Play the scroll segment HI..LO with a dodging bot and print enemy density per 64 pixels.

Usage: playtest_bot.py GAME_DIR HI LO [SEED]. Prints JSON; run segments side by side.
"""
import sys,json;from pathlib import Path
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'lair/tools'))
import emu
R=Path(sys.argv[1]);hi,lo=int(sys.argv[2]),int(sys.argv[3]);seed=int(sys.argv[4]) if len(sys.argv)>4 else 91;heavy=len(sys.argv)>5
m=emu.Atari(R/'praxis.xex',pal=True,vbxe_page=0xd6);L=emu.load_labels(R/'praxis.lab');ram=m.mem.ram;m.boot()
A={k:L[k.upper()] for k in 'bx by bdx bdy missile_vx_rem missile_vy_rem round_type enx eny ehp visible hitw hith cfg etype px py world event death_age iframes lives rank_value barrage_pending barrage_slot rng mode midboss_down hp_high score chain var_nv waves_to_barrage barrage_event charge bomb_age scrolled'.split()}
def arr(k,n):return np.array(ram[A[k]:A[k]+n],dtype=float)
NB,NE=L['NB'],L['NEN'];cnt=L['EVENTCOUNT']
T=lambda n:[ram[L[n]+i] for i in range(cnt)]
W=[a+256*b for a,b in zip(T('WORLDLO'),T('WORLDHI'))]
m.call(L['RESET']);ram[A['mode']]=1;ram[A['rng']]=seed
ev=next((i for i,w in enumerate(W) if w<=hi),cnt)
def w16(k,v):ram[A[k]]=v&255;ram[A[k]+1]=v>>8
w16('world',hi);w16('event',ev)
if hi<1792:ram[A['midboss_down']]=1
ram[A['rank_value']]=int(sys.argv[6]) if len(sys.argv)>6 else (10 if hi>5900 else 45)
if not heavy:ram[A['barrage_pending']]=0
MOVES=[(15,0,0),(14,0,-1),(13,0,1),(11,-1,0),(7,1,0),(10,-1,-1),(9,-1,1),(6,1,-1),(5,1,1)]
stat={};t=0;idle=0;hits=[]
sgn=lambda a:np.where(a>127,a-256,a)
tt=np.arange(1,15)[:,None]
while t<9000:
    w=ram[A['world']]+256*ram[A['world']+1]
    if w<=lo or ram[A['mode']]!=1:break
    if not heavy:ram[A['waves_to_barrage']]=9;ram[A['barrage_pending']]=0
    by=arr('by',NB);on=by>0;bx=arr('bx',NB)
    ty=arr('round_type',NB);ms=ty==1
    vx=sgn(arr('bdx',NB))+arr('missile_vx_rem',NB)/256;vy=sgn(arr('bdy',NB))+arr('missile_vy_rem',NB)/256
    vx=np.where(ms,vx/16,vx);vy=np.where(ms,vy/16,vy)
    ex,ey,hp,vis=arr('enx',NE),arr('eny',NE),arr('ehp',NE),arr('visible',NE)
    live=(hp>0)&(vis>0);X,Y=ram[A['px']],ram[A['py']]
    k=(hi-w)//64;s=stat.setdefault(hi-k*64,dict(n=0,foe=0,shot=0,peak=0,hit=0,empty=0,rank=0))
    s['n']+=1;f=int(live.sum());b=int(on.sum());s['foe']+=f;s['shot']+=b;s['peak']=max(s['peak'],b);s['empty']+=int(f==0 and b==0);s['rank']=ram[A['rank_value']]
    if t%2==0:
        bxs=bx[on];bys=by[on];vxs=vx[on];vys=vy[on]
        air=live&(ey<Y-8)
        tx=ex[air][np.argmin(abs(ex[air]-X)-ey[air]*.25)] if air.any() else 64
        best=None
        for st,dx,dy in MOVES:
            n=np.minimum(tt[:,0],10)
            PX=np.clip(X+2*dx*n,14,114);PY=np.clip(Y+2*dy*n,20,122)
            c=.02*abs(PX[-1]-tx)+.03*abs(PY[-1]-102)+(.05 if st!=15 else 0)
            if len(bxs):
                d=np.maximum(abs(bxs+vxs*tt-PX[:,None]),abs(bys+vys*tt-PY[:,None]))
                c+=float((np.clip(6-d,0,6)**2/(tt**.5)).max(axis=0).sum())
            if live.any():
                d=np.maximum(abs(ex[live]-PX[:,None])-arr('hitw',NE)[live]/2,abs(ey[live]-PY[:,None])-arr('hith',NE)[live]/2)
                c+=float((np.clip(6-d,0,6)**2).max(axis=0).sum())
            if best is None or c<best[0]:best=(c,st)
        m.set_input(stick=best[1],trig=1);ram[0x270]=ram[0x271]=228
    m.call(L['UPDATE'],limit=200000)
    if ram[A['death_age']]:
        s['hit']+=1;hits.append(w)
        ram[A['death_age']]=0;ram[A['iframes']]=60;ram[A['lives']]=3
        for i in range(NB):ram[A['by']+i]=0
    t+=1
print(json.dumps(dict(hi=hi,lo=lo,updates=t,hits=hits,stat=stat)))
