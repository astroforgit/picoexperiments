from pathlib import Path
from PIL import Image
import sys
n=int(sys.argv[1]) if len(sys.argv)>1 else 41
im=Image.open(Path(__file__).with_name('monsters.png'))
assert im.mode=='RGBA' and im.size==(256,192)
assert set(im.getchannel('A').getdata())=={0,255}
for y in range(6):
 row=im.crop((0,y*32,256,y*32+32))
 colors=len(set(row.getdata()))
 assert colors<=31,colors
 print(y+1,colors)
 for x in range(8):
  tile=row.crop((32*x,0,32*x+32,32))
  area=sum(a>0 for a in tile.getchannel('A').getdata())
  assert (120<area<1024 if y*8+x<n else area==0),(y,x,area)
print(n,'portraits passed')
