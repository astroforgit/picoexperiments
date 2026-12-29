"""What only the station edition has: the player/missile hero and the drawn status panel."""
from pathlib import Path
import sys
exec(Path('verify.py').read_text().split("until('MENULOOP')")[0])
sys.path.insert(0,'.')
import look
until('MENULOOP')
assert not any(r[0xd000:0xd008]) and r[0x2c8]==0
def enter(j):
 r[labels['SECTORS']]=j;cpu.pc=labels['NEWGAME'];until('INPUT')
PM=0x7800;PANEL=0x7000
def cells(first,n):return bytes(r[0x620+first:0x620+first+n])
def text(first,n):return ''.join(chr(c+32) for c in cells(first,n))
def expect(p,m,name):assert p==m,(name,p,m)
enter(0);r[labels['INV']]=0
for step in (0,8):
 for aim in range(8):
  r[labels['AIM']]=aim;r[labels['TICK']]=step;r[labels['MOVING']]=step
  r[labels['PX']]=70+aim;r[labels['PY']]=60+10*aim
  call('SWAP')
  y=60+10*aim+12
  for page,want in zip((0x400,0x500,0x300),look.hero_players(aim+step)):
   strip=r[PM+page:PM+page+256];expect(list(strip[y:y+18]),want,(aim,step,page))
   assert not any(strip[:y]) and not any(strip[y+18:]),'old figure left behind'
  assert r[0xd000]==r[0xd001]==70+aim+44 and [r[0xd007-i] for i in range(4)]==[115+aim+2*i for i in range(4)]
print('PASS: hero in 8 directions and both steps, no trail',flush=True)
def panel():
 for _ in range(8):call('SWAP')
r[labels['HP']]=4;r[labels['LIVES']]=2;r[labels['BOMBS']]=1;r[labels['SCORE']]=34;r[labels['HUND']]=12
r[labels['GUN']]=2;r[labels['AMMO']]=57
call('STATUS');panel()
assert cells(10,10)==bytes([64]*4+[65]*6) and text(7,1)=='2' and text(47,1)=='1'
assert text(32,6)=='123400' and text(28,2)=='57' and cells(21,6)==bytes(range(78,84)),text(32,6)
assert text(71,2)=='1A' and text(74,3)=='%03d'%val('LEFT') and text(61,8)=='SECTOR 1'
assert cells(50,10)==bytes([64]*10)
# Every cell of the panel shows its glyph, everything else is the picture.
features()
glyph=[labels['GLYPH%d'%y] for y in range(7)]
want=bytearray(bus[labels['PANELART']+i] for i in range(1040))
for c in range(80):
 if r[0x620+c]!=255:
  for y in range(7):want[(120 if c<40 else 600)+c%40+40*y]=bus[glyph[y]+r[0x620+c]]
assert r[PANEL:PANEL+1040]==want
r[labels['NOTICE']]=5;r[labels['NOTICETIME']]=9;call('STATUS');panel();assert text(61,8)=='PLASMA  '
bus.cons=6;until('INPUT');assert val('PAUSED')==1 and text(61,8)=='PAUSED  ' and text(21,5)=='CODE ' and text(26,4).isdigit()
bus.cons=7;until('INPUT');bus.cons=6;until('INPUT');bus.cons=7;assert val('PAUSED')==0
r[labels['NOTICE']]=0;clearroom();call('STATUS');panel()
assert text(61,8)=='ALL DEAD' and text(74,4)=='EXIT' and cells(50,10)==bytes([65]*10)
print('PASS: panel values, messages, pause and exit',flush=True)
enter(8);r[labels['INV']]=0;r[labels['AIM']]=2;r[labels['MOVING']]=0;call('SWAP')
top=(val('PY')>>1)+6
assert list(r[PM+0x180+top:PM+0x188+top])==look.hero_boss(2)[0] and r[0x26f]==0x11
panel();assert text(61,8)=='HIT CORE'
print('PASS: hero and orders in a boss room')
