from pathlib import Path
from PIL import Image,ImageDraw,ImageOps
import math
A=Path(__file__).resolve().parents[1]
K,T,G,W=[(0,0,0),(10,136,135),(255,110,5),(255,248,235)]
def save(im,path):
 p=A/(path+'.png');p.parent.mkdir(exist_ok=True);im.save(p)
def screen(im):
 colors={K:K,T:(16,53,97),G:(125,228,64),W:(102,189,228)}
 out=im.convert('RGB');out.putdata([colors[q] for q in out.getdata()]);return out
def floor(n):
 im=Image.new('RGB',(32,32),T)
 for y in range(32):
  for x in range(32):
   u=x%16;v=y%16
   dot=u in (2,13) and v in (2,13)
   if n==1:b=(y==0 or u==0 or (v==0 and 4<=u<=12) or (dot and u==v))
   if n==2:b=(u==0 or v==0 or (u+v==3 and u*v>0) or (u==13 and v==13))
   if n==3:b=(v==0 or (x+16*(y//16))%32==0 or v==2 and u in (3,4) or (y==12 and 4<x<12 and x%2==0))
   if n==4:b=(u==0 or y==0 or v==0 and 2<u<14 or dot and v==2 or v==13 and u in (7,8))
   if n==5:b=(x==0 or v==0 or (v in (3,5,7,9,11) and x in range(3,8)) or (v==13 and u==13))
   if n==6:b=(u==0 or y in (0,25) or 25<y<30 and (x+y)%8==0 or u==2 and y in (3,21))
   if n==7:b=(v==0 or (x+8*(y//16))%16==0 or v==13 and (x+8*(y//16))%16 in (2,3,5))
   if n==8:b=(x in (0,3) or y==0 or x==2 and v in (1,9) or (v==0 and x>=8) or v==3 and u in (9,10,12))
   if n==9:b=(x==0 or y==0 or x in (3,29) and y in (3,29))
   if n==10:b=(x==0 or y==0 or (x+y)%8==0 and min(u,v)>2 and max(u,v)<14)
   if n==11:
    a=(x+8*(y//16))%16
    b=(v>=4 and a==0 or v<4 and min(a,16-a)==8-2*v or v==7 and a==3)
   if n==12:b=(u==0 or v==0 or (x*29+y*17+x*y)%97<4)
   if n==13:b=(x==0 or y==0 or (x-16)**2+(y-16)**2<43 and (x%3==0 or (x-16)**2+(y-16)**2>30))
   if n==14:b=(y in (0,6,9,12) or x==0 or 6<y<12 and x in (5,22))
   if b:im.putpixel((x,y),K)
 assert list(im.getdata()).count(T)>=820,n
 return im
def wall(n,k):
 im=Image.new('RGB',(12,12),T);d=ImageDraw.Draw(im)
 d.rectangle((1,1,10,10),K);d.rectangle((2,2,9,9),T)
 for y in range(1,11):
  for x in range(1,11):
   if (x+y)%2==0 and (x<=2 or y<=2 or x==9 or y==9):d.point((x,y),W)
 d.line((2,1,8,1),W);d.line((1,2,1,6),W)
 d.line((3,8,8,8),K);d.line((8,3,8,8),K)
 # Eight industrial panel inserts, one common seam.
 kind=(n-1+k*3)%8
 if kind==0:d.line((3,3,6,3),K);d.point((4,5),K)
 if kind==1:d.line((3,4,7,4),K);d.line((3,6,7,6),K)
 if kind==2:d.arc((3,3,7,7),270,185,K);d.line((5,3,5,5),K)
 if kind==3:
  for i in [3,5]:d.line((i,7,i+2,3),K)
 if kind==4:d.rectangle((3,3,7,7),outline=K);d.point((5,5),K)
 if kind==5:d.line((3,3,3,6,6,6,6,3),K)
 if kind==6:d.line((3,3,7,3,7,5,4,5,4,7),K)
 if kind==7:d.ellipse((3,3,7,7),K);d.rectangle((5,4,5,6),T)
 if k==3:d.line((4,5,6,5),G)
 return im
out=Image.new('RGB',(4*166,4*102))
for n in range(1,15):
 f=floor(n);save(f,'floors/'+('s%d'%n if n<=8 else 'option-'+chr(n+88)))
 room=Image.new('RGB',(160,96))
 for y in range(0,96,32):
  for x in range(0,160,32):room.paste(f,(x,y))
 if n<=8:
  strip=Image.new('RGB',(48,12))
  for i in range(4):strip.paste(wall(n,i),(i*12,0))
  save(strip,'walls/s%d'%n)
  d=ImageDraw.Draw(room)
  for x,y,w,h in [(0,0,160,12),(0,84,160,12),(0,12,12,72),(148,12,12,72),(36,36,60,12),(108,60,40,12)]:
   d.rectangle((x+3,y+3,x+w+2,y+h+2),K)
   for i in range(x,x+w,12):
    for j in range(y,y+h,12):room.paste(wall(n,[0,1,0,2,0,3][(i//12+j//12)%6]),(i,j))
   d.line((x,y,x+w-1,y),W)
 out.paste(screen(room),(((n-1)%4)*166,((n-1)//4)*102))
out.save(A/'metal.png')

