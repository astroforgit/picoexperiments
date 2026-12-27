"""Rooms and waves designed for Maszynka do mięsa. They replace the imported ones.

Cells are 4x8 (x 0..39, y 0..23), the same grid the player walks on. A source releases
N monsters, one every PERIOD frames, the first after DELAY frames (50 per second). The game
shortens a delay when the floor is empty. march=(vx,vy) crosses the room in a straight line,
vx in 1/32 pixels and vy in 1/16 lines for each update, before the monster hunts the player.
"""
SIZE={8:(14,14),10:(30,30),11:(12,12),12:(22,22),13:(14,14),14:(11,11),16:(12,12),18:(12,12),19:(12,12),20:(14,14),21:(12,12),22:(11,11),30:(14,14)}
HP={8:2,10:12,11:4,12:12,13:1,14:1,16:3,18:5,19:1,20:1,21:2,22:1,30:12}
CLEAVER,LOAF=1,2
def src(x,y,kind,n,period,delay,march=None,hp=None):
 return dict(x=x,y=y,kind=kind,n=n,period=period,delay=delay,march=march,hp=hp or HP[kind])
def standing(x,y,kind,hp=None):return dict(x=x,y=y,kind=kind,hp=hp or HP[kind])
def room(floor,walls,start,face,exits,sources=(),actors=(),gift=0,gift_at=None):
 return dict(floor=floor,walls=walls,start=start,face=face,exits=exits,sources=sources,actors=actors,gift=gift,gift_at=gift_at)
