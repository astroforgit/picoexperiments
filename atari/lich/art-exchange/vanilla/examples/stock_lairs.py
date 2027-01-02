"""Native stock Atari lairs. Pass the desired floor numbers on the command line."""
from pathlib import Path
import json,sys,random
from PIL import Image
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root))
from check_lair import ROWS,CHART,check
names='- rdzokrata grzybno topielnia kosciary zuzlowisko korzeniec mgliszcze zegarnia zwierciadlisko podszewka zapomnisko czarnodwor'.split()
pal=['','04 FC F6 9A','40 2C 26 8C','92 9E 96 2A','40 1E 18 58','02 1C 06 28','02 FA E6 8C','82 0E 88 38','02 FE 16 7C','92 8E 78 3A','40 4C 36 9C','02 DA 06 48','82 8C 76 FA']
def rows(s):
 r=s.split()
 assert all(len(a)==8 for a in r),[a for a in r if len(a)!=8]
 return r
def dbl(s):return [a for a in rows(s) for i in range(2)]
walls={
12:("mm..mm.. mmlmmmml mmmmmmmm dmmmmmdm mm.d.mmm m.d.d.mm md...dmm d.....dd","mmmdmmmd mlmdmmlm mmmdmmmd mmmmmmmm dmmmmmdm mmldmmmd mmmdmmmd dddddddd","md...dmm d.....dm ......dd ........"),
11:("mmmmmmmd mmlmmmmd mmmmmddm mmdmdmmm m.ddmmmd dmmmmmdd .ddmmd.. ...dd...","mmmmmmdm mlmmmdmm mmmmddmd dddddmmd mmmdmmmm mmmmmlmm mmdmmmmd dmmddddd",".md.dmd. .d..md.. ....d... ........"),
10:("mmmmmmmm lmmmlmmm .dmmd.dm m.d..mm. mm..mlmm mmlmmmmd dmmmd..m .d...dd.","mm.dmmmd lmm.dmmd mmmm.dmm dmmml.dm m.dmml.m mm.dmmmd lmm.dmmd mmmm.dmm","m.dmd.dm d..m..d. ...d.... ........"),
8:(".mm..mm. mmmlmmmm mm.dd.mm lm.mm.mm mm.dd.mm mmmmmmmm .mm..mm. .dd..dd.",".dmmmmd. .mlmmmd. mmm..mmm mmdlldmm mmm..mmm .mmmmmm. .dmddmd. .dmmmmd.",".mm..mm. .dd..dd. .d...d.. ........"),
7:("mmmmmlmm dmmmmmmm ..dmmd.. mmm..dmm lmmlmmmm dmmmmmdd ...dd... .dd...dd","mmd.dmml lmmdmmmm mmmmmmmd .dmmmdd. mmmd.dmm mmmddmmm dmmlmmmd .dmmmmd.","d..dmmd. .dmmdd.. dd...... ........"),
6:("mmd..dmm mmmddmlm dmmlmmmd ..mmmm.. .mmmmlmd mmmd.dmm lmd..dmm md..dmmd","mmd..mmm lmmdmmd. dmmmmlmd .dmmmdmm .mmmd.dm mmlmd..m mmdmmd.m m.dmmmmm","dm..dmm. .d..md.. ...md... ...d...."),
4:(".mm..mm. lmmmmlmm mmmmmmmm .dmmmmd. mm....mm mmmddmmm .mmmmmm. .dd..dd.",".mm..mm. mmlmmmlm dmmmmmmd ..mmlm.. ..mmlm.. .dmmmmd. mmmmlmmm .mm..mm.",".mdmmdm. .d.d..d. ...d.... ........"),
3:("mmmddmmm lmmmmmmd dmmlmmdm .dmmmm.. mmd..dmm lmmdmmml dmmmmmmd ..d..d..","dmmlmmd. mdmmdmmd mmmddmmd mmd.mmlm lmd.mmmm mmm..dmm dmlmmdmm .dmmmmmd","mm...dmm ddmmmd.d ...dd... ........"),
2:(".dmmmmd. dmmlmmmd mmmmmmmm mlmmmdmm dmmmmmmd m.mmm.dm d.m.d.m. ..d.d...","..mmmm.. .mmllmm. mmmdmmmm dmmdmmdm .dmmmm.. ..mlmm.. .mmlmmd. mmmdmmdm",".dm.m.d. .d..d... ....d... ........"),
1:('mmmmmmmd mllmmmmd mmmmmdmd dddddddd .dmmmmd. dmmddmmd mm....mm ml.m.m.d md.m.m.d md.m.m.d md.m.m.d md.m.m.d md.d.d.d md.d.d.d dmmmmmmd ........',
'mmmdmmmd mmmdmmmd dddddddd mmmmmmdm lmmmmmdm mmmmmmdm mmmmdmdm dddddddd mmdmmmmm mmdmlmmm mmdmmmmm dddddddd mmmmmmdm mlmmmmdm mmmmmmdm dddddddd','dm.d.d.d dd...d.d .d...... ........'),
5:('mmmmmmmd mmmmmmmm mmdmmmmm dmmmmmdm mmmmmmdd mmmmd... mmd..mm. ...mlmmm mmlmmmdd mmmdd..m dd...dmm ..ddmmmm mmmmmdmd mmmd.ddd ddd..... ........',
'mmmd.mmm mmmmd.mm mmmmd.mm dmmmm..m mmmmmmd. mmmmmd.. mmmm..md mmm.llmm mm.mlmmm m..mmmmm .dmmmmmm ..mmmmdm md.mmmmm mm..mmmm mmm.mmmm mmm.dmmm','..dmmmd. .ddmd... ..d..... ........'),
9:('mmmmmmmd mlllllmd md..mldd md.mlmmd mdmlm.dd mmlm..md mlm..mmd mm..mmdd md.mmdmd mdmm..md mmmmmmmd dddddddd .mmmmmd. .ddmddd. ........ ........',
'mmmmmmmd mlllllmd md..mldd md.mlmmd mdmlm.dd mmlm..md mlm..mmd mm..mmdd md.mmdmd mdmm..md mdm..mld md..mlmd md.mlmdd mdmlm..d mmmmmmmd dddddddd','..md.dm. ..dd.dd. ...dd... ........'),
}
# Caps, shafts, bases. A dot cuts a black silhouette, dash is clear.
caps={
12:[".--..--. lm.ll.ml mm.mm.mm .mmmmmm. .mlmmmd. .m.dd.m. -.mmmm.- --.mm.--","--....-- -.mllmm. .mm..mmm .m.ll.mm .m.ll.mm .mm..mm. -.mmmm.- --.mm.--","---..--- --.ll.-- -.mllm.- -.mmmm.- .mlmmmd. .mmmmmd. -.mddm.- --.mm.--","-.----.- .lm..lm. .ml..lm. .mmllmm. -.mmmm.- .mmmmmm. .dm..md. --.mm.--"],
11:["---...-- --.mlmm. -.mmmmd. -.mm.d.- -.mldm.- -.mmdm.- -.dmmd.- --.d.---","--..---- -.mm..m. .lmmlmm. .m.m..m. .m.mm.m. .mmmmmd. -.mmd.-- --d.d---","---..--- --.lm.-- --.mm.-- .lmmmmmd .dmmmmmd --.mm.-- --.md.-- -.mmd.--","--...--- -.lmmd.- .mmmmdm. .mdmmdm. .mlmmdm. .dmmmdm. -.mmmd.- --.dd.--"],
10:["-.----.- .lm..lm. .mm..mm. -.mmmm.- .mlmmmd. .mm..md. -.mmmd.- --.dd.--","---..--- --.lm.-- -.mlmm.- .mlm..m. .mm.mlm. -.mlmm.- --.md.-- --.m.---","--....-- .llmmmmd .mmmmmm. -.dmmd.- -.mlmm.- .mmlmmm. .mmmmmm. -.dddd.-","--.----. -.lm..lm .mmlmmm. .dmmlm.- -.mmmm.- .mmlmmm. .mdmmmd. --.mm.--"],
8:["--....-- -.mlmmm. .mmllmm. .m.l..m. .m.lllm. .mm..mm. -.mmmm.- --....--","-.mmmm.- .lmmmmmd .d....d. -.l..m.- --.mm.-- -.mllm.- .mmmmmm. .dddddd.","--....-- -.lmmm.- .mm..mm. .m.ll.m. .m.ll.m. .mm..mm. -.mmmm.- --.mm.--","---.---- --.lm.-- -.mmlm.- .lmmmmmd .m..d.mm .mmmmmm. -.dmmd.- --.mm.--"],
7:["--...--- -.mmml.- .mlmmmd. .mm..mm. .dmllmd. -.mmd.-- --.dm.-- ---d----","----.--- ---.lm.- --.mmmd. -.mllmd. .mmmmmd. -.dmmd.- --.md.-- --d-----","-.---..- .mm..lm. .lm..mm. -.mmmd.- .mllmmd. .dmmmmd. -.mmd.-- --.d.---","--....-- -.mlmmm. .mmd..mm .md.mm.d .m..lm.d .dmmmd.- -.ddd.-- --.m.---"],
6:[".-----.. lm.--.lm .mm..mm. -.mmmm.- -.lmmmd. --.mmd.- -.mmd.-- -.md.---","---.---- -.ml.-.- .lmm.mm. .dmmmlm. -.mmmm.- --.md.-- -.mmdm.- .md..dm.","---.---- --.mm.-- -.mllm.- .mmmdmm. .dmmmmmd -.mdmm.- --.lm.-- --.md.--","-..--.-- .mm..lm. .ml..md. -.mmmd.- .mdmmdm. .d.mm.d. --.mm.-- -.mmmd.-"],
4:["--....-- -.lmmm.- .lmmmmmd .m..m..m .m..m..m -.mm.mm. --.mmm.- --m.m.m-","-.----.- .lm..lm. .mmlmmm. -.mmmm.- -.m..m.- --.mm.-- --.mm.-- --.dd.--","-..--..- .lm..lm. .mmmmmm. -.dmmd.- --.mm.-- -.lmmm.- .mmmmmm. -.d..d.-","--....-- -.mmmlm. .m.ll.m. .m.mm.m. .mmmmmm. -.m..m.- -.mmmm.- --.dd.--"],
3:["--..---- --.lm.-- -.mmmd.- .mmlmmd. .mlmmmd. -.mmmd.- --.dd.-- ---m----","-.---..- .lm-.lm. .mm..md. -.mmmd.- --.mm.-- -.mmlm.- .mdmmmd. --.md.--","--....-- -.lmmlm. .mmddmm. .m.ll.m. .m.ll.m. .dm..md. -.mmmm.- --.dd.--","---.---- --.lm.-- --.mm.-- .l.mm.m. .m.mm.m. .mmmmmm. -.dmmd.- --.mm.--"],
2:["--....-- -.mllm.- .mlmmmmm mmmmdmmm .m.m.m.d -.dmm.-- --.lm.-- --.mm.--","---.---- --.lm.-- -.lmmm.- .mmmmmm. .dmmmdm. --.md.-- -.mmd.-- .mmmmd.-","-..--.-- .lm..lm. mmm.mmm. .m..md.- -.mlmm.- .lmmmmm. .dmdmdd. --.mm.--","---..--- --.mm.-- -.lmdm.- -.mmmm.- .mlmmmmm .mmmdmm. -.dmdm.- --.mm.--"],
1:['---..--- --.lm.-- -.lmmm.- .mm..mm. .m.ll.d. .m.ll.d. .dm..md. -.mmmm.-','--....-- -.lmmm.- .lmmmmmd .m.dm.dm .m.dm.dm .m.dm.dm .dmmmmmd -.dddd.-','---..--- --.lm.-- --.lm.-- -.lmmm.- -.mddm.- --.mm.-- --.mm.-- -.mmmm.-','-..--..- .lm..lm. .mm..mm. .dlmmlm. -.m..m.- -.m..m.- -.mmmm.- --.dd.--'],
5:['----.--- ---.l.-- -..ll.-- .m.llm.- .mlllm.- .mlllmm. -.mllm.- --.mm.--','-------- -..-..-- .mm.mm.- .dmmmm.. .mm..mm. .dmlmmd. -.dmmmd. --....--','------.- -----.m. --..-lm. -.mm.lm. .dmm.mm. .mmm.md. .dmmlmd. -.mmmm.-','---..--- --.mm.-- -.mmmm.- .mmmdmm. .m..m.d. .mllldm. .dmmmmd. -.dddd.-'],
9:['--....-- -.lmmm.- .lm..lm. .m..lmm. .m.lm.m. .mlm..m. -.mmmm.- --....--','---..--- --.ll.-- -.llmm.- .llmmdd. .lmmddm. -.mddm.- --.mm.-- ---..---','-..--..- .lm..lm. .ml..lm. .mmlldm. .dmllmd. -.mmmm.- --.mm.-- --.dd.--','---..--- --.ml.-- --.lm.-- -.mlmm.- .mlmmmd. .lmmmmd. .dmmmmd. -.mmmm.-']}
shafts=['-.lmmm.- -.mddm.- -.m..m.- -.m..m.- -.m..m.- -.m..m.- -.mddm.- -.mmmm.-','--.lm.-- --.mm.-- -.mmmm.- --.md.-- --.md.-- --.md.-- --.mm.-- -.mmmm.-','-.mmmm.- .mmddmm. .m.dd.m. .m.ll.m. .m.dd.m. .dm..md. -.mmmm.- --.dd.--','-.mmmm.- -.lmdm.- -.lmdm.- -.mmdm.- -.mmdm.- -.mmdm.- -.mmdm.- -.mmmm.-']
base='-.mmmm.- .lmmmmmd .ddmmdd. .mmmmmm. .dddddd. ........'
def tile(n,k):
 h,v,f=walls[k]
 if n>=48:
  t=rows(v if n&8 else h)
  if len(t)==8:t=dbl(v if n&8 else h)
  assert len(t)==16
  if not n&1:t[0]='mmmmmmmd'
  if not n&2:
   for j in range(2,12):t[j]='m'+t[j][1:]
  if not n&4:
   for j in range(1,15):t[j]=t[j][:7]+'d'
  if n&8 and n&6:t[1]='mmmmmmmm'
  return t
 if n in [16,17]:
  t=rows('........ .mmmmmm. mlmmmmmd m......d m..ll..d m......d m.llll.d m......d mlllllld m......d mmmmmmmm m......d llllllll mmmmmmmm dddddddd ........')
  return t if n==16 else [a.translate(str.maketrans('ml','dm')) for a in t[::-1]]
 r=random.Random(137*k+n)
 t=[list('........') for i in range(16)]
 for j in range(5):
  x,y=r.randrange(1,7),r.randrange(1,15)
  dx,dy=r.choice([(1,0),(1,0),(1,-1),(0,1)])
  for a,b in [(x-dx,y-dy),(x,y),(x+dx,y+dy)][:2+j%2]:t[b][a]='d'
 while sum(a.count('d') for a in t)<13:t[r.randrange(16)][r.randrange(8)]='d'
 t=[''.join(a) for a in t]
 if n in [2,3,35,39,43]:t=dbl(f)+(t[8:] if n!=3 else ['........']*8)
 return t
