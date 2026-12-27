"""A simple player for measuring rooms: python3 playroom.py ROOM... Also proves that a room can
be cleared and left through every door. Hits are counted, not deadly. Run from standard or xe."""
import sys,math
from collections import deque
from pathlib import Path
exec(Path('verify.py').read_text().split("until('MENULOOP')")[0])
until('MENULOOP')
STICK={0:14,1:6,2:7,3:5,4:13,5:9,6:11,7:10}
def put(n,v):r[labels[n]]=v
def tick():
 cpu.pc=labels['PLAY'];until('REPAINT')
def free(x,y):return 0<=x<160 and 0<=y<192 and r[labels['WALLS']+x//32+y//8*5]>>(x//4%8)&1
def walk(tx,ty,done,limit=600):
 """Follow the shortest path over the floor with the joystick."""
 start=(tx//4,ty//8);dist={start:0};q=deque([start])
 while q:
  x,y=q.popleft()
  for n in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
   if n not in dist and 0<=n[0]<40 and 0<=n[1]<24 and free(4*n[0],8*n[1]):dist[n]=dist[x,y]+1;q.append(n)
 bus.fire=1
 for i in range(limit):
  if done():return i
  x,y=val('PX'),val('PY');c=(x//4,y//8)
  n=min(((c[0]+a,c[1]+b) for a,b in ((-1,0),(1,0),(0,-1),(0,1)) if (c[0]+a,c[1]+b) in dist),key=dist.get) if dist[c] else c
  gx,gy=4*n[0]+2,8*n[1]+4
  # Line up on the cross axis first, so that no corner is touched.
  if n[0]!=c[0]:bus.joy=(13 if gy>y else 14) if abs(gy-y)>2 else (7 if gx>x else 11)
  elif n[1]!=c[1]:bus.joy=(7 if gx>x else 11) if abs(gx-x)>1 else (13 if gy>y else 14)
  else:bus.joy=(7 if gx>x else 11) if abs(gx-x)>1 else (13 if gy>y else 14) if abs(gy-y)>2 else 15
  tick()
 raise AssertionError(('no way',tx,ty,val('PX'),val('PY')))
def enemies():
 return [(r[labels['EX']+i],r[labels['EY']+i],i) for i in range(val('SLOTS')) if r[labels['LIFE']+i]]
def play(j,limit=6000):
 r[labels['SECTORS']]=j;put('SECTOR',0);put('PHASE',0)
 bus.joy=15;bus.fire=1
 cpu.pc=labels['NEWGAME'];until('INPUT')
 total=val('LEFT');hits=0;crowd=[];empty=0;tracks=0
 for i in range(limit):
  if not val('LEFT'):break
  foes=enemies();crowd.append(len(foes))
  empty+=not foes
  x,y=val('PX'),val('PY')
  if foes:
   ex,ey,_=min(foes,key=lambda e:(e[0]-x)**2+((e[1]-y)/2)**2)
   gap=math.hypot(ex-x,(ey-y)/2)
   to=round(math.atan2(ex-x,-(ey-y)/2)/(math.pi/4))%8
   if i%6==0:bus.fire=1;bus.joy=STICK[to]   # turn
   else:
    bus.fire=0
    side=(to+(4 if gap<22 else 2 if i//50%2 else 6))%8
    for d in (side,(side+1)%8,(side+7)%8,(side+2)%8,(side+6)%8):
     ax={0:0,1:1,2:1,3:1,4:0,5:-1,6:-1,7:-1}[d];ay={0:-2,1:-2,2:0,3:2,4:2,5:2,6:0,7:-2}[d]
     if free(x+4*ax,y+4*ay):bus.joy=STICK[d];break
    else:bus.joy=15
  else:
   bus.fire=1;bus.joy=15
   if val('PICK'):bus.joy=(7 if val('GX')>x else 11) if abs(val('GX')-x)>4 else (13 if val('GY')>y else 14)
  tick()
  if val('HP')<10:hits+=10-val('HP');put('HP',10)
  if not i%40:
   for n in ('DRAW','STATUS','SWAP'):call(n)
 else:raise AssertionError(('not cleared',j,val('LEFT'),foes))
 seconds=i/50
 print(f'room {j:2} enemies {total:3} time {seconds:5.1f}s most at once {max(crowd):2} average {sum(crowd)/len(crowd):4.1f} empty {empty/50:4.1f}s hits {hits:2}',end='',flush=True)
 return total
def leave(j):
 """Walk out of every door of the cleared room."""
 info=labels['INFO'];ways=[]
 for k in range(3):
  x,y,to=r[info+3*k:info+3*k+3]
  if not x:break
  snapshot=r[:];b=mapping()
  walk(x,y,lambda:val('ROOM')!=j);assert val('ROOM')==to;ways.append(to)
  r[:]=snapshot;remap(b)
 print('  doors',ways,flush=True);assert ways
for j in map(int,sys.argv[1:]):
 play(j)
 for _ in range(60):tick() if val('WCOLLAPSE') else None
 leave(j)
