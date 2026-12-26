"""Hand-drawn 8px lair tiles. Hex digits address each floor's palette."""
from PIL import Image
from pathlib import Path
import sys
base=Path(__file__).resolve().parents[1]
names='- rdzokrata grzybno topielnia kosciary zuzlowisko korzeniec mgliszcze czarnodwor'.split()
# 0 void, 1..5 soil, 6..b bank, c..f accents
palettes={
1:'10121d 1b202b 252c38 343c49 514032 283041 3c485e 596a81 77879b 9eafbf d0d9df 60322d a65332 e69041 ffd383',
2:'190f1c 291925 38212c 4b2b34 61404a 49202a 743632 995039 b76a39 e9a74f f7cd79 704462 a86687 d698bb f8cde0',
3:'07151d 0c232a 12313a 1a4145 225057 14303a 205059 27696b 359091 66bab1 c3ead3 2b4833 598245 90b555 cbea81',
4:'140e20 241928 322336 433244 574057 392838 634551 906e6a c29477 e5c09b fff0cd 552b56 844181 be68ba eeade1',
5:'140f19 251c22 33252b 413238 58302a 352d39 50414c 695761 86737c 9c8b91 c4b2a1 792631 cd4120 ff8325 ffd25a',
6:'0b1413 16221b 253022 384029 4d4424 412525 663729 935032 ab673b d9904c f5c277 233d22 426727 779a35 b8ca52',
7:'101525 1b2234 272e42 333f56 42516a 293451 4a6081 627fa0 86a1bb b1c7d7 e2eff2 536689 8493b2 bbc8eb ffffff',
8:'090c1e 131934 1b2749 2c3457 473733 162347 284172 365495 5675ae 86a9df d7edfc 805032 bf8139 f8c555 ffe595'}
patterns={
# horizontal, vertical, solid, lower face; corner/end stamp alternatives
1:('77777777 9aaa99a7 88888887 88888887 88889887 77777776 6cddc6cc 76676666',
'69988876 69988876 68888876 67777776 6cddccdc 67666666 699aa976 69988876',
'87777888 a9997aaa 88887888 77777777 88888877 8879aa98 88788888 87777888',
'67766676 676c6776 666c6676 11161111','cddd dabe d876 ccc6','9977 78cd 77cd 667c'),
3:('88988888 99aaa998 88999888 77788777 88988889 99988999 77777777 66777666',
'79899876 7a888976 79879a76 8a888986 89879876 79897876 79a89876 79899876',
'87889878 89899888 99888999 88777888 77788877 88999888 99888999 87889878',
'67776667 77666677 89988788 33644333','ceed dcdc dc.c c...','cdee .dcc .cd. ..c.'),
4:('77777777 99888899 baa99aab 89999998 76766677 99888999 aaaaaaaa 77777777',
'798779a7 7ab87997 789879a7 78987997 79987997 7aa77aa7 79877987 798779a7',
'77777777 8aa88aaa 999aa999 77777777 aaa88aaa 999aa999 88877888 77777777',
'89977899 76767767 68766786 16111161','9bba b6a6 a969 .97a','..9b 8aa9 ba7. 99..'),
5:('77777777 78899887 89887798 88767888 676d7667 dcd6cddc 78778878 77777777',
'6788d876 7887c987 687d6787 698c7886 6787d986 6887c876 798c7876 6788d876',
'78877787 887c7888 87cd7887 7cc78c77 88778dc7 878887c8 78877687 78877787',
'6787c678 767c7767 667666c6 11611161','89c7 7cd7 6edc dc78','c788 dc89 7ec7 87dc'),
6:('88888888 99aa9889 aa98779a 77678a97 889aa978 a997789a 77678877 88888888',
'798aa786 7aa89796 798798a7 7879a897 779a8797 79a87986 79879876 798aa786',
'78799787 87879898 99788779 789a7897 88799988 97887997 88797878 78799787',
'76787678 86776776 76676867 16111611','9aa7 a78a a66a 7997','7ee7 eddc 7d7e c..c'),
7:('88888888 9abaab99 a99999aa 99888999 88778888 78888777 dccddddd 88888888',
'789a9987 79ba9876 78999887 78889786 79888787 78979887 78a99987 789a9987',
'88989888 99888aaa 9aa99889 88877998 97888977 88899888 aa898999 88989888',
'8c887887 dc8cdd8c 7c7c77dc 33433334','baa9 a997 8988 7c77','9ab7 d997 .8dc 7cd.'),
8:('77777777 99999999 88888888 dddddddd 77777777 88888888 67777776 77777777',
'798d7887 798d7887 798d7887 798d7887 798d7887 798d7887 798d7887 798d7887',
'77888877 79888897 88977988 88788788 88788788 88977988 79888897 77888877',
'67877678 67766776 6cc66cc6 11166111','7ee7 eb9d d98d 7dd7','7ef7 d7ad d97d 7ed7')}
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
  cross=['78888887','79888877','78999887','78999a87','77888877','78998877','789aa987','798d7887'][i-1]
  side=['79988777','78888887','79887977','79977997','7887cc87','79a78977','79a88787','798d7887'][i-1]
  if u:a[0]=list(cross)
  if b:a[7]=list(cross)
  for y in range(8):
   if l:a[y][0]=side[y]
   if r:a[y][7]=side[y]
  if n==0:
   a[1][4]="f"
   if i==4:a[5][2:6]=list("cdec")
   if i==7:a[4][3:5]=list("ed")
  if i==7 and n==2:a[3][2]="5"
  tiles[48+n]=pix(a)
 # Floor sketches: worn plates, deposits and cracks. All edges share shade 2.
 textures={1:['3333 2..3','..45 .54. 4...','4... 3333 ...4'],3:['333. ..43','..44 455.','3..3 .33.'],4:['3.3. ..3.','.54. ..44','3... .344'],5:['3334 3...','..5. 33..','55.. .3.5'],6:['.34. 445.','5..3 .53. ..4.','...3 343.'],7:['.333 33..','..44 443.','33.. ..43'],8:['3443 3..3','..4. .434 ..4.','553. ..35']}[i]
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
if __name__=='__main__':
 for num in sys.argv[1:]:build(int(num))