UP,RIGHT,DOWN,LEFT=0,2,4,6
# Rectangles are (x, y, width, height).
ROOMS={
0:room([(3,3,34,18),(36,10,3,4)],[(12,9,4,6),(24,9,4,6)],(5,12),RIGHT,[(37,12,1,0)],
 # The loading ramp. One line, then a pincer, then three brutes.
 [src(35,3,20,5,34,45),src(20,2,20,8,22,330),src(20,21,20,8,22,340),src(35,20,16,3,45,640)]),
1:room([(3,3,34,18),(1,10,3,4),(18,1,4,3),(18,20,4,3)],[(9,7,5,3),(26,7,5,3),(9,14,5,3),(26,14,5,3)],(3,12),RIGHT,
 [(20,1,2,LOAF),(20,22,3,CLEAVER)],
 # The clock. The doors open one after the other around the room, then the butcher and his dogs.
 [src(20,2,8,5,12,50),src(37,12,8,5,12,200),src(20,21,8,5,12,350),src(2,12,8,5,12,500),
  src(35,4,12,1,1,700),src(35,19,20,8,14,720)]),
2:room([(3,3,34,18),(18,20,4,3),(36,10,3,4)],[(10,8,20,2),(10,14,20,2)],(20,20),UP,[(37,12,4,0)],
 # The pantry. Quiet, something to eat, a few guards.
 [src(4,4,20,5,40,60),src(35,4,16,4,45,260)],[standing(20,12,18),standing(6,12,11)],gift=1,gift_at=(18,5)),
3:room([(2,2,36,20),(18,1,4,2),(36,10,3,4)],[(8,6,3,3),(29,6,3,3),(8,15,3,3),(29,15,3,3)],(20,3),DOWN,[(37,12,4,0)],
 # Stampede. A flamethrower, and forty reasons to use it.
 [src(2,20,20,14,9,60),src(37,20,20,14,9,75),src(2,3,13,8,10,340),src(37,3,13,8,10,350),src(20,20,10,1,1,560)],
 gift=6,gift_at=(18,11)),
4:room([(2,2,36,20),(1,10,2,4),(18,1,4,2)],[(12,11,2,2),(26,11,2,2)],(3,12),RIGHT,[(20,1,5,0)],
 # Packing lanes. A slanting line crosses the hall again and again, then the last delivery with its escort.
 [src(37,3+4*k,22,5,150,60+24*k,march=(-24,0)) for k in range(5)]+
 [src(2,6,10,1,1,850,march=(20,2)),src(1,4,16,3,40,835,march=(20,2)),src(1,9,16,3,40,835,march=(20,2))]),
5:room([(3,3,34,18),(18,20,4,3),(1,10,3,4),(36,10,3,4)],[(12,8,3,8),(25,8,3,8)],(20,20),UP,[(2,12,6,LOAF),(37,12,7,CLEAVER)],
 # Drum. Two butchers behind the pillars, three short beats from all corners.
 [src(4,4,20,6,8,60),src(35,4,20,6,8,75),src(4,19,20,6,8,320),src(35,19,20,6,8,335),src(20,3,8,8,7,560)],
 [standing(9,12,12),standing(30,12,12)]),
6:room([(3,3,34,18),(36,10,3,4),(18,1,4,3)],[(9,7,2,10),(16,7,2,10),(23,7,2,10),(30,7,2,10)],(36,12),LEFT,[(20,1,8,0)],
 # Shelves. Shooters between the racks, little pressure.
 [src(4,19,19,6,30,120),src(35,19,16,4,40,320)],
 [standing(13,12,18),standing(20,12,18),standing(6,12,11)],gift=2,gift_at=(14,3)),
7:room([(2,2,36,20),(1,10,2,4),(18,1,4,2)],[(10,6,6,2),(24,6,6,2),(10,16,6,2),(24,16,6,2),(18,11,4,2)],(3,12),RIGHT,[(20,1,8,0)],
 # The big horde. Plasma, then everything at once.
 [src(37,3,14,16,10,50),src(37,20,14,16,10,60),src(20,21,14,16,10,260),src(2,20,20,12,10,420),
  src(37,12,30,1,1,600),src(20,2,8,8,10,620)],gift=5,gift_at=(14,9)),
8:room([(2,1,36,20)],[],(20,19),UP,[(19,1,9,0)],actors=[dict(x=20,y=6,kind=35,hp=200)]),
}
def count(r):return len(r['actors'])+sum(s['n'] for s in r['sources'])
COUNTS={k:count(r) for k,r in ROOMS.items()}
def encode(k,sizes,sector=1,letter=None):
 """The 128-byte header and the encounter record of the engine. sizes: monster -> DOS pixels."""
 r=ROOMS[k]
 cells={(x,y) for a,b,w,h in r['floor'] for x in range(a,a+w) for y in range(b,b+h)}
 cells-={(x,y) for a,b,w,h in r['walls'] for x in range(a,a+w) for y in range(b,b+h)}
 assert all(0<x<39 and 0<y<23 for x,y in cells),k
 seen={r['start']};todo=[r['start']]
 assert r['start'] in cells,k
 for x,y in todo:
  for q in ((x-1,y),(x+1,y),(x,y-1),(x,y+1)):
   if q in cells-seen:seen.add(q);todo.append(q)
 assert seen==cells,('unreachable floor',k,sorted(cells-seen)[:5])
 head=bytearray(sum(1<<b for b in range(8) if (8*c+b,y) in cells) for y in range(24) for c in range(5))
 signs=sum(e[3]<<(2*i) for i,e in enumerate(r['exits']));gift=0
 if r['gift']:
  gx,gy=r['gift_at'];assert gx%4==2 and gy%2==1,('gift grid',k)
  assert (gx,gy) in cells,('gift',k);gift=(gx//4)<<4|gy//2
 head+=bytes([4*r['start'][0]+2,8*r['start'][1]+4,r['face'],sector,letter or k+1,signs,r['gift'],gift])
 row=bytearray(10)
 for i,(x,y,to,_) in enumerate(r['exits']):
  assert (x,y) in cells,('exit',k);row[3*i:3*i+3]=bytes([4*x+2,8*y+4,to])
 def entity(o,flag=0):
  w,h=sizes[o['kind']];bw,bh=SIZE.get(o['kind'],(w,h))
  x=max(w//4,min(160-(w+3)//4,4*o['x']+2));y=max(h//2,min(192-h//2,8*o['y']+4))
  assert o['hp']<128 or not flag
  return [x,y,o['kind'],o['hp']|flag,min(bw,w),min(bh,h)]
 row[9]=len(r['actors'])
 for o in r['actors']:row+=bytes(entity(o))
 row.append(len(r['sources']))
 for s in r['sources']:
  vx,vy=s['march'] or (0,0)
  row+=bytes(entity(s,128 if s['march'] else 0)+[s['n'],s['period'],s['delay']&255,s['delay']>>8,vx&255,vy&255])
 assert len(r['sources'])<=8 and len(row)<128 and 0<count(r)<256,k
 return bytes(head),bytes(row)
