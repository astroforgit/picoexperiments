from PIL import Image
from pathlib import Path
import os,itertools,statistics
os.chdir(Path(__file__).resolve().parents[1])
def tile(im,i,s=8):
 x=i*s%im.width;y=i*s//im.width*s
 return im.crop((x,y,x+s,y+s))
def lum(c):return sum(x*y for x,y in zip(c,[.299,.587,.114]))
floors=[];walls=[]
for p in sorted(Path('lairs').glob('[1-8]-*/tiles.png')):
 im=Image.open(p).convert('RGB')
 walls.append([lum(c) for i in range(16) for c in tile(im,i).getdata()])
 rgb=[c for i in [19,20,21,23,24,25,27,28,29] for c in tile(im,i).getdata()]
 floors.append([statistics.mean(map(lum,rgb)),statistics.mean(lum(tuple(int(v*.42)+b for v,b in zip(c,(4,6,15)))) for c in rgb)])
print(floors)
print(sorted((round(statistics.mean((a-b)**2 for a,b in zip(walls[i],walls[j]))**.5,2),i+1,j+1) for i,j in itertools.combinations(range(8),2))[:5])
for f,n,s,k in [('sprites/monsters',39,8,4),('items/items',29,24,1),('sprites/hero',1,8,4)]:
 im=Image.open(f+'.png').convert('RGBA')
 def edge(i):
  for j in range(k):
   t=tile(im,i*k+j,s)
   for x,y in itertools.product(range(s),repeat=2):
    if t.getpixel((x,y))[3] and any(not(0<=a<s and 0<=b<s) or not t.getpixel((a,b))[3] for a,b in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)]):yield lum(t.getpixel((x,y)))
 for m in range(2):
  for idx in ({'sprites/monsters':[23,19],'items/items':[20,5,17],'sprites/hero':[1]})[f]:print(idx,m,[round(100*statistics.mean(abs(c-r[m])<25 for c in edge(idx-1))) for r in floors])
  print(f,m,sorted((round(max(statistics.mean(abs(c-r[m])<25 for c in e) for r in floors)*100),i+1,round(statistics.mean(e))) for i in range(n) if (e:=list(edge(i))))[::-1][:8])
