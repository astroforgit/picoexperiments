"""Native 12x16 tiles. Run with Python 3 and Pillow."""
from PIL import Image,ImageDraw
from pathlib import Path
import sys
A=Path(__file__).resolve().parent
sys.path.insert(0,str(A))
from spec import TILES,COLOURS
F,D,Y,G,B,O=COLOURS.values()
def start(bg=F):
 global im,r,e,l,p
 im=Image.new('RGB',(12,16),bg)
 d=ImageDraw.Draw(im);r=d.rectangle;e=d.ellipse;l=d.line;p=d.point
def emit(name,f):
 n=TILES[name];sheet=Image.new('RGB',(12*n,16))
 for i in range(n):
  f(i);sheet.paste(im,(12*i,0))
 sheet.save(A/(name+'.png'))
def wall(k):
 start(D)
 if not k&1:l((1,1,10,1),F)
 if not k&2:l((0,2,0,13),F)
 if not k&4:l((11,2,11,13),F)
 if not k&8:
  l((0,12,11,12),F)
  if room==1:l((5,13,5,15),F)
  else:p([(2,14),(9,14)],F)
 if room==2 and k!=15:p([(5,6),(6,7)],F)
for room in (1,2):emit('wall'+str(room),wall)
for name,c in [('yellow',Y),('green',G)]:
 def crate(i):
  start();edge=B if on else D
  r((1,1,10,14),edge);r((2,2,9,13),c)
  if c==Y:
   for j in range(8):
    k=min(j,7-j)
    p([(3+k,4+j),(8-k,4+j)],edge)
  else:
   e((3,4,8,11),edge);l((4,10,7,6),c);p((3,12),edge)
  if on:
   for x in [0,11]:l((x,4-3*i,x,11+3*i),B)
   for y in [0,15]:l((3-i*2,y,8+i*2,y),B)
 for on in (False,True):emit('crate_'+name+('_on' if on else ''),crate)
 def lock(i):
  start(D)
  e((1,0,10,13),c);r((1,6,10,14),c)
  e((2,2,9,13),D);r((2,7,9,15),D)
  e((3,3,8,12),c);r((3,7,8,14),c)
  e((4,5,7,9),D);r((5,9,6,12),D)
  if c==Y:r((4,0,7,1),c)
  else:p([(1,2),(2,2),(2,1),(10,2),(9,2),(9,1)],G)
 emit('lock_'+name,lock)
 def key(i):
  start()
  for dy,col in [(1,D),(0,c)]:
   l((4,6+dy,4,13+dy),col);l((5,6+dy,5,13+dy),col)
   r((6,12+dy,8,13+dy),col);r((6,9+dy,7,10+dy),col)
   shape=e if c==G else r
   shape((2,1+dy,7,7+dy),col);shape((4,3+dy,5,5+dy),F)
  x,y=[(9,4),(10,3),(9,2),(8,1)][i]
  p((x,y),c)
  if i==1:l((9,3,11,3),c);l((10,1,10,5),c)
 emit('key_'+name,key)

def floor(i):
 start()
 if i:p([(1,2),(2,2+i),(2+i,1)],D)
emit('floor',floor)
def gate(i):
 start()
 for x in [1,10]:
  r((x,0,x,15),D)
  for y in range(i,16,4):p((x,y),Y)
 for x in [4,7]:l((x,6,x+1,8,x,10),Y)
emit('gate',gate)
def target(i):
 start()
 e((0,3-i,11,13+i),B);e((1,5,10,11),F);r((5-i,7,6+i,9),B)
emit('target',target)
def skull(i):
 start()
 e((1,1,10,12),O);r((3,9,8,13),O)
 for x in [2,7]:e((x,5,x+2,8),F)
 for x in [4,7]:l((x,12,x,13),F)
 p([(5,10),(6,10)],F)
 for x in [0,2,9,11]:p((x,15-(x+i)%4),O)
 p((4+i,0),O)
emit('hazard',skull)
def flag(i):
 start();r((2,2,3,14),D);r((1,14,5,15),D);l((2,1,2,13),Y);r((2,0,3,1),Y)
 if opened:
  for x in range(3,12):
   y=2+[0,1,1,0,-1,-1][(x+i*2-i//2)%6]
   l((x,y,x,y+7),Y);p((x,y+8),D)
 else:
  r((1,2,5,10),D)
  for y in [4,8]:l((2,y,4,y-1),F)
  p((4,3+i*4),Y)
for opened in (False,True):emit('flag_open' if opened else 'flag_closed',flag)
def body(i):
 start()
 for j,s in enumerate(['...xxxxx..','..xxxxxx..','..xx...x..','..x.x.xx..','..x....x..','...xxxx...','..xxxxxx..','.xxxxxxxx.','.xxxxxxxx.','.xxxxxxxx.','..xxxxxx..','...xxxx...','...x..x...','...x..x...','..xx..xx..','..xx..xx..']):
  for x,q in enumerate(s):
   if q=='x':p((x+1,j),D)
 for j,row in enumerate(['yy.yy','yyyyy','.yyy.','..y..'] if i else ['y.y','yyy','.y.']):
  for x,q in enumerate(row):
   if q=='y':p((x+5-i,7+j),c)
for c in (Y,G):emit('body_green' if c==G else 'body',body)

