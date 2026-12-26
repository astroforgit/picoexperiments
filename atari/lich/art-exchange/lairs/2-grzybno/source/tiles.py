from pathlib import Path
from PIL import Image
root=Path(__file__).resolve().parents[1]
ref=root.parents[1]/'reference'
colors='000000 190f1c 291925 38212c 4b2b34 61404a 49202a 743632 995039 b76a39 e9a74f f7cd79 704462 a86687 d698bb f8cde0'.split()
pal=[bytes.fromhex(c) for c in colors]
def pix(rows):
 assert len(rows)==8 and all(len(r)==8 for r in rows),rows
 return Image.frombytes('RGB',(8,8),b''.join(pal[int(c,16)] for r in rows for c in r))
# The edges of each connected bank use the same cross-section, irrespective of branch type.
def bank(n):
 u,l,r,d=[n&b for b in (1,2,4,8)]
 a=[list(s) for s in ('89988898','98888998','88898888','88999888','98888899','88988888','88888988','89988898')]
 def stamp(x,y,s):
  for i,c in enumerate(s):
   if c!='.':a[y][x+i]=c
 if not u:
  stamp(0,0,'17677761');stamp(0,1,'799a9997');stamp(1,2,'99..a9')
 if not d:
  stamp(0,4,'89999898');stamp(0,5,'99aa9999');stamp(0,6,'77778777');stamp(0,7,'66776776')
 if not l:
  for y,s in enumerate(['69','7a','7a','6a','69','7a','69','69']):stamp(0,y,s)
 if not r:
  for y,s in enumerate(['86','97','96','87','97','96','87','86']):stamp(6,y,s)
 if not u and not l:stamp(0,0,'116');stamp(0,1,'16a');stamp(0,2,'7a')
 if not u and not r:stamp(5,0,'611');stamp(5,1,'971')
 if not d and not l:stamp(0,5,'79a');stamp(0,6,'679');stamp(0,7,'166')
 if not d and not r:stamp(6,5,'97');stamp(6,6,'76');stamp(6,7,'61')
 if n==6:
  a=[list(s) for s in ('87777778','89999999','88888888','88898888','89999998','99999999','77777777','86677668')]
 # Off-centre shelves grow mainly on exposed ends, never on a long run.
 if n in (0,1,2,5,8,12):
  x=1 if not l else 3
  for y,s in enumerate(['.edd.','feeed','6cdc6','..66.']):stamp(x,2+y,s)
 elif n in (3,4,10,11,13):
  for y,s in enumerate(['.dd.','eedd','6cc6']):stamp(2,2+y,s)
 # One common joint across all 4-way combinations.
 for x,connected in [(0,l),(7,r)]:
  if connected:
   for y,c in enumerate('89888978'):a[y][x]=c
 for y,connected in [(0,u),(7,d)]:
  if connected:stamp(0,y,'89888888')
 return pix(a)
tiles={48+n:bank(n) for n in range(16)}
# Dark, continuous soil with a few caps, hyphae or spore clusters.
def soil(detail):
 a=[list('2'*8) for _ in range(8)]
 for x,y,s in detail:
  a[y][x:x+len(s)]=s
 return [''.join(row) for row in a]
plain=[(2,3,'33'),(5,6,'3')]
tiles[1]=pix(soil(plain))
marks=[
 [(1,2,'33'),(5,5,'43'),(4,6,'3')],
 [(4,2,'4'),(2,3,'33'),(2,4,'3'),(5,6,'33')],
 [(1,4,'34'),(3,5,'3'),(5,2,'33')],
 [(4,3,'55'),(3,4,'c543'),(4,5,'41'),(2,6,'311')],
 [(1,5,'33'),(3,2,'4'),(5,4,'33'),(4,5,'3')],
 [(1,5,'44'),(3,6,'3'),(5,2,'3')],
 [(1,1,'3'),(2,2,'43'),(3,3,'4'),(2,4,'33'),(4,4,'34'),(6,5,'3')],
 [(4,1,'3'),(4,2,'4'),(2,3,'34'),(3,4,'43'),(1,5,'33')],
 [(2,2,'3'),(5,3,'43'),(3,4,'34'),(4,5,'3'),(3,6,'3')]]
for i,m in enumerate(marks):tiles[32+i+i//3]=pix(soil(m))
face=['76787667','76776676','66761676','11611161']
for k,base in [(2,plain),(35,marks[0]),(39,[(2,5,"c4"),(1,6,"454"),(2,7,"41")]),(43,marks[7])]:
 tiles[k]=pix(face+soil(base)[4:])
tiles[3]=pix(face+['00000000']*4)
tiles[16]=pix(['29aaaa92','8b6666a7','897aa987','89666787','89799787','89611687','87100177','26100162'])
tiles[17]=pix(['26666662','67aaaa76','6abbbb96','68999986','6aaaaaa6','68888886','79999997','76666667'])
ids=list(range(48,64))+[1,2,3]+list(range(32,44))+[0,16,17]+[0]*6
out=Image.new('RGB',(64,40))
for i,k in enumerate(ids):
 if k:out.paste(tiles[k],(i%8*8,i//8*8))
out.save(root/'tiles.png')
for a in range(16):
 for b in range(16):
  A,B=tiles[48+a],tiles[48+b]
  if a&4 and b&2:assert A.crop((7,0,8,8)).tobytes()==B.crop((0,0,1,8)).tobytes()
  if a&8 and b&1:assert A.crop((0,7,8,8)).tobytes()==B.crop((0,0,8,1)).tobytes()
import random
rng=random.Random(824)
plan=[
'................',
'.##############.',
'.#......#.....#.',
'.#......#.....#.',
'.#..#......#..#.',
'.#..#.........#.',
'.####...#######.',
'.#............#.',
'.#............#.',
'.#..#.....#...#.',
'.#..#.....#...#.',
'.#..###..##...#.',
'.#............#.',
'.#............#.',
'.##############.',
'................']
def w(x,y):return 0<=x<16 and 0<=y<16 and plan[y][x]=='#'
room=Image.new('RGB',(128,128))
for y in range(16):
 for x in range(16):
  if w(x,y):k=48+w(x,y-1)+2*w(x-1,y)+4*w(x+1,y)+8*w(x,y+1)
  elif x<2 or x>13 or y<2 or y>13:k=3 if w(x,y-1) else 0
  else:
   style=(1 if x<8 else 2) if y<7 else (3 if x<5 else 2 if x>10 else 0)
   k=[2,35,39,43][style] if w(x,y-1) else (1 if style==0 else 28+4*style+rng.randrange(3))
   if (x,y)==(2,3):k=17
   if (x,y)==(12,12):k=16
  if k:room.paste(tiles[k],(8*x,8*y))
for file,i,x,y in [('reference/hero.png',0,7,9),('sprites/npc.png',1,12,3)]:
 s=Image.open(root.parents[1]/file).convert('RGBA').crop((i*8,0,i*8+8,8))
 room.paste(s,(x*8,y*8),s)
room.resize((512,512),Image.Resampling.NEAREST).save(root/'preview.png')
