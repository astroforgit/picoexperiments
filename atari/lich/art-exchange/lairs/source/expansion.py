"""Hand-drawn 8px lair tiles. Hex digits address each floor's palette."""
from PIL import Image
from pathlib import Path
import sys
base=Path(__file__).resolve().parents[1]
names=dict(enumerate('zegarnia zwierciadlisko podszewka zapomnisko'.split(),8))
palettes={
8:'100f16 201b21 302929 42352f 4d4036 442a22 68452b 946438 c78943 e9b968 ffebad 225354 39837a 76ba99 b4e2be',
9:'0a0915 151323 201f36 2d2b45 38324d 312347 4c3a63 6f6291 8f87af b9bdd8 f0fcff 205052 40807d 85c6b6 b6f4ce',
10:'150e19 241420 331c26 41232d 523039 481629 732039 98304a b74a56 d57a68 ffa594 364535 637242 a2a852 ffd16b',
11:'101516 191e20 232b2a 303832 394337 304244 465959 647570 89998b b4bca1 e4ebca 44502d 74803e a8aa48 ffc057'}
patterns={
8:('77777777 78799787 79988997 79867897 79876897 79888987 78799787 77777777','77777777 78977887 78a99887 78766787 78cdd687 78cdc687 78999887 77777777','77777777 79888797 78997887 78668987 78998887 7d778997 78898887 77777777','68788786 67677676 66666666 11111111','.aa. a67a 9779 .88.','ced dcc'),
9:('77777777 78aaa987 78a99887 78987887 78879887 78798887 78988887 77777777','77777777 78a99887 78998887 78998887 78988d87 7888d987 788d9987 77777777','77777777 79999887 79989887 79898987 78999887 78998887 78988887 77777777','67999876 67888776 66666666 11111111','..b. .b.. a...','..c .c. e.d'),
10:('77777777 789998f7 79888f97 7888f887 788f8887 78f88897 7f899987 77777777','77777777 799f9887 79878897 788f8897 78878887 789f8887 79878897 77777777','77777777 77988877 79788797 78877887 78877887 79788797 77988877 77777777','67787876 6f776f77 67666766 11111111','dded dcdd eddc cddc','.f. f.f .f.'),
11:('77777777 79aaa987 79898887 78777897 78898887 78778887 7dcd8887 77777777','77777777 79889887 79888887 79878887 79887887 79887887 78888987 77777777','77777777 79aaa887 78888987 77888877 79999787 78888887 78888887 77777777','68788876 7dc787c7 cd6666dc 11111111','edd. dc.. .c..','7.77 777.')}
def setup(i):
 global root,pal
 root=base/(str(i)+'-'+names[i]);(root/'source').mkdir(exist_ok=True,parents=True)
 pal=[bytes.fromhex(c) for c in ('000000 '+palettes[i]).split()]
def pix(rows):
 if isinstance(rows,str):rows=rows.split()
 assert len(rows)==8 and all(len(r)==8 for r in rows),rows
 return Image.frombytes('RGB',(8,8),b''.join(pal[int(c,16)] for r in rows for c in r))
