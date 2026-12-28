"""Assemble the original illustrated atlases into VBXE strips. Run from art/."""
import numpy as np
from PIL import Image, ImageEnhance, ImageOps
from spec import SPEC, OBSTACLES
from math import sin,cos,pi
def blank(w,h):return Image.new('RGBA',(w,h))
def src(n):return Image.open('source/'+n+'.png').convert('RGBA')
def trim(a):
 b=a.getchannel('A').point(lambda x:255 if x>118 else 0).getbbox()
 return a.crop(b) if b else a
def parts(n,X,Y):
 a=src(n)
 return [trim(a.crop((x,y,u,v))) for y,v in zip(Y,Y[1:]) for x,u in zip(X,X[1:])]
def scale(a,w,h):
 a=a.resize((int(w),int(h)),Image.Resampling.LANCZOS)
 b=ImageEnhance.Contrast(ImageEnhance.Sharpness(a).enhance(1.7)).enhance(1.07)
 b.putalpha(a.getchannel('A').point(lambda x:255 if x>=115 else 0))
 return b
def put(a,b,x,y):
 a.alpha_composite(b,(round(x-b.width//2),round(y-b.height)))
 return a
def strip(n,frames):
 w,h,k,_=SPEC[n]
 assert len(frames)==k,n
 a=blank(w*k,h)
 for i,b in enumerate(frames):
  assert b.size==(w,h),n
  a.paste(b,(i*w,0))
 a.save(n+'.png')
def lean(a,d,pivot=1):
 return a.transform(a.size,Image.Transform.AFFINE,(1,d/a.height,-pivot*d,0,1,0))
def body(s,w=32,W=22,H=34,x=0,y=0,d=0):
 a=blank(w,48)
 put(a,scale(s,W,H),w//2+x,44+y)
 a=lean(a,d)
 return a
def shade(a):
 b=blank(*a.size)
 # Flatten silhouette of the soles into a contact shadow
 foot=trim(a.crop((0,35,a.width,45)))
 shadow=Image.new('RGBA',(min(18,foot.width+2),3),(18,16,36))
 shadow.putalpha(foot.getchannel('A').resize(shadow.size).point(lambda x:255 if x>28 else 0))
 put(b,shadow,a.width//2,45)
 return Image.alpha_composite(b,a)
H=parts('hero',[0,290,530,767,1000,1240,1536],[0,255,510,764,1024])
C=parts('cast',[0,300,610,945,1246],[0,325,664,888,1262])
C[13:]=parts('cast',[300,563,871,1246],[888,1262])
S=[0,1,2,1,0,-1,-2,-1]
B=[0,1,0,-1,0,1,0,-1]
idle=[]
for i,j in enumerate([2,4,5,4,3,1,0,1]):
 a=body(H[j],W=[22,22,25,22,22,23,26,23][i],H=34-abs(S[i])//2,d=S[i])
 if idle:a.paste(idle[0].crop((0,36,32,48)),(0,36))
 idle.append(shade(a))
strip('hero_idle',idle)
walk=[]
for r,n in enumerate(['down','up','side'],1):
 f=[]
 for i,j in enumerate([0,1,2,3,4,5,2,1]):
  a=body(H[6*r+j],W=24 if r==3 else 26,H=34+B[i],d=([0,1,1,0,-2,-4,-3,-1][i] if r==3 else S[i]),x=0 if r==3 else S[i]//2)
  f.append(shade(a))
 walk.append(f)
 strip('hero_'+n,f)
for n,ids in [('thug_idle',[0,0,0,1,1,0]),('thug_swing',[0,1,1,3,3,2])]:
 strip(n,[shade(body(C[j],W=26 if j!=2 else 31,H=[31,30,31,34,35,30][i] if n.endswith('swing') else [31,30,29,30,31,32][i],d=[0,1,0,-1,-2,-1][i])) for i,j in enumerate(ids)])
holes=[]
for i in range(6):
 a=blank(24,24)
 put(a,scale(C[8],24,15),12,21)
 fog=scale(C[9],24,18+i%3)
 if i in (3,4):put(a,fog,12,21)
 else:put(a,fog.crop((10,0,22,fog.height-15)),16+i%2,7)
 holes.append(a)
strip('manhole',holes)
def grounds():
 t=src('tiles')
 for i in range(4):
  f=[]
  for j in [0,1,0,1,0,2,3,2]:
   x,y=t.width//4,t.height//4
   tile=t.crop((j*x+6,i*y+6,(j+1)*x-6,(i+1)*y-6)).resize((24,24))
   if len(f) in [2,3,7]:tile=ImageOps.mirror(tile)
   if len(f)==4:tile=ImageOps.flip(tile)
   m=np.array(tile.convert('RGB'),float)
   m=(m-m.mean((0,1)))*.58+[[62,69,92],[72,59,86],[44,73,71],[76,57,62]][i]
   m[0]+=9;m[:,0]+=6;m[-1]-=11;m[:,-1]-=7
   f.append(Image.fromarray(m.clip(0,255).astype('uint8')).convert('RGBA'))
  strip('ground'+str(i+1),f)
grounds()
E=parts('events',[0,315,620,940,1254],[0,378,670,1000,1254])
def light(a,b):
 z=ImageEnhance.Brightness(a).enhance(b)
 z.putalpha(a.getchannel('A'))
 return z
def patch(a,box,dx=0,dy=0,b=1,angle=0):
 t=a.crop(box)
 a.paste((0,0,0,0),box)
 a.alpha_composite(light(t.rotate(angle),b),(box[0]+dx,box[1]+dy))
 return a
strip('hero_hic',[idle[0],body(H[2],H=31)]+[shade(body(C[12],W=25,H=h,y=y,d=d)) for h,y,d in [(36,-2,-1),(37,-1,1),(33,0,1),(34,0,-1)]])
strip('hero_keys',[idle[0]]+[shade(body(C[13],W=20,H=h,d=d)) for h,d in [(33,-1),(39,1),(38,0),(37,-1),(38,-2)]])
strip('hero_bump',[idle[0],body(E[0],W=25,H=29),body(E[0],W=24,H=31,d=-3),body(H[4],d=1)])
falls=[]
for i in range(10):
 a=blank(48,48);put(a,holes[0],24,48)
 if i<7:
  t=scale(E[[0,0,1,2,3,3,3][i]],[24,27,28,30,30,24,17][i],34)
  y=[6,3,1,2,6,17,28][i]
  a.alpha_composite(t.crop((0,0,t.width,min(34,41-y))),(24-t.width//2,y))
 elif i<9:put(a,scale(E[1].crop((65,0,178,68)),12,7),24,16 if i==7 else 39)
 else:put(a,holes[2],24,48)
 falls.append(a)
strip('hero_fall',falls)
strip('fight',[body((ImageOps.mirror if i>3 else lambda a:a)(E[4+i%4]),48,30+i%3*3,31+B[i]*4,S[i],B[i]) for i in range(8)])
strip('beaten',[patch(body(C[14],48,26,28), (10,15,37,22),i-3,-i%2,1.15) for i in range(6)])
for j,n in enumerate(['home','car']):
 strip('keys_'+n,[put(blank(16,16),light(scale(C[10+j],w,14),b),8,15+B[i]) for i,(w,b) in enumerate(zip([15,12,7,10,14,12,6,11],[1.3,1,.85,1,1.2,1,.8,1]))])
def building(j):
 return body(E[8+j],48,29,39)
def vehicle(j):
 return body(E[12+j],48,39,22)
def blink(a,box,i):
 a.paste(light(a.crop(box),[1,1.35,1.12,.66][i]),box)
 return a
strip('door',[blink(building(0),(14,7,19,14),i) for i in range(4)])
strip('car',[blink(vehicle(0),(38,33,43,38),i) for i in range(4)])
entrance=[]
for i,j in enumerate([0,0,0,0,1,2,2,2,0,3]):
 a=building(j)
 if i<8:
  b=scale(H[12+i%6],[17,18,17,19,18,15,12,8][i],[26,24,27,25,26,23,19,14][i])
  put(a,b,[18,22,17,23,24,24,24,24][i],47-max(0,i-3)*2)
  if i<5:put(a,scale(C[10],6,6),[28,30,27,29,30][i],29+i%2*4)
 entrance.append(a)
strip('door_enter',entrance)
cars=[]
for i,j in enumerate([0,1,1,1,2,2,2,3]):
 a=vehicle(j)
 if i<4:put(a,scale(H[18+i],19,29-i*2),14+i*4,46-i)
 if i in (4,5):patch(a,(19,25,27,31),0,i-6)
 if i==6:blink(a,(19,25,27,31),1)
 cars.append(a)
strip('car_enter',cars)
strip('cop_walk',[shade(body(C[4+j],W=w,H=36+B[i],d=S[i]//2)) for i,(j,w) in enumerate(zip([0,0,1,1,0,0,1,1],[21,17,18,22,20,16,19,21]))])
strip('cop_knock',[shade(body(C[6+j],W=20,H=36,d=d)) for j,d in [(0,0),(0,4),(0,-1),(0,3),(1,-1),(1,1)]])
strip('cop_arrest',[shade(body(C[15],48,34+B[i]*2,35+B[i],d=S[i])) for i in range(8)])