def make(k):
 p=root/'lairs'/('%d-%s'%(k,names[k]))
 p.mkdir(exist_ok=True)
 c=dict(zip(['dark','light','middle','accent'],pal[k].split()))
 (p/'colours.json').write_text(json.dumps(c,indent=2)+'\n')
 ink=dict(zip('.dlm',[CHART[i] for i in ['00']+pal[k].split()]))
 def draw(t,x,y):
  for j,a in enumerate(t):
   for i,b in enumerate(a):
    if b!='-':im.putpixel((x+i,y+j),ink[b])
 im=Image.new('RGB',(64,80))
 for y,row in enumerate(ROWS):
  for x,n in enumerate(row):
   t=tile(n,k)
   if n in [1,32,33,34,36,37,38,40,41,42]:assert 11<=''.join(t).count('d')<=19
   draw(t,x*8,y*16)
 im.save(p/'tiles.png')
 im=Image.new('RGBA',(16,24))
 for i in range(2):
  draw(['---mm---','---dd---']+dbl(caps[k][i])+rows('--.mm.-- --.dd.-- --.mm.-- --.mm.-- ---d---- ---d----'),8*i,0)
 im.save(p/'decor.png')
 im=Image.new('RGBA',(32,32))
 for i,s in enumerate(caps[k]):
  draw(dbl(s)+rows(shafts[(i+k)%4])+['--.mm.--']*2+rows(base),8*i,0)
 im.save(p/'props.png')
 print(p.name,check(p) or 'PASS')
for arg in sys.argv[1:]:make(int(arg))