def build(i):
 setup(i)
 h,v,s,face,e,f=patterns[i]
 tiles={}
 for n in range(16):
  u,l,r,b=[bool(n&k) for k in (1,2,4,8)]
  a=[list(z) for z in (s if n==15 else v if u and b else h).split()]
  if not u:a[0]=list('67777776')
  if not b:a[7]=list('66666666')
  for y in range(8):
   if not l:a[y][0]='7' if y in (1,2,3,4,5) else '6'
   if not r:a[y][7]='6'
  if n not in [6,9,15]:
   stamp=(e if n in [0,1,4,10,7] else f).split()
   for y,line in enumerate(stamp):
    for x,c in enumerate(line):
     if c!='.':a[y+1+(n%2)][x+(1 if r else 3)]=c
  # Matched profiles in both axes; cap the two free edges at corners.
  cross,side={8:('78977887','77899877'),9:('78998887','76666667'),10:('788f8887','78977897'),11:('79888887','77888777')}[i]
  if u:a[0]=list(cross)
  if b:a[7]=list(cross)
  for y in range(8):
   if l:a[y][0]=side[y]
   if r:a[y][7]=side[y]
  if n==0:
   a[1][4]="f"
  tiles[48+n]=pix(a)
 # Floor sketches: worn plates, deposits and cracks. All edges share shade 2.
 textures={8:['4333 3...','3111 4..4','4..4 1..1'],9:['..33 33..','...4 ..3. .3..','3343 ..33'],10:['3.3.','..4. .3..','3... .3.. ..3.'],11:['3.4. .4..','333. ..43','4..3 .33.']}[i]
 def soil(k,j):
  t=[list('22222222') for z in range(8)]
  if k<0:t[4][3:5]=list('33')
  else:
   for y,line in enumerate(textures[k].split()):
    for x,c in enumerate(line):
     if c!='.' and not (j==1 and x>1):t[y+2+j][x+1+j]=c
  return [''.join(z) for z in t]
 tiles[1]=pix(soil(-1,0))
 for k in range(3):
  for j in range(3):tiles[32+4*k+j]=pix(soil(k,j))
 for k,num in enumerate([2,35,39,43]):tiles[num]=pix(face.split()+soil(k-1,2)[4:])
 tiles[3]=pix(face.split()+['00000000']*4)
 tiles[16]=pix('79999997 8b6666b8 8a9999a8 88666688 88888888 87111178 87100178 66100166')
 tiles[17]=pix('26666662 67aaaa76 6abbbb96 68999986 6aaaaaa6 68888886 79999997 76666667')
 ids=list(range(48,64))+[1,2,3]+list(range(32,44))+[0,16,17]+[0]*6
 out=Image.new('RGB',(64,40))
 for slot,k in enumerate(ids):
  if k:out.paste(tiles[k],(slot%8*8,slot//8*8))
 out.save(root/'tiles.png')
 for a in range(16):
  for b in range(16):
   A,B=tiles[48+a],tiles[48+b]
   if a&4 and b&2:assert A.crop((7,0,8,8)).tobytes()==B.crop((0,0,1,8)).tobytes()
   if a&8 and b&1:assert A.crop((0,7,8,8)).tobytes()==B.crop((0,0,8,1)).tobytes()
 import random
 rng=random.Random(824)
 plan=[
 '................',
 '.##############.',
 '.#......#.....#.',
 '.#......#.....#.',
 '.#..#......#..#.',
 '.#..#.........#.',
 '.####...#######.',
 '.#............#.',
 '.#............#.',
 '.#..#.....#...#.',
 '.#..#.....#...#.',
 '.#..###..##...#.',
 '.#............#.',
 '.#............#.',
 '.##############.',
 '................']
 def w(x,y):return 0<=x<16 and 0<=y<16 and plan[y][x]=='#'
 room=Image.new('RGB',(128,128))
 for y in range(16):
  for x in range(16):
   if w(x,y):k=48+w(x,y-1)+2*w(x-1,y)+4*w(x+1,y)+8*w(x,y+1)
   elif x<2 or x>13 or y<2 or y>13:k=3 if w(x,y-1) else 0
   else:
    style=(1 if x<8 else 2) if y<7 else (3 if x<5 else 2 if x>10 else 0)
    k=[2,35,39,43][style] if w(x,y-1) else (1 if style==0 else 28+4*style+rng.randrange(3))
    if (x,y)==(2,3):k=17
    if (x,y)==(12,12):k=16
   if k:room.paste(tiles[k],(8*x,8*y))
 for file,i,x,y in [('reference/hero.png',0,7,9),('sprites/npc.png',min(i-1,6),12,3)]:
  s=Image.open(root.parents[1]/file).convert('RGBA').crop((i*8,0,i*8+8,8))
  room.paste(s,(x*8,y*8),s)
 room.resize((512,512),Image.Resampling.NEAREST).save(root/'preview.png')
def objects(i,lines):
 build(i)
 for label,h,group in [('decor',12,lines[:2]),('props',16,lines[2:])]:
  im=Image.new('RGBA',(8*len(group),h))
  for j,pattern in enumerate(group):
   rows=pattern.split()
   assert len(rows)<=h
   for y,row in enumerate(rows,h-len(rows)):
    assert len(row)<=8,row
    for x,c in enumerate(row):
     if c!='.':im.putpixel((j*8+x,y),tuple(pal[int(c,16)])+(255,))
  im.save(root/(label+'.png'))
 room=Image.open(root/'preview.png').resize((128,128),0)
 for label,loc,h in [('decor',[(3,1),(10,6)],12),('props',[(5,3),(10,3),(3,8),(12,9)],16)]:
  for j,(x,y) in enumerate(loc):
   obj=Image.open(root/(label+'.png')).crop((8*j,0,8*j+8,h))
   room.paste(obj,(8*x,8*y),obj)
 room.resize((512,512),0).save(root/'preview.png')
if '8' in sys.argv:objects(8, ["..6aa6 ...b7 ...a7 ...a7 ...a7 ...a7 ..6996 .6aba96 .6aa986 ..6886 ........","..6666 .6aaaa6 69b7bb96 69bbbb96 697bb796 69bbbb96 .687798 ..6666 ........ ........",".aaaaaa .866668 .8bff68 .8bfa68 .68a86 ..688 ...a7 ..6a86 .68a986 .8a9a68 .899998 .aaaaaa .666666","...99 ..9ba8 .99aa98 .866668 .8b7b68 .8b7768 .8bbb68 .866668 .879978 .87a778 .87a778 .8aba78 .879978 .888888 99999998 67....76","..dd.d. .dedced ..ccc.. .999998 9ab77a98 .888886 8aa99998 6cdeedc6 .666666","...aa ...87 ..9aa8 .9aba98 .9aa998 .9a9998 .9a9988 9aaaa998 66688666 ...a9"])
if '9' in sys.argv:objects(9, ["..7777 .7abba7 .7a7a97 .79a797 .77a997 .799787 .78a997 .777777 ........ ........","..8888 .8abba8 .8aba98 .8b9988 .8a8988 .898988 .898988 .898888 89a89887 88.88.87","..dddd .deaaed .daabbc .daab9c .daba9c .db998c .da998c .d9988c .c8888c ..cccc ...dd ...dc ...dc ..cddc .decced","...b ...a..f .a.9.fe .ba98e.9 .a98d89b 98d9fa88 77767776","...f ..fb ..ef ...d ...b ...a ...a .d.9..d .eddeed ...d ...d ..cec .deeedc",".8999998 .86...78 .86...78 .86...78 .86...78 .86...78 .86...78 .86...78 .8999998 .76...67"])
if '10' in sys.argv:objects(10, [".ffffff .eddddc .deccec .ddffdc .cdeedc .cddddc .cddddc ..cccc ........","..6666 .6fffe6 6feeeed6 6fe66ed6 6feeeed6 6fe66ed6 .6eddd6 ..6666 ........",".....bb ....b.b ....bb ....a ....a ...a ...a .ffffff .cdddcc .a99a88 .aa9988 .9aa998 .cddddc .ffffff .666666",".f...e. .b..f.. ..b.b..f ..b.b.b ..99998 .9aaaa98 9a999988 98888877 .777766","..eee ..ede..f ..cdc.ff .aaa..ed .a8a.ddc .988dedc eeedcccc ededaa98 ccc88877","..ffee ..eedd .edeedc .eededc .edeedc .eededc .edeedc .eededc fffffffc cccccccc"])
if '11' in sys.argv:objects(11, ["...cc ..deed .ed..dc .d....c .d....d .dc..dc ..deed ...ff ..f..f ........","...6 ...6 ...f ..fbf ..eff .699976 ..676 ........","...aa ..a999 ..a988 b..99..a a.9aa9.9 a99aa998 .98aa88 ..9a98 ..9a98 ..9a98 .99a998 .788887 89999998 67777776","....99 ....98 .aa.98 .9999977 ...98887 ...98 ...98 ..98 ..98 ..98 .7988 cdd7766","..9999 ..6776 ..8998 .9aaa98 9aa99887 9a999887 .999887 .899987 ..7887 .899998 .677777",".....8 .8...8 .8.78..8 ..88..87 ...8.87 8..887 .8887 ...87 ...87 ...87 ..887 .88877.7 76..6776"])
