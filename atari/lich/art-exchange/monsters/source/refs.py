from PIL import Image
import json,re
data=json.load(open('../../../data/game.json'))
pal=list(Image.open('../../reference/palette16.png').convert('RGB').getdata())
ids=list(map(int,re.findall('sprite (\\d+),',open('../../../channel/046.md').read())))
assert len(ids)==41
for r in range(6):
 cells=ids[r*8:r*8+8]
 im=Image.new('RGB',(48,24) if r<5 else (12,12),(26,20,38))
 for j,t in enumerate(cells):
  s=data['sheet2' if t>=256 else 'sheet']
  for y in range(8):
   for x in range(8):
    k=int(s[t%256//16*8+y][t%16*8+x],16)
    if k:im.putpixel((j%4*12+2+x,j//4*12+2+y),pal[k])
 im.resize((im.width*12,im.height*12),0).save('ref%d.png'%(r+1))
