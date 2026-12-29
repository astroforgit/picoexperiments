"""Independent NMOS 6502 cartridge test. No VBXE device or extra RAM."""
import struct,os,zipfile
from pathlib import Path
from py65.devices.mpu6502 import MPU
image=next(Path().glob('maszynka-*.car')).read_bytes()
rom=image[16:]
assert len(rom)==1048576 and struct.unpack('>4sIII',image[:16])==(b'CART',42,sum(rom),0)
labels={s[2]:int(s[1],16) for l in Path('gen/game.lab').read_text().splitlines() if len(s:=l.split())==3 and s[0]=='00'}
class Bus:
 def __init__(self):
  self.ram=bytearray(65536)
  self.bank=127
  self.joy=15;self.fire=1;self.cons=7
 def __getitem__(self,a):
  if 0xa000<=a<0xc000:return rom[self.bank*8192+(a-0xa000)]
  if a==0xd010:return self.fire
  if a==0xd300:return self.joy|240
  if a==0xd01f:return self.cons
  if a==0xd20f:return 255
  if a==0x14:return (cpu.processorCycles//25000)&255
  if 0xd600<=a<=0xd7ff:raise AssertionError('VBXE read')
  return self.ram[a]
 def __setitem__(self,a,v):
  if 0xd500<=a<0xd580:self.bank=a&127;return
  assert not (0xa000<=a<0xc000 or 0xd600<=a<=0xd7ff),hex(a)
  self.ram[a]=v
bus=Bus();r=bus.ram
cpu=MPU(memory=bus,pc=bus[0xbffa]+256*bus[0xbffb])
def until(label):
 addr=labels[label]
 for _ in range(500000):
  assert cpu.disassemble[bus[cpu.pc]][0] not in ("???","BRK"),hex(cpu.pc)
  cpu.step()
  if cpu.pc==addr:return
 raise AssertionError((label,hex(cpu.pc)))
disk=False
def features():
 """Map the shared feature code, as BANKPLUS does."""
 bus.bank=120
def mapping():return bus.bank
def remap(b):bus.bank=b
def video():
 """Screen DMA of a normal room. The station edition shows the hero with players and missiles."""
 return 0x3e if 'HEROLINE' in labels else 0x22
def pmoff():
 """The boss players are gone. In the station edition the hero has taken them over."""
 mine=r[0xd01d]==3 and r[0x26f]==0x31 and r[0xd008]==r[0xd009]==0 if 'HEROLINE' in labels else r[0xd01d]==0
 return mine and r[0xd207]==0 and r[0x22f]==video()
def cleanroom():
 """The room picture that sprites are restored from."""
 off=(val('ROOM')+1)*8192
 return rom[off:off+3840]
def val(n):return r[labels[n]]
def call(label):
 cpu.sp=255;cpu.stPushWord(labels['INPUT']-1);cpu.pc=labels[label]
 until('INPUT')
def steps(n):
 for _ in range(n):until('INPUT')
import sys;sys.path.insert(0,'../standard')
from own_rooms import COUNTS
def clearroom():
 """Let every wave arrive and defeat it, through the real main loop."""
 for i in range(2500):
  steps(1);r[labels['HP']]=10
  for k in range(val('SLOTS')):
   if r[labels['LIFE']+k]:
    cpu.x=k;cpu.a=255;call('DAMAGE')
  if not val('LEFT'):return i
 raise AssertionError(('waves missing',val('LEFT')))
until('MENULOOP')
assert val('PHASE')==1
bus.cons=5;until('GUIDELOOP')
assert val('ROOMROM')==121
bus.cons=7;until('MENULOOP')
assert val('ROOMROM')==122
for i in range(8):
 bus.joy=7;until('MENULOOP')
 bus.joy=15;until('MENULOOP')
 assert val('SECTOR')==(i+1)%8
bus.fire=0;until('INPUT')
assert val('ROOM')==0 and val('LEFT')==COUNTS[0]
bus.fire=1;bus.joy=7;steps(40)
assert val('PX')>40
bus.cons=6;until('INPUT');assert val('PAUSED')==1
bus.cons=7;until('INPUT');bus.cons=6;until('INPUT');assert val('PAUSED')==0
r[labels['PX']]=22;bus.cons=7;bus.fire=0;steps(10);assert any(r[0x89d0:0x89e0])
bus.joy=15;bus.fire=1
bus.cons=5;steps(1)
assert val('BOMBS')==2
bus.cons=7;ticks=clearroom()
r[labels['PX']]=130;r[labels['PY']]=100;bus.joy=7
for i in range(60):
 steps(1)
 if val('ROOM')==1:break
assert val('ROOM')==1
print('PASS: boot, sector selection, movement, pause, gun, bomb and room transition',flush=True)
z=zipfile.ZipFile(os.getenv('ARCHIVE','../ocfull.zip'))
d=z.read('RESOURCE.DES')
resources=[z.read('RESOURCE.4'),z.read('RESOURCE.5')]
total=0
for j in range(94):
 r[labels['ROOM']]=j
 r[labels['VISITED']+j]=0
 cpu.pc=labels['LOADROOM']
 until('INPUT')
 hi,lo=struct.unpack_from('<HH',d,(186+j)*16+12)
 a=resources[int(j>=52)][65536*hi+lo:]
 p=1933+8*a[1932];p+=1+8*a[p]
 records=[struct.unpack_from('<50h',a,p+1+100*k) for k in range(a[p])]
 expected=sum(o[13] if o[1]==10 else int(o[1]!=7) for o in records)
 if j in COUNTS:expected=COUNTS[j]
 total+=expected
 assert val('LEFT')==expected,(j,val('LEFT'),expected)
 bg=cleanroom()
 assert r[0x6100:0x7000]==bg
 call('SWAP')
 call('RESTORE')
 assert r[0x4100:0x5000]==bg,j
 for k in range(3):
  entry=0x8800+3*k
  if not r[entry]:continue
  r[0x8c:0x8e]=r[entry:entry+2]
  call('ESCAPE')
  assert val('ROOM')==r[entry+2]
 if j%20==0:print('Room',j,flush=True)
print('PASS: all 94 rooms,',total,'scheduled opponents, exits and sprite restoration')
# Check both animation phases, every horizontal shift, and the item effects.
r[labels['LIFE']:labels['LIFE']+32]=bytes(32)
r[labels['AGE']:labels['AGE']+24]=bytes(24)
for item in range(1,9):
 for shift in range(4):
  for t in (0,16):
   r[labels['PICK']]=item;r[labels['TICK']]=t
   r[labels['GX']]=70+shift;r[labels['GY']]=84
   call('DRAW')
   call('RESTORE')
   assert r[0x4100:0x5000]==bg
 r[labels['PX']]=val('GX');r[labels['PY']]=val('GY')
 call('COLLECT')
 assert val('PICK')==0
 if item in (5,6):assert val('GUN')==item-4
assert val('INV')==250
print('PASS: item guide, 8 pickups, both glints and all 4 pixel alignments')
# Check the boss meter at full strength, after damage, and on defeat.
r[labels['ROOM']]=8
r[labels['VISITED']+8]=0
cpu.pc=labels['LOADROOM']
until('INPUT')
assert val('BOSSIDX')==0 and val('BOSSMAX')==200
def meter():
 return r[labels['HUD']+60:labels['HUD']+70].count(128)
assert meter()==10
cpu.x=0;cpu.a=100;call('DAMAGE');call('STATUS')
assert meter()==5
cpu.x=0;cpu.a=100;call('DAMAGE');call('STATUS')
assert val('SLOTS')==0 and val('BOSSIDX')==255 and val('LEFT')==0
assert val('CHIME')==32
call('SOUND')
assert r[0xd205]!=0
for _ in range(32):call('SOUND')
assert r[0xd205]==0
print('PASS: boss meter, actor release, all-clear chime and silence')
