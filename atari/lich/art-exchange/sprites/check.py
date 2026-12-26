from pathlib import Path
from PIL import Image
root=Path(__file__).resolve().parent
ref=root.parent/'reference'
pal=set(Image.open(ref/'palette16.png').convert('RGB').getdata())-{(0,0,0)}
def fixed(path,sz):
 im=Image.open(path)
 assert im.size==sz and im.mode=='RGBA'
 assert all(not a or (a==255 and (r,g,b) in pal) for r,g,b,a in im.getdata()),path
 return im
for n,w in [('hero',64),('mage',32),('npc',56),('monsters',128)]:
 im=fixed(root/(n+'.png'),(w,80 if n=='monsters' else 8))
 if n in ['hero','mage']:
  for x in range(0,w,8):assert im.crop((x,7,x+8,8)).getbbox()
old=Image.open(ref/'monsters.png')
changed=[]
for n in range(40):
 x,y=n%4*32,n//4*8
 box=x,y,x+32,y+8
 if old.crop(box).tobytes()!=im.crop(box).tobytes():changed.append(n+1)
assert changed==[11,12,14,15,18,19,23,26,27,30,31,34,36,37],changed
print('Checked fixed colours, transparency and changed monsters:',changed)
