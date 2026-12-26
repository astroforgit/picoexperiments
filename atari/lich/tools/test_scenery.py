import sys,json
from pathlib import Path
root=Path(__file__).resolve().parent.parent;sys.path.insert(0,str(root/'tools'))
import shot
from emu import load_labels
L=load_labels(root/'lich.lab');g=json.loads((root/'data/game.json').read_text());a=shot.run('80,f,300,c,90');r=a.mem.ram
out=root/'shots';out.mkdir(exist_ok=True)
a.screenshot(out/'atari-renderer-fixed.png',scale=4)
a.call(L['BLIT_WAIT']);a.call(L['MEMAC_ON']);a.call(L['BCB_PREFILL'])
import lairs as LR
drawn=LR.drawn();here=drawn.get(1)
lit=[0,1,2,3,4,5,6,7,8,9,10,11,12,13,1,15];dark=[0,0,1,5,1,1,13,6,4,4,9,3,13,5,1,1]
def tile(n,fog=0):
 """64 palette entries as 8 rows; None is transparent in props and decorations."""
 if here and n in here['tiles']:
  t=here['tiles'][n];return [[v+(160 if fog else 16) if v else None for v in t[y*8:y*8+8]] for y in range(8)]
 return [[(dark if fog else lit)[int(c,16)] if c!='0' else None for c in row[n%16*8:n%16*8+8]] for row in g['sheet'][n//16*8:n//16*8+8]]
# Lairs have palette entries of their own, so compare the colours on the screen.
assert r[L['FADE_K']]==0
colour=lambda v:tuple(int(c) for c in a.palette[1][v])
first=lambda *v:next((c for c in v if c is not None),0)
def bake(x,y,n,fog):
 r[L['TMAP']+y*128+x]=n;r[L['FOG']+y*128+x]=fog;r[L['A0']]=x;r[L['A1']]=y
 a.call(L['BCB_BEGIN']);a.call(L['BAKE_TILE']);a.call(L['BCB_FLUSH'])
 return [[colour(a.vram[0x40000+(y*8+dy)*1024+x*8+dx]) for dx in range(8)]for dy in range(8)]
for fog in (0,1):
 for n in [71,75,68,70,69,14,23,46]:
  result=bake(20,10,n,fog);src=tile(n,fog);floor=tile(1,fog)
  expected=[[colour(first(src[y][x],floor[y][x])) for x in range(8)]for y in range(8)]
  assert result==expected,(n,fog,result,expected)
# Native decorations use the same selector and pixels as browser overlays.
art=json.loads((root/'data/wall-decorations.json').read_text())
for x in [7,12]:
 y=10;r[L['TMAP']+y*128+x]=54;r[L['TMAP']+(y+1)*128+x]=2
 kind='banner' if (((x+2*y)//5+y)%2) else 'torch';rows=art[kind]+['00000000']*4
 for part,n in enumerate([54,2]):
  result=bake(x,y+part,n,0);base=tile(n)
  if here:over=tile((380 if kind=='torch' else 382)+part)
  else:over=[[lit[int(c,16)] if c!='0' else None for c in row] for row in rows[part*8:part*8+8]]
  expected=[[colour(first(over[dy][dx],base[dy][dx])) for dx in range(8)]for dy in range(8)]
  assert result==expected,(kind,part,result,expected)
# Row cache must exactly cover static tall bases, including map boundaries.
a.call(L['INDEX_OVERHANGS']);bases={int(k)for k,v in g['overhangs'].items()if v['enabled']}
for y in range(32):assert bool(r[0xfa80+y])==any(n in bases for n in r[L['TMAP']+128*y:L['TMAP']+128*(y+1)])
print('PASS native lit/dark scenery backgrounds, torch/banner bake pixels, overhang row cache; screenshot saved.')
# A floor with a lair of its own: every tile in both sheets and all its colours.
of=list(r[L['LAIR_OF']:L['LAIR_OF']+13])
for floor in drawn:
 r[L['PL_DEPTH']]=floor;a.call(L['LOAD_LAIR'])
 lair=drawn[of.index(r[L['LAIR_ALT']+floor],1)]       # floors 8 to 11 borrow a lair without the cartridge
 pal=[bytes(r[L['LAIR_PAL']+30*c:L['LAIR_PAL']+30*c+30]) for c in range(3)]
 assert list(zip(*pal))==[tuple(p) for p in lair['lit'][1:]+lair['dark'][1:]],(floor,'colours')
 again={w:n for n,w in LR.SAME.items()}
 for page,add in ((0,16),(1,160)):
  for n,_ in LR.targets():
   want=lair['tiles'][again.get(n,n)];k=n%256;sheet=((0x14000,0x18000),(0x38000,0x3a000))[n>>8][page]
   got=[int(a.vram[sheet+(k//16*8+y)*128+k%16*8+x]) for y in range(8) for x in range(8)]
   assert got==[v and v+add for v in want],(floor,n,hex(sheet))
print('PASS lairs of floors',*drawn)
