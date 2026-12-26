from PIL import Image
from pathlib import Path
import runpy,statistics
root=Path(__file__).resolve().parent
runpy.run_path(str(root/'sprites/check.py'))
def png(f,size,alpha=False,limit=None):
 im=Image.open(root/f)
 assert im.format=='PNG' and im.size==size,(f,im.size)
 if alpha:
  assert im.mode=='RGBA' and set(im.getchannel('A').getdata())=={0,255},f
 else:assert im.convert('RGBA').getchannel('A').getextrema()==(255,255),f
 if limit:assert im.getcolors(limit),f
 return im
def cell(im,i,w=8,h=8):
 x=i%(im.width//w)*w;y=i//(im.width//w)*h
 return im.crop((x,y,x+w,y+h))
for f in sorted((root/'lairs').glob('[0-9]*-*')):
 t=png(f/'tiles.png',(64,40),False,16)
 colors=set(t.getdata())
 for name,size in [('decor',(16,12)),('props',(32,16))]:
  im=png(f/(name+'.png'),size,True)
  assert all((r,g,b) in colors for r,g,b,a in im.getdata() if a)
  for n in range(size[0]//8):assert cell(im,n,8,size[1]).getbbox()
 for n in [31,*range(34,40)]:assert not cell(t,n).getbbox()
 assert not cell(t,18).crop((0,4,8,8)).getbbox()
 for n in [17,22,26,30]:assert cell(t,n).crop((0,0,8,4)).tobytes()==cell(t,18).crop((0,0,8,4)).tobytes()
 for a in range(16):
  for b in range(16):
   A,B=cell(t,a),cell(t,b)
   if a&4 and b&2:assert A.crop((7,0,8,8)).tobytes()==B.crop((0,0,1,8)).tobytes()
   if a&8 and b&1:assert A.crop((0,7,8,8)).tobytes()==B.crop((0,0,8,1)).tobytes()
 def l(n):return statistics.mean(cell(t,n).convert('L').getdata())
 assert min(map(l,range(16)))>2*max(map(l,[16,19,20,21,23,24,25,27,28,29]))
 png(f/'preview.png',(512,512))
 print(f.name,'PASS')
pal=set(Image.open(root/'reference/palette16.png').convert('RGB').getdata())-{(0,0,0)}
for file,sz in [('sprites/effects.png',(32,64)),('ui/ui.png',(64,24))]:
 im=png(file,sz,True)
 assert all((r,g,b) in pal for r,g,b,a in im.getdata() if a)
 if file.startswith('ui'):
  assert not im.crop((24,16,64,24)).getbbox()
  assert len(im.crop((4,4,20,20)).getcolors())==1
 else:
  for row in range(8):
   count=[sum(cell(im,row*4+j).getchannel('A').getdata()) for j in range(4)]
   assert count[0]>count[1]>count[2]>count[3]>0
for name in ['portraits','events']:png(name+'/'+name+'.png',(256,32),False,32)
items=png('items/items.png',(192,96),True,31)
for i in range(32):assert bool(cell(items,i,24,24).getbbox())==(i<30)
png('title/logo.png',(128,26),True)
png('title/background.png',(1024,1024))
for name in sorted((root/"lairs").glob("[0-9]*-*")):
 png('entries/'+name.name+'.png',(512,512))
for ending in ['escape','defeat']:png('endings/'+ending+'.png',(640,400))
png('cover/cover.png',(1200,1600));png('cover/label.png',(1200,800))
print('PASS artwork delivery')
vis=png('portraits/portraits2.png',(96,32),False,32)
assert set(vis.convert('RGB').getdata())<=set(Image.open(root/'portraits/portraits.png').convert('RGB').getdata())
npc=png('sprites/npc2.png',(24,8),True)
assert all((r,g,b) in pal for r,g,b,a in npc.getdata() if a)
for i in range(3):assert cell(npc,i).crop((0,7,8,8)).getbbox()
print('PASS visitor artwork')
old=Image.open(root/'items/source/atlas29.png').convert('RGBA')
assert set(items.getdata())==set(old.getdata())
for i in range(32):
 if i!=29:assert cell(old,i,24,24).tobytes()==cell(items,i,24,24).tobytes(),i
wolf=png('sprites/kurzolak.png',(32,8),True)
assert all((r,g,b) in pal for r,g,b,a in wolf.getdata() if a)
assert len({cell(wolf,i).tobytes() for i in range(4)})==4
for i in range(4):assert cell(wolf,i).crop((0,7,8,8)).getbbox()
print('PASS paproch, all other cells unchanged, four kurzołak frames')
heads=png('portraits/portraits3.png',(192,32))
for j in range(6):assert cell(heads,j,32,32).getcolors(32)
p=png('sprites/people.png',(64,8),True)
run=png('sprites/thief.png',(32,8),True)
assert set(run.getdata())<=set(cell(p,2).getdata())
for im in [p,run]:
 assert all((r,g,b) in pal for r,g,b,a in im.getdata() if a)
 assert len({cell(im,j).tobytes() for j in range(im.width//8)})==im.width//8
 for j in range(7 if im==p else 4):assert cell(im,j).crop((0,7,8,8)).getbbox()
assert not cell(p,7).getbbox()
png('monsters/thief.png',(32,32),True,31)
print('PASS six portraits, six sprites, stone, empty slot, four frames and thief')
