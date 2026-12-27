"""Integration checks for the shared feature bank, through the real loaders.
Run from xe for the 130XE image or from standard for the cartridge."""
from pathlib import Path
exec(Path('verify.py').read_text().split("until('MENULOOP')")[0])
until('MENULOOP')
def put(name,value):r[labels[name]]=value
def menuinput(stick=15,console=7):
 bus.joy=stick;bus.cons=console
 until('MENULOOP')
 bus.joy=15;bus.cons=7
 until('MENULOOP')
def bankcall(name):
 features()
 call(name)
def digits4():
 a=labels['PASSDIGITS']
 return list(r[a:a+4])
assert val('DIFFICULTY')==1
menuinput(13)
assert val('DIFFICULTY')==2
menuinput(14)
assert val('DIFFICULTY')==1
assert r[0xd205] and r[0xd207]
r[0x2fc]=37
menuinput()
assert val('SOUNDOFF') and not r[0xd205] and not r[0xd207]
r[0x2fc]=37
menuinput()
codes=[]
for i in range(94):
 cpu.a=i
 # Preserve A across the test entry. MAKEPASS takes room index in A.
 features()
 call('MAKEPASS')
 code=digits4()
 assert all(0<=d<=9 for d in code) and code[-2]*10+code[-1]==i+1
 codes.append(code)
assert len(set(tuple(d) for d in codes))==94
cpu.pc=labels['MENULOOP']
menuinput(console=3)
assert val('PASSMODE')
menuinput(14)
bus.fire=0
until('MENULOOP')
assert val('PASSMODE') and val('STARTAT')==255
bus.fire=1
menuinput()
for i,n in enumerate(codes[36]):
 for _ in range((n-digits4()[i])%10):menuinput(14)
 if i!=3:menuinput(7)
assert digits4()==codes[36]
bus.fire=0
until('INPUT')
assert val('ROOM')==36 and val('SECTOR')==2 and val('WTYPE')==3
bus.fire=1;bus.cons=6
until('INPUT')
assert val('PAUSED') and digits4()==codes[36]
bus.cons=7;until('INPUT')
bus.cons=6;until('INPUT')
bus.cons=7;until('INPUT')
assert not val('PAUSED')
print('PASS: music, skills, 94 distinct codes, invalid entry, joystick password, pause',flush=True)
put('SCORE',75)
for retries in (2,1,0):
 put('PHASE',2);cpu.pc=labels['MENUINIT']
 until('MENULOOP')
 bus.fire=1;until('MENULOOP')
 bus.fire=0;until('INPUT')
 assert val('CONTINUES')==retries and val('ROOM')==36
 assert val('SCORE')==0 and val('LIVES')==3
assert r[labels['RECORD']+1]==75
put('PHASE',2);cpu.pc=labels['MENUINIT']
until('MENULOOP')
bus.fire=1;until('MENULOOP')
bus.fire=0;until('MENULOOP')
assert val('PHASE')==1
print('PASS: three continues, score reset and session record',flush=True)
bus.fire=1
put('SECTOR',0)
cpu.pc=labels['NEWGAME'];until('INPUT')
def give(n):
 put('PICK',n);put('GX',val('PX'));put('GY',val('PY'))
 call('DRAW');call('SWAP')
 call('COLLECT')
 assert val('PICK')==0
def cycle():
 bus.cons=3;call('CONTROLS')
 bus.cons=7;call('CONTROLS')
put('PREV',0)
give(5);give(6)
assert val('GUN')==2 and val('AMMO')==60
cycle()
assert not val('GUN')
cycle()
assert val('GUN')==1
put('PREV',1);put('COOL',0);call('CONTROLS');put('PREV',0)
assert val('AMMO')==59
cycle()
assert val('GUN')==2 and val('AMMO')==60
cycle();cycle()
assert val('GUN')==1 and val('AMMO')==59
give(8);assert val('BUBBLE')==250
give(9);assert val('POWER')==4 and not val('BUBBLE')
put('TICK',8);bankcall('GADGETS')
assert val('DRONEAIM')==3
assert any(r[labels['AGE']:labels['AGE']+16])
give(11);assert val('LIVES')==4
give(12);assert val('SCORE')==25
give(10);assert val('BOMBS')==3 and val('SHOCK')==14
call('DRAW');call('SWAP')
print('PASS: dual ammo pools, switching, shield, Killer, life, bonus and megabomb',flush=True)
# A bomb that destroys a crowd shows five explosions, all restored later.
put('LEFT',8);put('SLOTS',8);put('PICK',1);put('POWER',0);put('SHOCK',0)
put('GX',20);put('GY',90)
base=labels['BLASTTIME']
r[base:base+5]=bytes(5)
for i in range(8):
 for name,v in [('EX',40+16*i),('EY',90),('LIFE',1),('KIND',20),('HIT',0)]:r[labels[name]+i]=v
for i in reversed(range(6)):
 cpu.x=i;cpu.a=5;call('DAMAGE')
assert all(r[base:base+5]) and len(set(r[labels['BLASTX']:labels['BLASTX']+5]))==5
assert val('FX')==40 and val('LEFT')==2
for i in range(10):
 call('DRAW');call('SWAP')
assert not any(r[base:base+5])
put('SLOTS',0);put('PICK',0);put('INV',7)
r[labels['AGE']:labels['AGE']+24]=bytes(24)
print('PASS: overlapping explosions',flush=True)
# An empty floor brings the next source to 32 frames, in order. A living enemy does not.
put('WAVECOUNT',2)
for n,v in (('WAVELEFT',(3,3)),('WAVELO',(200,44)),('WAVEHI',(0,1))):r[labels[n]:labels[n]+2]=bytes(v)
put('SLOTS',1);features();call('HURRY');assert r[labels['WAVELO']]==200
put('SLOTS',0);features();call('HURRY')
assert (r[labels['WAVELO']],r[labels['WAVELO']+1],r[labels['WAVEHI']+1])==(32,132,0)
# The courier pays 1,000 points while it marches, nothing extra afterwards.
for march,gain in ((100,11),(0,1)):
 put('SCORE',20);put('LEFT',9);put('SLOTS',2);put('PICK',1)
 for n,v in (('LIFE',1),('KIND',10),('EMERGE',march),('EX',80),('EY',90)):r[labels[n]]=v
 r[labels['LIFE']+1]=1
 cpu.x=0;cpu.a=5;call('DAMAGE');assert val('SCORE')==20+gain,(march,val('SCORE'))
put('WAVECOUNT',0);put('SLOTS',0);put('PICK',0);r[labels['LIFE']+1]=0
print('PASS: no waiting in empty rooms, courier bonus',flush=True)
r[labels['AGE']:labels['AGE']+24]=bytes(24)
for i in (0,16):
 for name,v in [('BX',48),('BY',94),('VX',0),('VY',0),('AGE',10)]:
  r[labels[name]+i]=v
put('PICTURE',12)
features()
call('BULLETS')
assert not r[labels['AGE']+16]
print('PASS: flame interception')
