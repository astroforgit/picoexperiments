"""The look of the station edition: rooms, floor plates, walls, shadows and the orange hero.

Conceptual inks as everywhere: 0 black, 1 teal, 2 amber, 3 ivory. In this edition teal is the dark
floor (background register), so black needs a playfield colour. RoomInk maps ink to ANTIC code.
"""
import os
from pathlib import Path
import numpy as np
from PIL import Image
HERE=Path(__file__).resolve().parent
ART=HERE.parent/'art'/'station'
ROOMINK=np.array([3,0,1,2])
INK=np.array([[0,0,0],[10,136,135],[255,110,5],[255,248,235]])
def inks(im):
 c=np.asarray(im.convert('RGB')).astype(int)
 d=((c[:,:,None,:]-INK)**2).sum(axis=3)
 assert not d.min(axis=2).any(),'colours outside the four inks'
 return d.argmin(axis=2).astype('uint8')
def floor_tile(sector):
 a=inks(Image.open(ART/'floors'/f's{sector}.png'));assert a.shape==(32,32);return a
def wall_tiles(sector):
 a=inks(Image.open(ART/os.environ.get('WALLS','walls')/f's{sector}.png'));assert a.shape==(12,48)
 return [a[:,12*k:12*k+12] for k in range(4)]
def moved(a,dy,dx):
 """A copy moved down and right. What comes in from outside is wall."""
 p=np.pad(a,((dy,0),(dx,0)),constant_values=True)
 return p[:a.shape[0],:a.shape[1]]
def room(free,j,sector,exits,arena=False,tile=None):
 """The 160x96 picture of a room. free: 24x40 walkable cells. exits: (x, y) in colour clocks and lines."""
 floor=np.repeat(np.repeat(free,4,0),4,1);wall=~floor
 tile=floor_tile(sector) if tile is None else tile
 bg=np.tile(tile,(3,5)).copy()
 blocks=wall_tiles(sector)
 for y in range(0,96,12):
  for x in range(0,160,12):
   t=(x//12*3+y//12*7+j)%13
   k=3 if t==4 else 2 if t%5==1 else 1 if t%3==0 else 0
   part=wall[y:y+12,x:x+12]
   bg[y:y+12,x:x+12][part]=blocks[k][:,:part.shape[1]][part]
 yy,xx=np.indices(bg.shape)
 # Light from the top left: long shadow below a wall, short one to its right, soft at the end.
 near=np.zeros_like(wall)
 for dy,dx in ((1,0),(2,0),(3,0),(0,1),(1,1),(2,1),(3,1),(3,2),(0,2),(1,2),(2,2)):near|=moved(wall,dy,dx)
 far=moved(wall,4,1)|moved(wall,4,2)|moved(wall,3,3)|moved(wall,1,3)|moved(wall,2,3)
 bg[floor&far&((xx+yy)%2==0)]=0
 bg[floor&near]=0
 f=np.pad(floor,1)
 up,down,lft,rgt=f[:-2,1:-1],f[2:,1:-1],f[1:-1,:-2],f[1:-1,2:]
 bg[wall&(down|rgt)]=0
 bg[wall&(up|lft)]=3
 # A second, softer line keeps the block edge thick.
 inner=np.pad(wall&(up|lft),1)
 soft=wall&~(up|lft|down|rgt)&(inner[:-2,1:-1]|inner[1:-1,:-2])
 bg[soft]=np.where((xx+yy)[soft]%2,3,1)
 for x,y in [] if arena else exits:
  y//=2
  if x>140 or x<20:
   cx=155 if x>140 else 4;s=1 if x>140 else -1
   bg[y-6:y+7,cx-3:cx+4]=0
   for z in range(-4,5):bg[y+z,cx+s*(2-abs(z))]=2
   bg[[y-6,y+6],cx-3:cx+4]=2
  elif y<12 or y>82:
   cy=91 if y>82 else 4;s=1 if y>82 else -1
   bg[cy-3:cy+4,x-6:x+7]=0
   for z in range(-4,5):bg[cy+s*(2-abs(z)),x+z]=2
   bg[cy-3:cy+4,[x-6,x+6]]=2
 if arena:bg[4:84,8:152]=1      # bosses erase their own trail with plain floor
 return bg
# The hero from above, 8 colour clocks by 16 lines. D, M, L: dark, middle and light orange, K: black.
# Aiming up, up-right and right. The other five are mirror images.
UPWARD='''
.....L..
.....L..
.....M..
..DDDM..
.DKKKMD.
DMKKKMMD
DMLLLMMD
MMLLLLMM
MLLLLLMM
MLLLLMMM
MMLLLMMD
DMMMMMMD
DDMMMMDD
.DDDDDD.
........
........'''
DIAGONAL='''
.......L
......LL
.....MM.
..DDMMM.
.DMMKKM.
DMMMKKKD
MMLLLKKD
MLLLLLMD
MLLLLLMM
MLLLLMMM
MMLLMMMD
DMMMMMD.
DDMMMDD.
.DDDDD..
........
........'''
SIDEWAYS='''
........
........
..DDDD..
.DMMMMD.
DMMMMMD.
DMLLLKK.
MMLLLKK.
MLLLLKK.
MLLLLKK.
MLLLLMD.
MMLLMMMM
DMMMMMLL
DDMMMD..
.DDDD...
........
........'''
def hero(n):
 """Frame n: aim 0-7 clockwise from up, plus 8 for the other step. Values 0 clear, 1 K, 2 D, 3 M, 4 L."""
 aim,step=n%8,n//8
 turn={0:(UPWARD,0,0),1:(DIAGONAL,0,0),2:(SIDEWAYS,0,0),3:(DIAGONAL,1,0),4:(UPWARD,1,0),5:(DIAGONAL,1,1),6:(SIDEWAYS,0,1),7:(DIAGONAL,0,1)}
 text,flip,mirror=turn[aim]
 a=np.array([['.KDML'.index(c) for c in row] for row in text.split()],np.uint8)
 # A boot shows behind the shoulders, left or right.
 if text is UPWARD:a[14:16,[5,2][step]]=[2,2]
 elif text is DIAGONAL:
  if step:a[14:16,2]=2
  else:a[13:15,0]=2
 elif step:a[13:15,0]=2
 else:a[1:3,1]=2
 if flip:a=a[::-1]
 if mirror:a=a[:,::-1]
 return a
def bits(a):return [int(''.join('1' if v else '0' for v in row),2) for row in a]
def hero_players(n):
 """Three columns of 18 bytes: player 0, player 1 (both together: light) and the black missiles, which
 stand one colour clock to the right: a shadow and the dark visor."""
 a=np.pad(hero(n),((0,2),(0,0)))
 p0=(a==2)|(a==4);p1=(a==3)|(a==4)
 body=a>0;shade=np.zeros_like(body);shade[2:]=body[:-2]
 visor=np.zeros_like(body);visor[:,:7]=(a==1)[:,1:]
 return bits(p0),bits(p1),bits(shade|visor)
def hero_boss(n):
 """In boss rooms the players belong to the boss. Orange missiles over a playfield sprite, 8x8.
 Returns the missile bytes and the ink with its solid mask."""
 a=hero(n);top,low=a[0::2],a[1::2]
 a=np.maximum(top,low)
 a[(top==1)|(low==1)]=1
 return bits(a>1),np.zeros_like(a),a>0
