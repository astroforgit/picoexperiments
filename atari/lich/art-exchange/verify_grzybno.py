from PIL import Image
from pathlib import Path
import statistics
base=Path(__file__).parent
def check(name,size,mode,limit):
 im=Image.open(base/name)
 assert im.size==size and im.mode==mode and 'transparency' not in im.info
 print(name,size,mode,len(im.getcolors()))
 assert len(im.getcolors())<=limit
 return im
p=check('portraits/portraits.png',(256,32),'RGB',32)
n=check('sprites/npc.png',(56,8),'RGBA',16)
colors=set(Image.open(base/'reference/palette16.png').convert('RGB').getdata())
assert all(a==0 or (a==255 and (r,g,b) in colors-{(0,0,0)}) for count,(r,g,b,a) in n.getcolors())
for i in range(7):assert n.crop((8*i,0,8*i+8,8)).getbbox()
t=check('lairs/2-grzybno/tiles.png',(64,40),'RGB',16)
def cell(i):
 x,y=i%8*8,i//8*8
 return t.crop((x,y,x+8,y+8))
for i in [31,*range(34,40)]:assert cell(i).getbbox()==None
assert not cell(18).crop((0,4,8,8)).getbbox()
for i in (17,22,26,30):assert cell(i).crop((0,0,8,4)).tobytes()==cell(18).crop((0,0,8,4)).tobytes()
for i in range(16):
 for j in range(16):
  if i&4 and j&2:assert cell(i).crop((7,0,8,8)).tobytes()==cell(j).crop((0,0,1,8)).tobytes()
  if i&8 and j&1:assert cell(i).crop((0,7,8,8)).tobytes()==cell(j).crop((0,0,8,1)).tobytes()
def lum(i):return statistics.mean(cell(i).convert('L').getdata())
floor=max(map(lum,[16,19,20,21,23,24,25,27,28,29]))
wall=min(map(lum,range(16)))
assert wall>2*floor
print('128 seams pass. Wall min and floor max mean luma:',wall,floor)
